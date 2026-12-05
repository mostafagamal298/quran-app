import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf/quran.dart';
import 'package:quran_app/mushaf/tafsir.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled Tafsir Al-Muyassar covers every ayah with text', () async {
    final quran = await Quran.load(rootBundle);
    final tafsir = await Tafsir.load(rootBundle);
    final refs = {
      for (final surah in quran.surahs)
        for (final ayah in surah.ayahs) ayah.ref,
    };

    expect(tafsir.entries, hasLength(6236));
    expect(tafsir.entries.keys, unorderedEquals(refs));
    for (final entry in tafsir.entries.entries) {
      expect(entry.value.trim(), isNotEmpty, reason: '${entry.key}');
    }

    final data = jsonDecode(await rootBundle.loadString(Tafsir.asset));
    expect(data['edition']['sourceKey'], 'arabic_moyassar');
    expect(data['edition']['source'], Tafsir.source);
    expect(data['edition']['version'], Tafsir.version);
  });
}
