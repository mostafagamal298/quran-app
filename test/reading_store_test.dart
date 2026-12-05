import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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
}
