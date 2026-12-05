import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/mushaf/quran.dart';
import 'package:quran_app/worship/adhkar.dart';
import 'package:quran_app/worship/daily_ayah.dart';
import 'package:quran_app/worship/prayer.dart';
import 'package:timezone/data/latest_all.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Quran quran;

  setUpAll(() async {
    initializeTimeZones();
    quran = await Quran.load(rootBundle);
  });

  test('Hisn al-Muslim asset has complete, usable adhkar entries', () async {
    final library = await AdhkarLibrary.load(rootBundle);
    expect(library.title, 'حصن المسلم من أذكار الكتاب والسنة');
    expect(library.author, 'سعيد بن علي بن وهف القحطاني');
    expect(library.category(AdhkarCategory.morning), hasLength(23));
    expect(library.category(AdhkarCategory.evening), hasLength(20));
    expect(library.category(AdhkarCategory.afterPrayer), hasLength(10));

    for (final category in AdhkarCategory.values) {
      for (final dhikr in library.category(category)) {
        expect(dhikr.repetitions, isPositive, reason: dhikr.id);
        expect(dhikr.reference.trim(), isNotEmpty, reason: dhikr.id);
        expect(dhikr.textFor(category), isNotEmpty, reason: dhikr.id);
        for (final part in dhikr.textFor(category)) {
          expect(part.resolve(quran).trim(), isNotEmpty, reason: dhikr.id);
        }
      }
    }

    final shared = library.entries.singleWhere((entry) => entry.number == 78);
    expect(
      shared.textFor(AdhkarCategory.evening).single.resolve(quran),
      isNot(shared.textFor(AdhkarCategory.morning).single.resolve(quran)),
    );
    final kursi = library.entries.singleWhere((entry) => entry.number == 75);
    expect(kursi.parts.last.resolve(quran), quran.surah(2).ayahs[254].text);
  });

  test('Egyptian method produces six ordered times for El Mahalla', () {
    final place = cities.first;
    expect(place.latitude, 30.9474);
    expect(place.longitude, 31.1654);
    expect(defaultPrayerMethod, CalculationMethod.egyptian);

    final day = PrayerDay(place: place, date: DateTime.utc(2026, 1, 15));
    final times = day.schedule;
    expect(times.map((entry) => entry.slot), PrayerSlot.values);

    final hourRanges = [(4, 6), (6, 8), (11, 13), (14, 16), (16, 18), (18, 20)];
    for (var i = 0; i < times.length; i++) {
      final time = times[i].time;
      expect(time.day, 15);
      expect(time.timeZoneOffset, const Duration(hours: 2));
      expect(time.hour, inInclusiveRange(hourRanges[i].$1, hourRanges[i].$2));
      if (i > 0) expect(time.isAfter(times[i - 1].time), isTrue);
    }
    expect(day.nextPrayer(times.first.time).slot, PrayerSlot.dhuhr);
    final overnight = day.nextPrayer(times.last.time);
    expect(overnight.slot, PrayerSlot.fajr);
    expect(overnight.time.day, 16);
  });

  test('Qibla is 134–139 degrees true for El Mahalla', () {
    expect(qiblaBearing(cities.first), inInclusiveRange(134.0, 139.0));
  });

  test('daily ayah is deterministic and references the verified text', () {
    final morning = dailyAyah(quran, DateTime(2026, 12, 5, 0, 1));
    final night = dailyAyah(quran, DateTime(2026, 12, 5, 23, 59));
    expect(morning.ref, night.ref);
    expect(quran.contains(morning.ref), isTrue);
    expect(
      morning.text,
      quran.surah(morning.ref.surah).ayahs[morning.ref.ayah - 1].text,
    );
    expect(morning.ref, isNot(dailyAyah(quran, DateTime(2026, 12, 6)).ref));
  });
}
