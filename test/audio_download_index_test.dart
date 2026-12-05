import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/audio/audio_library.dart';
import 'package:quran_app/audio/ayah_timing.dart';
import 'package:quran_app/audio/reciter.dart';
import 'package:quran_app/mushaf/quran.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory documents;
  late AudioDownloadIndex index;
  late Surah surah;

  setUpAll(() async {
    final quran = await Quran.load(rootBundle);
    surah = quran.surah(112);
  });

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('recitation-test-');
    index = await AudioDownloadIndex.open(documents);
  });

  tearDown(() async {
    await index.close();
    await documents.delete(recursive: true);
  });

  Future<File> saveFile(AudioDownloadKey key, {int? ayah}) async {
    final folder = await index.directory(key).create();
    final file = File.fromUri(
      folder.uri.resolve(AudioDownloadIndex.fileName(ayah)),
    );
    return file.writeAsBytes([1, 2, 3]);
  }

  Future<void> reopen() async {
    await index.close();
    index = await AudioDownloadIndex.open(documents);
  }

  test('indexes only completed downloads and resolves local ayah files after reopening', () async {
    const key = (reciter: Reciter.alafasy, surah: 112);
    const otherReciter = (reciter: Reciter.husary, surah: 112);
    const otherSurah = (reciter: Reciter.alafasy, surah: 113);
    final files = [
      for (final ayah in surah.ayahs) await saveFile(key, ayah: ayah.ref.ayah),
    ];
    expect(index.audioFile(key, ayah: 1), isNull);
    await index.save(key, fileCount: files.length, timings: []);

    await reopen();
    final library = AudioLibrary(index);
    addTearDown(library.close);
    expect(index.contains(key), isTrue);
    expect(index.contains(otherReciter), isFalse);
    expect(index.contains(otherSurah), isFalse);
    expect(library.isDownloaded(Reciter.alafasy, surah), isTrue);
    expect([
      for (final ayah in surah.ayahs)
        library.audioFor(Reciter.alafasy, surah, ayah: ayah.ref.ayah),
    ], files.map((file) => file.uri).toList());
    expect(
      library.audioFor(Reciter.husary, surah, ayah: 1),
      Reciter.husary.ayahAudioUrl((surah: 112, ayah: 1)),
    );

    await files.first.delete();
    expect(library.isDownloaded(Reciter.alafasy, surah), isFalse);
    expect(
      library.audioFor(Reciter.alafasy, surah, ayah: 1),
      Reciter.alafasy.ayahAudioUrl((surah: 112, ayah: 1)),
    );
  });

  test(
    'persists a surah recording and its timings for offline ayah playback',
    () async {
      const key = (reciter: Reciter.hazaa, surah: 112);
      const timings = [
        AyahTiming(1, Duration(milliseconds: 900), Duration(seconds: 2)),
        AyahTiming(2, Duration(seconds: 2), Duration(seconds: 3)),
      ];
      final file = await saveFile(key);
      await index.save(key, fileCount: 1, timings: timings);

      await reopen();
      final library = AudioLibrary(index);
      addTearDown(library.close);
      expect(library.isDownloaded(Reciter.hazaa, surah), isTrue);
      expect(library.audioFor(Reciter.hazaa, surah), file.uri);
      expect(
        (await library.timingsFor(
          Reciter.hazaa,
          surah,
        )).map((timing) => timing.toRow()),
        timings.map((timing) => timing.toRow()),
      );
      await index.remove(key);
      await reopen();
      expect(index.contains(key), isFalse);
      expect(index.audioFile(key), isNull);
    },
  );
}
