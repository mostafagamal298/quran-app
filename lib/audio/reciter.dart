import '../mushaf/quran.dart';

enum Reciter {
  alafasy('مشاري راشد العفاسي', 'Alafasy_128kbps'),
  husary('محمود خليل الحصري', 'Husary_128kbps'),
  minshawi('محمد صديق المنشاوي', 'Minshawy_Murattal_128kbps'),
  hazaa('هزاع البلوشي');

  const Reciter(this.label, [this.everyAyahDirectory]);

  final String label;
  final String? everyAyahDirectory;

  bool get hasAyahFiles => everyAyahDirectory != null;
  String get source => hasAyahFiles ? 'EveryAyah.com' : 'MP3Quran.net';

  // MP3Quran's published Hafs recording is a partial collection.
  static const _hazaaSurahs = {
    1,
    6,
    8,
    12,
    13,
    14,
    15,
    17,
    18,
    19,
    20,
    21,
    22,
    25,
    29,
    30,
    31,
    32,
    33,
    34,
    35,
    36,
    37,
    38,
    39,
    40,
    41,
    42,
    43,
    44,
    45,
    46,
    47,
    49,
    50,
    51,
    52,
    53,
    54,
    55,
    56,
    57,
    61,
    63,
  };

  bool hasSurah(int surah) =>
      surah >= 1 &&
      surah <= Quran.surahCount &&
      (hasAyahFiles || _hazaaSurahs.contains(surah) || surah >= 67);

  Uri? ayahAudioUrl(AyahRef ayah) {
    final directory = everyAyahDirectory;
    if (directory == null || !hasSurah(ayah.surah)) return null;
    return Uri.https(
      'everyayah.com',
      '/data/$directory/${_pad(ayah.surah)}${_pad(ayah.ayah)}.mp3',
    );
  }

  Uri? surahAudioUrl(int surah) => hasAyahFiles || !hasSurah(surah)
      ? null
      : Uri.https(
          'cdn.mp3quran.net',
          '/audio/hazza-balushi/r1/${_pad(surah)}.mp3',
        );

  Uri? ayahTimingsUrl(int surah) => surahAudioUrl(surah) == null
      ? null
      : Uri.https(
          'api-staging.mp3quran.net',
          '/v4/recitations/hazza-balushi/r1/surahs/$surah/ayah-timings',
        );

  static String _pad(int number) => number.toString().padLeft(3, '0');
}
