import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import 'quran.dart';

enum ReadingMode { surah, page }

typedef ReadingPosition = ({AyahRef ref, ReadingMode mode});

class ReadingState {
  const ReadingState({
    required this.position,
    required this.bookmarks,
    required this.fontSize,
    required this.themeMode,
  });

  static const minFontSize = 22.0;
  static const maxFontSize = 46.0;

  final ReadingPosition? position;
  final Set<AyahRef> bookmarks;
  final double fontSize;
  final ThemeMode themeMode;
}

class ReadingStore {
  ReadingStore._(this._box);

  static const _positionKey = 'lastRead';
  static const _bookmarkPrefix = 'bookmark:';
  static const _fontSizeKey = 'fontSize';
  static const _themeModeKey = 'themeMode';
  static const _legacyNightModeKey = 'nightMode';
  final Box<dynamic> _box;

  static Future<ReadingStore> open(String directory) async {
    final box = await Hive.openBox<dynamic>('mushaf', path: directory);
    final store = ReadingStore._(box);
    try {
      if (box.get(_legacyNightModeKey) case final bool nightMode) {
        if (!box.containsKey(_themeModeKey)) {
          await store.setThemeMode(
            nightMode ? ThemeMode.dark : ThemeMode.light,
          );
        }
        await box.delete(_legacyNightModeKey);
      }
      return store;
    } catch (_) {
      await store.close();
      rethrow;
    }
  }

  ReadingState read() {
    final storedPosition = _box.get(_positionKey);
    final positionRef = storedPosition is List && storedPosition.length == 2
        ? _decodeRef(storedPosition.first)
        : null;
    final bookmarks = _box.keys
        .whereType<String>()
        .where((key) => key.startsWith(_bookmarkPrefix))
        .map((key) => _decodeRef(key.substring(_bookmarkPrefix.length)))
        .nonNulls;
    final storedSize = _box.get(_fontSizeKey);
    final storedTheme = _box.get(_themeModeKey);
    return ReadingState(
      position: positionRef == null
          ? null
          : (
              ref: positionRef,
              mode: storedPosition[1] == ReadingMode.page.name
                  ? ReadingMode.page
                  : ReadingMode.surah,
            ),
      bookmarks: Set.unmodifiable(bookmarks),
      fontSize: storedSize is num && storedSize.isFinite
          ? storedSize
                .clamp(ReadingState.minFontSize, ReadingState.maxFontSize)
                .toDouble()
          : 30,
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == storedTheme,
        orElse: () => ThemeMode.light,
      ),
    );
  }

  Future<void> savePosition(ReadingPosition position) =>
      _box.put(_positionKey, [_encodeRef(position.ref), position.mode.name]);

  Future<void> setBookmark(AyahRef ref, bool saved) {
    final key = '$_bookmarkPrefix${_encodeRef(ref)}';
    return saved ? _box.put(key, true) : _box.delete(key);
  }

  Future<void> setFontSize(double size) => _box.put(_fontSizeKey, size);
  Future<void> setThemeMode(ThemeMode mode) =>
      _box.put(_themeModeKey, mode.name);
  Future<void> close() => _box.close();

  static String _encodeRef(AyahRef ref) => '${ref.surah}:${ref.ayah}';

  static AyahRef? _decodeRef(Object? value) {
    if (value is! String) return null;
    final segments = value.split(':');
    if (segments.length != 2) return null;
    final surah = int.tryParse(segments[0]);
    final ayah = int.tryParse(segments[1]);
    if (surah == null || ayah == null) return null;
    return (surah: surah, ayah: ayah);
  }
}

final quranProvider = FutureProvider<Quran>((ref) => Quran.load(rootBundle));

final readingStoreProvider = FutureProvider<ReadingStore>((ref) async {
  final directory = await getApplicationDocumentsDirectory();
  final store = await ReadingStore.open(directory.path);
  if (ref.mounted) {
    ref.onDispose(() => unawaited(store.close()));
  } else {
    await store.close();
  }
  return store;
});

final readingProvider = NotifierProvider<ReadingController, ReadingState>(
  ReadingController.new,
);

class ReadingController extends Notifier<ReadingState> {
  ReadingStore get _store => ref.read(readingStoreProvider).requireValue;

  @override
  ReadingState build() => ref.watch(readingStoreProvider).requireValue.read();

  Future<void> savePosition(ReadingPosition position) async {
    if (state.position == position) return;
    await _save(_store.savePosition(position));
  }

  Future<void> setBookmark(AyahRef ref, bool saved) =>
      _save(_store.setBookmark(ref, saved));

  Future<void> setFontSize(double size) => _save(_store.setFontSize(size));

  Future<void> setThemeMode(ThemeMode mode) => _save(_store.setThemeMode(mode));

  Future<void> _save(Future<void> write) async {
    // Hive applies writes to its in-memory state immediately and rolls them
    // back if persistence fails. Read it again after an unsuccessful write.
    state = _store.read();
    try {
      await write;
    } catch (_) {
      if (ref.mounted) state = _store.read();
      rethrow;
    }
  }
}
