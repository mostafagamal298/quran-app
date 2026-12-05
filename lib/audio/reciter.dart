import '../mushaf/quran.dart';

enum Reciter {
  alafasy.everyAyah('مشاري راشد العفاسي', 'Alafasy_128kbps'),
  husary.everyAyah('محمود خليل الحصري', 'Husary_128kbps'),
  minshawi.everyAyah('محمد صديق المنشاوي', 'Minshawy_Murattal_128kbps'),
  hazaa.mp3Quran(
    'هزاع البلوشي',
    cdnSlug: 'hazza-balushi/r1',
    timingsSlug: 'hazza-balushi/r1',
    surahSubset: _hazaaSurahs,
  ),
  maher.everyAyah('ماهر المعيقلي', 'MaherAlMuaiqly128kbps'),
  qatami.mp3Quran(
    'ناصر القطامي',
    cdnSlug: 'nasser-qatami/r1',
    timingsSlug: 'nasser-qatami/r1',
  ),
  badr.mp3Quran(
    'بدر التركي',
    cdnSlug: 'badr-turki/r1',
    timingsSlug: 'badr-turki/r1',
  );

  const Reciter.everyAyah(this.label, String this.everyAyahDirectory)
    : _cdnSlug = null,
      _timingsSlug = null,
      _surahSubset = null;

  const Reciter.mp3Quran(
    this.label, {
    required String this._cdnSlug,
    required String this._timingsSlug,
    this._surahSubset,
  }) : everyAyahDirectory = null;

  final String label;
  final String? everyAyahDirectory;
  final String? _cdnSlug;
  final String? _timingsSlug;
  final Set<int>? _surahSubset;

  bool get hasAyahFiles => everyAyahDirectory != null;
  String get source => hasAyahFiles ? 'EveryAyah.com' : 'MP3Quran.net';

  static final _allSurahs = Set<int>.unmodifiable(
    Iterable<int>.generate(Quran.surahCount, (index) => index + 1),
  );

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
    67,
    68,
    69,
    70,
    71,
    72,
    73,
    74,
    75,
    76,
    77,
    78,
    79,
    80,
    81,
    82,
    83,
    84,
    85,
    86,
    87,
    88,
    89,
    90,
    91,
    92,
    93,
    94,
    95,
    96,
    97,
    98,
    99,
    100,
    101,
    102,
    103,
    104,
    105,
    106,
    107,
    108,
    109,
    110,
    111,
    112,
    113,
    114,
  };

  bool hasSurah(int surah) => (_surahSubset ?? _allSurahs).contains(surah);

  Uri? ayahAudioUrl(AyahRef ayah) {
    final directory = everyAyahDirectory;
    if (directory == null || !hasSurah(ayah.surah)) return null;
    return Uri.https(
      'everyayah.com',
      '/data/$directory/${_pad(ayah.surah)}${_pad(ayah.ayah)}.mp3',
    );
  }

  Uri? surahAudioUrl(int surah) {
    final slug = _cdnSlug;
    if (slug == null || !hasSurah(surah)) return null;
    return Uri.https('cdn.mp3quran.net', '/audio/$slug/${_pad(surah)}.mp3');
  }

  Uri? ayahTimingsUrl(int surah) {
    final slug = _timingsSlug;
    if (slug == null || !hasSurah(surah)) return null;
    return Uri.https(
      'api.mp3quran.net',
      '/v4/recitations/$slug/surahs/$surah/ayah-timings',
    );
  }

  static String _pad(int number) => number.toString().padLeft(3, '0');
}
