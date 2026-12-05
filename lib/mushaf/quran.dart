import 'dart:convert';

import 'package:flutter/services.dart';

typedef AyahRef = ({int surah, int ayah});

class Ayah {
  const Ayah(this.ref, this.sourceText, this._openingEnd);

  final AyahRef ref;
  final String sourceText;
  final int? _openingEnd;

  String? get opening =>
      _openingEnd == null ? null : sourceText.substring(0, _openingEnd);

  String get text =>
      _openingEnd == null ? sourceText : sourceText.substring(_openingEnd + 1);
}

class Surah {
  const Surah(this.number, this.name, this.ayahs);

  final int number;
  final String name;
  final List<Ayah> ayahs;
}

class Quran {
  const Quran._(this.surahs, this.pages, this._pageByAyah);

  static const textAsset = 'data/quran-uthmani-numbered.txt';
  static const metadataAsset = 'data/mushaf-metadata.json';
  static const surahCount = 114;
  static const ayahCount = 6236;
  static const pageCount = 604;

  final List<Surah> surahs;
  final List<List<Ayah>> pages;
  final Map<AyahRef, int> _pageByAyah;

  Surah surah(int number) => surahs[number - 1];
  List<Ayah> page(int number) => pages[number - 1];
  int pageOf(AyahRef ref) => _pageByAyah[ref]!;
  bool contains(AyahRef ref) => _pageByAyah.containsKey(ref);

  static Future<Quran> load(AssetBundle bundle) async {
    final assets = await Future.wait([
      bundle.loadString(textAsset),
      bundle.loadString(metadataAsset),
    ]);
    final metadata = jsonDecode(assets[1]) as Map<String, dynamic>;
    final namesAndCounts = metadata['surahs'] as List<dynamic>;
    final starts = metadata['pageStarts'] as List<dynamic>;
    if (namesAndCounts.length != surahCount || starts.length != pageCount) {
      throw const FormatException('Unexpected Mushaf metadata size');
    }

    final ayahs = <Ayah>[];
    final ayahsBySurah = List.generate(surahCount, (_) => <Ayah>[]);
    final indices = <AyahRef, int>{};
    final recordPattern = RegExp(r'^([1-9][0-9]*)\|([1-9][0-9]*)\|([^|]+)$');
    var openingWordCount = 0;
    var currentSurah = 1;

    for (final line in const LineSplitter().convert(assets[0])) {
      if (line.trim().isEmpty || line.startsWith('#')) continue;
      final match = recordPattern.firstMatch(line);
      if (match == null) throw const FormatException('Malformed ayah record');
      final surah = int.parse(match[1]!);
      final number = int.parse(match[2]!);
      final text = match[3]!;
      if (surah < currentSurah ||
          surah > currentSurah + 1 ||
          surah > surahCount ||
          number != ayahsBySurah[surah - 1].length + 1 ||
          text.trim().isEmpty) {
        throw FormatException('Invalid data at $surah:$number');
      }
      currentSurah = surah;

      int? openingEnd;
      if (surah == 1 && number == 1) {
        openingWordCount = text.split(' ').length;
      } else if (number == 1 && surah != 9) {
        // Tanzil prepends the opening to these records. Split the original
        // string at its word boundary to retain the source's marks verbatim.
        var separator = -1;
        for (var word = 0; word < openingWordCount; word++) {
          separator = text.indexOf(' ', separator + 1);
          if (separator == -1) {
            throw FormatException('Missing opening boundary at $surah:$number');
          }
        }
        openingEnd = separator;
      }
      final ref = (surah: surah, ayah: number);
      final ayah = Ayah(ref, text, openingEnd);
      indices[ref] = ayahs.length;
      ayahs.add(ayah);
      ayahsBySurah[surah - 1].add(ayah);
    }

    if (ayahs.length != ayahCount || currentSurah != surahCount) {
      throw const FormatException('Unexpected Quran text size');
    }
    final surahs = <Surah>[];
    for (var i = 0; i < namesAndCounts.length; i++) {
      final [String name, int count] = namesAndCounts[i] as List<dynamic>;
      final group = ayahsBySurah[i];
      if (name.isEmpty || count != group.length) {
        throw FormatException('Invalid metadata for surah ${i + 1}');
      }
      surahs.add(Surah(i + 1, name, List.unmodifiable(group)));
    }

    final offsets = <int>[];
    for (final start in starts) {
      final [int surah, int ayah] = start as List<dynamic>;
      final offset = indices[(surah: surah, ayah: ayah)];
      if (offset == null ||
          (offsets.isEmpty ? offset != 0 : offset <= offsets.last)) {
        throw FormatException('Invalid start for page ${offsets.length + 1}');
      }
      offsets.add(offset);
    }
    offsets.add(ayahs.length);

    final pageByAyah = <AyahRef, int>{};
    final pages = List<List<Ayah>>.generate(pageCount, (i) {
      final page = ayahs.sublist(offsets[i], offsets[i + 1]);
      for (final ayah in page) {
        pageByAyah[ayah.ref] = i + 1;
      }
      return List.unmodifiable(page);
    });
    return Quran._(
      List.unmodifiable(surahs),
      List.unmodifiable(pages),
      Map.unmodifiable(pageByAyah),
    );
  }
}
