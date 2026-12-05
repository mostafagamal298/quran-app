import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/audio/reciter.dart';
import 'package:quran_app/mushaf/quran.dart';

void main() {
  const everyAyahReciters = {
    Reciter.alafasy: 'Alafasy_128kbps',
    Reciter.husary: 'Husary_128kbps',
    Reciter.minshawi: 'Minshawy_Murattal_128kbps',
    Reciter.maher: 'MaherAlMuaiqly128kbps',
  };
  for (final MapEntry(key: reciter, value: directory)
      in everyAyahReciters.entries) {
    test('${reciter.name} addresses ayah files by surah and ayah', () {
      final base = 'https://everyayah.com/data/$directory';
      expect(
        reciter.ayahAudioUrl((surah: 1, ayah: 1)).toString(),
        '$base/001001.mp3',
      );
      expect(
        reciter.ayahAudioUrl((surah: 2, ayah: 255)).toString(),
        '$base/002255.mp3',
      );
      expect(
        reciter.ayahAudioUrl((surah: 114, ayah: 6)).toString(),
        '$base/114006.mp3',
      );
      expect(reciter.surahAudioUrl(2), isNull);
      expect(reciter.ayahTimingsUrl(2), isNull);
      expect(reciter.hasSurah(2), isTrue);
    });
  }

  const mp3QuranReciters = {
    Reciter.qatami: 'nasser-qatami/r1',
    Reciter.badr: 'badr-turki/r1',
  };
  for (final MapEntry(key: reciter, value: slug) in mp3QuranReciters.entries) {
    test('${reciter.name} uses its MP3Quran audio and timings URLs', () {
      expect(
        reciter.surahAudioUrl(2).toString(),
        'https://cdn.mp3quran.net/audio/$slug/002.mp3',
      );
      expect(
        reciter.surahAudioUrl(114).toString(),
        'https://cdn.mp3quran.net/audio/$slug/114.mp3',
      );
      expect(
        reciter.ayahTimingsUrl(2).toString(),
        'https://api.mp3quran.net/v4/recitations/$slug/surahs/2/ayah-timings',
      );
      expect(reciter.ayahAudioUrl((surah: 2, ayah: 1)), isNull);
    });

    test('${reciter.name} has all 114 surahs', () {
      for (var surah = 1; surah <= Quran.surahCount; surah++) {
        expect(reciter.hasSurah(surah), isTrue, reason: 'Surah $surah');
      }
      expect(reciter.hasSurah(0), isFalse);
      expect(reciter.hasSurah(Quran.surahCount + 1), isFalse);
    });
  }

  test('Hazaa uses the MP3Quran surah file and its ayah timings', () {
    const reciter = Reciter.hazaa;
    expect(
      reciter.surahAudioUrl(1).toString(),
      'https://cdn.mp3quran.net/audio/hazza-balushi/r1/001.mp3',
    );
    expect(
      reciter.surahAudioUrl(112).toString(),
      'https://cdn.mp3quran.net/audio/hazza-balushi/r1/112.mp3',
    );
    expect(
      reciter.ayahTimingsUrl(1).toString(),
      'https://api.mp3quran.net/v4/recitations/hazza-balushi/r1/surahs/1/ayah-timings',
    );
    expect(reciter.ayahAudioUrl((surah: 112, ayah: 2)), isNull);
    expect(reciter.hasSurah(2), isFalse);
    expect(reciter.surahAudioUrl(2), isNull);
    expect(reciter.ayahTimingsUrl(2), isNull);
  });

  test('Hazaa has exactly the original 91 recorded surahs', () {
    const reciter = Reciter.hazaa;
    const unavailable = {
      2,
      3,
      4,
      5,
      7,
      9,
      10,
      11,
      16,
      23,
      24,
      26,
      27,
      28,
      33,
      48,
      58,
      59,
      60,
      62,
      64,
      65,
      66,
    };
    final surahs = Iterable<int>.generate(
      Quran.surahCount,
      (index) => index + 1,
    );

    expect(surahs.where(reciter.hasSurah), hasLength(91));
    expect(
      surahs.where((surah) => !reciter.hasSurah(surah)).toSet(),
      unavailable,
    );
    expect(reciter.surahAudioUrl(33), isNull);
    expect(reciter.ayahTimingsUrl(33), isNull);
    expect(reciter.hasSurah(0), isFalse);
    expect(reciter.hasSurah(Quran.surahCount + 1), isFalse);
  });
}
