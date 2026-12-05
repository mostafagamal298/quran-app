import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/audio/reciter.dart';
import 'package:quran_app/mushaf/quran.dart';

void main() {
  const everyAyahReciters = {
    Reciter.alafasy: 'Alafasy_128kbps',
    Reciter.husary: 'Husary_128kbps',
    Reciter.minshawi: 'Minshawy_Murattal_128kbps',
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
      expect(reciter.hasSurah(2), isTrue);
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

  test(
    'Hazaa has 91 recorded surahs and excludes the redirect for surah 33',
    () {
      const reciter = Reciter.hazaa;
      final surahs = Iterable<int>.generate(
        Quran.surahCount,
        (index) => index + 1,
      );

      expect(reciter.hasSurah(33), isFalse);
      expect(reciter.surahAudioUrl(33), isNull);
      expect(surahs.where(reciter.hasSurah), hasLength(91));
    },
  );
}
