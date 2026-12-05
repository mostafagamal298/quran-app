import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'quran.dart';

final tafsirProvider = FutureProvider((ref) => Tafsir.load(rootBundle));

class Tafsir {
  const Tafsir._(this.entries);

  static const asset = 'data/tafsir-al-muyassar.json';
  static const name = 'التفسير الميسر';
  static const publisher = 'مجمع الملك فهد لطباعة المصحف الشريف';
  static const source = 'QuranEnc.com';
  static const version = '1.0.1';
  static final sourceUrl = Uri.https(
    'quranenc.com',
    '/en/browse/arabic_moyassar/',
  );

  final Map<AyahRef, String> entries;

  static Future<Tafsir> load(AssetBundle bundle) async {
    final data = jsonDecode(await bundle.loadString(asset));
    final surahs = data['verses'] as Map<String, dynamic>;
    final entries = <AyahRef, String>{};
    for (final surah in surahs.entries) {
      final number = int.parse(surah.key);
      final ayahs = surah.value as Map<String, dynamic>;
      for (final ayah in ayahs.entries) {
        final ref = (surah: number, ayah: int.parse(ayah.key));
        entries[ref] = ayah.value['text'] as String;
      }
    }
    return Tafsir._(Map.unmodifiable(entries));
  }
}
