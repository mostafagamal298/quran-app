import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:quran_app/mushaf/reading_state.dart';

void main() {
  late Directory directory;
  late ReadingStore store;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('mushaf-store-');
    store = await ReadingStore.open(directory.path);
  });

  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });

  Future<void> reopen() async {
    await store.close();
    store = await ReadingStore.open(directory.path);
  }

  test('bookmarks persist without duplication and removal persists', () async {
    const first = (surah: 1, ayah: 1);
    const second = (surah: 2, ayah: 255);
    expect(store.read().bookmarks, isEmpty);
    await Future.wait([
      store.setBookmark(first, true),
      store.setBookmark(second, true),
      store.setBookmark(first, true),
    ]);

    await reopen();
    expect(store.read().bookmarks, {first, second});
    await store.setBookmark(first, false);
    await reopen();
    expect(store.read().bookmarks, {second});
  });

  test('reopens at the most recent ayah with its reading mode', () async {
    const earlier = (ref: (surah: 2, ayah: 6), mode: ReadingMode.surah);
    const latest = (ref: (surah: 112, ayah: 1), mode: ReadingMode.page);
    expect(store.read().position, isNull);
    await Future.wait([
      store.savePosition(earlier),
      store.savePosition(latest),
    ]);

    await reopen();
    expect(store.read().position, latest);
  });

  test('defaults to light and persists all three theme choices', () async {
    expect(store.read().themeMode, ThemeMode.light);

    for (final mode in ThemeMode.values) {
      await store.setThemeMode(mode);
      await reopen();
      expect(store.read().themeMode, mode);
    }
  });

  for (final (nightMode, themeMode) in [
    (true, ThemeMode.dark),
    (false, ThemeMode.light),
  ]) {
    test('migrates nightMode=$nightMode to ${themeMode.name}', () async {
      final legacyBox = Hive.box<dynamic>('mushaf');
      await legacyBox.put('nightMode', nightMode);

      await reopen();
      expect(store.read().themeMode, themeMode);
      final migratedBox = Hive.box<dynamic>('mushaf');
      expect(migratedBox.get('themeMode'), themeMode.name);
      expect(migratedBox.containsKey('nightMode'), isFalse);

      await reopen();
      expect(store.read().themeMode, themeMode);
    });
  }

  test('keeps the saved theme when a legacy key is still present', () async {
    await store.setThemeMode(ThemeMode.system);
    await Hive.box<dynamic>('mushaf').put('nightMode', true);

    await reopen();
    expect(store.read().themeMode, ThemeMode.system);
  });
}
