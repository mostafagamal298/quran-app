import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled Tanzil text matches the source and has all numbered ayahs',
      () async {
    const path = 'data/quran-uthmani-numbered.txt';
    final source = await File(path).readAsBytes();
    final asset = await rootBundle.load(path);
    final bytes = Uint8List.sublistView(asset);
    expect(bytes, orderedEquals(source));

    final record = RegExp(r'^([1-9][0-9]*)\|([1-9][0-9]*)\|([^|]+)$');
    var currentSurah = 0;
    var currentAyah = 0;
    var totalAyahs = 0;
    for (final line in const LineSplitter().convert(utf8.decode(bytes))) {
      if (line.trim().isEmpty || line.startsWith('#')) {
        continue;
      }
      final match = record.firstMatch(line);
      expect(match, isNotNull, reason: 'Malformed record after $totalAyahs ayahs');

      final surah = int.parse(match!.group(1)!);
      final ayah = int.parse(match.group(2)!);
      if (surah != currentSurah) {
        expect(surah, currentSurah + 1);
        currentSurah = surah;
        currentAyah = 0;
      }
      expect(ayah, currentAyah + 1, reason: 'Ayah numbering in surah $surah');
      expect(match.group(3)!.trim(), isNotEmpty, reason: 'Text at $surah:$ayah');
      currentAyah = ayah;
      totalAyahs++;
    }
    expect(currentSurah, 114);
    expect(totalAyahs, 6236);
  });
}
