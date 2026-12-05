import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf/quran.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Quran quran;

  setUpAll(() async => quran = await Quran.load(rootBundle));

  test('Madani page boundaries cover every bundled ayah exactly once', () {
    final surahAyahs = quran.surahs.expand((surah) => surah.ayahs);
    expect(quran.surahs, hasLength(114));
    expect(surahAyahs, hasLength(6236));
    expect(quran.pages, hasLength(604));
    expect(quran.pages.expand((page) => page), orderedEquals(surahAyahs));

    const starts = {
      1: (surah: 1, ayah: 1),
      2: (surah: 2, ayah: 1),
      3: (surah: 2, ayah: 6),
      121: (surah: 5, ayah: 77),
      145: (surah: 6, ayah: 132),
      187: (surah: 9, ayah: 1),
      532: (surah: 55, ayah: 17),
      604: (surah: 112, ayah: 1),
    };
    for (final MapEntry(key: page, value: ref) in starts.entries) {
      expect(quran.page(page).first.ref, ref);
      expect(quran.pageOf(ref), page);
    }
    expect(quran.page(604).last.ref, (surah: 114, ayah: 6));
  });

  test(
    'rendered ayahs and openings preserve the original Tanzil records',
    () async {
      final text = await rootBundle.loadString(Quran.textAsset);
      final original = const LineSplitter()
          .convert(text)
          .where((line) => line.trim().isNotEmpty && !line.startsWith('#'));
      final ayahs = quran.surahs.expand((surah) => surah.ayahs);
      final displayRecords = ayahs.map((ayah) {
        final opening = ayah.opening;
        final displayed = opening == null ? ayah.text : '$opening ${ayah.text}';
        return '${ayah.ref.surah}|${ayah.ref.ayah}|$displayed';
      });
      expect(displayRecords, orderedEquals(original));
      expect(ayahs.where((ayah) => ayah.opening != null), hasLength(112));
      expect(quran.surah(1).ayahs.first.opening, isNull);
      expect(quran.surah(9).ayahs.first.opening, isNull);
      for (final surah in [2, 36, 55, 95, 97, 112, 114]) {
        final first = quran.surah(surah).ayahs.first;
        expect(first.opening!.split(' '), hasLength(4));
        expect(first.text, isNotEmpty);
      }
    },
  );
}
