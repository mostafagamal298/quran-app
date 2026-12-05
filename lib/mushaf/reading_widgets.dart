// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'quran.dart';

const _digits = '٠١٢٣٤٥٦٧٨٩';

String arabicNumber(int value) =>
    value.toString().split('').map((digit) => _digits[int.parse(digit)]).join();

String arabicNumberString(String value) => value.replaceAllMapped(
  RegExp('[0-9]'),
  (match) => arabicNumber(int.parse(match[0]!)),
);

String ayahLabel(Quran quran, AyahRef ref) =>
    '${quran.surah(ref.surah).name} · الآية ${arabicNumber(ref.ayah)}';

String ayahCountLabel(int count) => switch (count) {
  3 || 4 || 5 || 6 || 7 || 8 || 9 || 10 => '${arabicNumber(count)} آيات',
  _ => '${arabicNumber(count)} آية',
};

Future<void> saveReadingChange(BuildContext context, Future<void> write) async {
  try {
    await write;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر حفظ التغيير على هذا الجهاز')),
      );
    }
  }
}
