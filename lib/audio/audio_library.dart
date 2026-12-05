import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../app_analytics.dart';
import '../mushaf/quran.dart';
import 'ayah_timing.dart';
import 'reciter.dart';

typedef AudioDownloadKey = ({Reciter reciter, int surah});

class AudioDownloadIndex {
  AudioDownloadIndex._(this._box, this._root);

  final Box<dynamic> _box;
  final Directory _root;

  static Future<AudioDownloadIndex> open(Directory documents) async {
    final root = Directory.fromUri(documents.uri.resolve('recitations/'));
    await root.create(recursive: true);
    final box = await Hive.openBox<dynamic>(
      'audio_downloads',
      path: documents.path,
    );
    return AudioDownloadIndex._(box, root);
  }

  Directory directory(AudioDownloadKey key) =>
      Directory.fromUri(_root.uri.resolve(_key(key)));

  bool contains(AudioDownloadKey key) => _box.containsKey(_key(key));

  Uri? audioFile(AudioDownloadKey key, {int? ayah}) {
    final record = _record(key);
    final count = record?['files'];
    if (count is! int || (ayah != null && (ayah < 1 || ayah > count))) {
      return null;
    }
    final file = File.fromUri(directory(key).uri.resolve(fileName(ayah)));
    final stat = file.statSync();
    return stat.type == FileSystemEntityType.file && stat.size > 0
        ? file.uri
        : null;
  }

  List<AyahTiming> timings(AudioDownloadKey key, int ayahCount) =>
      AyahTiming.fromRows(_record(key)?['timings'], ayahCount);

  Future<void> save(
    AudioDownloadKey key, {
    required int fileCount,
    required List<AyahTiming> timings,
  }) => _box.put(_key(key), {
    'files': fileCount,
    'timings': timings.map((timing) => timing.toRow()).toList(),
  });

  Future<void> remove(AudioDownloadKey key) => _box.delete(_key(key));

  Future<void> close() => _box.close();

  Map<dynamic, dynamic>? _record(AudioDownloadKey key) {
    final value = _box.get(_key(key));
    return value is Map ? value : null;
  }

  static String fileName(int? ayah) => ayah == null ? 'surah.mp3' : '$ayah.mp3';

  static String _key(AudioDownloadKey key) =>
      '${key.reciter.name}-${key.surah}';
}

final audioLibraryProvider = FutureProvider<AudioLibrary>((ref) async {
  final analytics = ref.read(analyticsProvider);
  final documents = await getApplicationDocumentsDirectory();
  final index = await AudioDownloadIndex.open(documents);
  final library = AudioLibrary(index, analytics: analytics);
  if (ref.mounted) {
    ref.onDispose(() => unawaited(library.close()));
  } else {
    await library.close();
  }
  return library;
});

class AudioLibrary extends ChangeNotifier {
  AudioLibrary(this.index, {this._analytics = const AppAnalytics()})
    : _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  final AudioDownloadIndex index;
  final AppAnalytics _analytics;
  final HttpClient _http;
  final _downloads = <AudioDownloadKey, Future<void>>{};

  bool isDownloading(AudioDownloadKey key) => _downloads.containsKey(key);

  bool isDownloaded(Reciter reciter, Surah surah) {
    final key = (reciter: reciter, surah: surah.number);
    if (reciter.hasAyahFiles) {
      return surah.ayahs.every(
        (ayah) => index.audioFile(key, ayah: ayah.ref.ayah) != null,
      );
    }
    return index.audioFile(key) != null;
  }

  Uri? audioFor(Reciter reciter, Surah surah, {int? ayah}) {
    final key = (reciter: reciter, surah: surah.number);
    return index.audioFile(key, ayah: ayah) ??
        (ayah == null
            ? reciter.surahAudioUrl(surah.number)
            : reciter.ayahAudioUrl((surah: surah.number, ayah: ayah)));
  }

  Future<List<AyahTiming>> timingsFor(Reciter reciter, Surah surah) async {
    final url = reciter.ayahTimingsUrl(surah.number);
    if (url == null) return const [];
    final key = (reciter: reciter, surah: surah.number);
    final local = index.timings(key, surah.ayahs.length);
    if (index.audioFile(key) != null) return local;
    try {
      final response = await _get(url);
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(text);
      if (json
          case {
            'data': {
              'surah': final int number,
              'ayahs': final List<dynamic> rows,
            },
          }
          when number == surah.number) {
        return AyahTiming.fromRows(rows, surah.ayahs.length);
      }
    } on IOException {
      // A whole-surah recording can still play without timing data.
    } on TimeoutException {
      // A whole-surah recording can still play without timing data.
    } on FormatException {
      // Invalid timing data cannot be used to select an ayah.
    }
    return const [];
  }

  Future<void> download(Reciter reciter, Surah surah) {
    if (!reciter.hasSurah(surah.number)) {
      return Future.error(ArgumentError.value(surah.number, 'surah'));
    }
    final key = (reciter: reciter, surah: surah.number);
    final active = _downloads[key];
    if (active != null) return active;
    if (isDownloaded(reciter, surah)) return Future.value();

    final job = _download(key, surah).whenComplete(() {
      _downloads.remove(key);
      notifyListeners();
    });
    _downloads[key] = job;
    notifyListeners();
    return job;
  }

  Future<void> _download(AudioDownloadKey key, Surah surah) async {
    final target = index.directory(key);
    final staging = Directory('${target.path}.partial');
    if (await staging.exists()) await staging.delete(recursive: true);
    await staging.create();
    try {
      final reciter = key.reciter;
      if (reciter.hasAyahFiles) {
        for (final ayah in surah.ayahs) {
          await _saveFile(
            reciter.ayahAudioUrl(ayah.ref)!,
            staging,
            ayah.ref.ayah,
          );
        }
      } else {
        await _saveFile(reciter.surahAudioUrl(surah.number)!, staging, null);
      }
      final timings = await timingsFor(reciter, surah);
      await index.remove(key);
      if (await target.exists()) await target.delete(recursive: true);
      await staging.rename(target.path);
      await index.save(
        key,
        fileCount: reciter.hasAyahFiles ? surah.ayahs.length : 1,
        timings: timings,
      );
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
    unawaited(_analytics.surahDownloaded(surah.number));
  }

  Future<void> _saveFile(Uri url, Directory directory, int? ayah) async {
    final response = await _get(url);
    final mimeType = response.headers.contentType?.mimeType;
    if (mimeType == 'text/html' || mimeType == 'application/json') {
      await response.listen(null).cancel();
      throw HttpException('Expected an audio response', uri: url);
    }
    final file = File.fromUri(
      directory.uri.resolve(AudioDownloadIndex.fileName(ayah)),
    );
    final sink = file.openWrite();
    try {
      await sink.addStream(response.timeout(const Duration(seconds: 20)));
    } finally {
      await sink.close();
    }
    final bytes = await file.length();
    if (bytes == 0 ||
        (response.contentLength >= 0 && bytes != response.contentLength)) {
      throw HttpException('Incomplete audio response', uri: url);
    }
  }

  Future<HttpClientResponse> _get(Uri url) async {
    const timeout = Duration(seconds: 10);
    final request = await _http.getUrl(url).timeout(timeout);
    final response = await request.close().timeout(
      timeout,
      onTimeout: () {
        request.abort();
        throw TimeoutException('Audio response timed out');
      },
    );
    if (response.statusCode != HttpStatus.ok) {
      unawaited(response.listen(null).cancel());
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    return response;
  }

  Future<void> close() async {
    _http.close(force: true);
    for (final job in _downloads.values.toList()) {
      try {
        await job;
      } catch (_) {
        // Closing the client cancels in-flight downloads.
      }
    }
    dispose();
    await index.close();
  }
}
