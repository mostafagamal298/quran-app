import '../mushaf/quran.dart';

Ayah dailyAyah(Quran quran, DateTime date) {
  // Use a UTC civil-date ordinal so DST and the time of day do not affect
  // the selection. This stride is coprime to the number of ayahs.
  final day = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(1970)).inDays;
  var index = (day * 149) % Quran.ayahCount;
  for (final surah in quran.surahs) {
    if (index < surah.ayahs.length) return surah.ayahs[index];
    index -= surah.ayahs.length;
  }
  throw StateError('The verified Quran must contain ${Quran.ayahCount} ayahs');
}
