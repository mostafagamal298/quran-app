// ignore: deprecated_member_use
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:adhan_dart/adhan_dart.dart';
import 'package:timezone/timezone.dart' as tz;

enum PrayerSlot {
  fajr('الفجر'),
  sunrise('الشروق'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const PrayerSlot(this.label);

  final String label;

  static final prayers = values.where((slot) => slot != sunrise).toList();
}

class PrayerPlace {
  const PrayerPlace(this.name, this.latitude, this.longitude, this.zone);

  final String name;
  final double latitude;
  final double longitude;
  final String zone;

  Coordinates get coordinates => Coordinates(latitude, longitude);
  tz.Location get timeZone => tz.getLocation(zone);
}

const cities = [
  PrayerPlace('المحلة الكبرى، مصر', 30.9474, 31.1654, 'Africa/Cairo'),
  PrayerPlace('القاهرة، مصر', 30.0444, 31.2357, 'Africa/Cairo'),
  PrayerPlace('الإسكندرية، مصر', 31.2001, 29.9187, 'Africa/Cairo'),
  PrayerPlace('المنصورة، مصر', 31.0409, 31.3785, 'Africa/Cairo'),
  PrayerPlace('طنطا، مصر', 30.7865, 31.0004, 'Africa/Cairo'),
  PrayerPlace('أسوان، مصر', 24.0889, 32.8998, 'Africa/Cairo'),
  PrayerPlace('مكة المكرمة، السعودية', 21.3891, 39.8579, 'Asia/Riyadh'),
  PrayerPlace('دبي، الإمارات', 25.2048, 55.2708, 'Asia/Dubai'),
  PrayerPlace('عمّان، الأردن', 31.9539, 35.9106, 'Asia/Amman'),
  PrayerPlace('الرباط، المغرب', 34.0209, -6.8416, 'Africa/Casablanca'),
  PrayerPlace('لندن، المملكة المتحدة', 51.5074, -0.1278, 'Europe/London'),
  PrayerPlace(
    'نيويورك، الولايات المتحدة',
    40.7128,
    -74.006,
    'America/New_York',
  ),
];

const defaultPrayerMethod = CalculationMethod.egyptian;

String methodLabel(CalculationMethod method) => switch (method) {
  CalculationMethod.egyptian => 'الهيئة المصرية العامة للمساحة',
  CalculationMethod.muslimWorldLeague => 'رابطة العالم الإسلامي',
  CalculationMethod.ummAlQura => 'أم القرى',
  CalculationMethod.northAmerica => 'أمريكا الشمالية (ISNA)',
  CalculationMethod.karachi => 'جامعة العلوم الإسلامية، كراتشي',
  CalculationMethod.moonsightingCommittee => 'لجنة رؤية الهلال',
  CalculationMethod.dubai => 'دبي',
  CalculationMethod.qatar => 'قطر',
  CalculationMethod.kuwait => 'الكويت',
  CalculationMethod.singapore => 'سنغافورة',
  CalculationMethod.turkiye => 'رئاسة الشؤون الدينية التركية',
  CalculationMethod.tehran => 'طهران',
  CalculationMethod.algerian => 'وزارة الشؤون الدينية الجزائرية',
  CalculationMethod.france => 'اتحاد المنظمات الإسلامية في فرنسا',
  CalculationMethod.gulfRegion => 'منطقة الخليج',
  CalculationMethod.indonesian => 'وزارة الشؤون الدينية الإندونيسية',
  CalculationMethod.jafari => 'الجعفري',
  CalculationMethod.jordan => 'الأردن',
  CalculationMethod.morocco => 'المغرب',
  CalculationMethod.portugal => 'الجالية الإسلامية في لشبونة',
  CalculationMethod.russia => 'الإدارة الروحية لمسلمي روسيا',
  CalculationMethod.tunisia => 'تونس',
  CalculationMethod.other => method.displayName,
};

CalculationParameters _parameters(CalculationMethod method) => switch (method) {
  CalculationMethod.algerian => CalculationMethodParameters.algerian(),
  CalculationMethod.dubai => CalculationMethodParameters.dubai(),
  CalculationMethod.egyptian => CalculationMethodParameters.egyptian(),
  CalculationMethod.france => CalculationMethodParameters.france(),
  CalculationMethod.gulfRegion => CalculationMethodParameters.gulfRegion(),
  CalculationMethod.indonesian => CalculationMethodParameters.indonesian(),
  CalculationMethod.jafari => CalculationMethodParameters.jafari(),
  CalculationMethod.jordan => CalculationMethodParameters.jordan(),
  CalculationMethod.karachi => CalculationMethodParameters.karachi(),
  CalculationMethod.kuwait => CalculationMethodParameters.kuwait(),
  CalculationMethod.moonsightingCommittee =>
    CalculationMethodParameters.moonsightingCommittee(),
  CalculationMethod.morocco => CalculationMethodParameters.morocco(),
  CalculationMethod.muslimWorldLeague =>
    CalculationMethodParameters.muslimWorldLeague(),
  CalculationMethod.northAmerica => CalculationMethodParameters.northAmerica(),
  CalculationMethod.other => CalculationMethodParameters.other(),
  CalculationMethod.portugal => CalculationMethodParameters.portugal(),
  CalculationMethod.qatar => CalculationMethodParameters.qatar(),
  CalculationMethod.russia => CalculationMethodParameters.russia(),
  CalculationMethod.singapore => CalculationMethodParameters.singapore(),
  CalculationMethod.tehran => CalculationMethodParameters.tehran(),
  CalculationMethod.tunisia => CalculationMethodParameters.tunisia(),
  CalculationMethod.turkiye => CalculationMethodParameters.turkiye(),
  CalculationMethod.ummAlQura => CalculationMethodParameters.ummAlQura(),
};

typedef ScheduledPrayer = ({PrayerSlot slot, tz.TZDateTime time});

class PrayerDay {
  PrayerDay({
    required this.place,
    required DateTime date,
    this.method = defaultPrayerMethod,
  }) {
    final result = PrayerTimes(
      date: DateTime.utc(date.year, date.month, date.day),
      coordinates: place.coordinates,
      calculationParameters: _parameters(method)
        ..polarCircleResolution = PolarCircleResolution.aqrabYaum,
    );
    final times = [
      result.fajr,
      result.sunrise,
      result.dhuhr,
      result.asr,
      result.maghrib,
      result.isha,
    ];
    schedule = List.unmodifiable([
      for (final slot in PrayerSlot.values)
        (
          slot: slot,
          time: tz.TZDateTime.from(times[slot.index], place.timeZone),
        ),
    ]);
  }

  final PrayerPlace place;
  final CalculationMethod method;
  late final List<ScheduledPrayer> schedule;

  ScheduledPrayer nextPrayer(DateTime now) {
    for (final prayer in schedule) {
      if (prayer.slot != PrayerSlot.sunrise && prayer.time.isAfter(now)) {
        return prayer;
      }
    }

    final local = tz.TZDateTime.from(now, place.timeZone);
    final tomorrow = DateTime.utc(local.year, local.month, local.day + 1);
    return PrayerDay(
      place: place,
      date: tomorrow,
      method: method,
    ).schedule.first;
  }
}

double qiblaBearing(PrayerPlace place) => Qibla.qibla(place.coordinates);

class PrayerSettings {
  const PrayerSettings({
    this.city = 0,
    this.useDevice = false,
    this.method = defaultPrayerMethod,
    this.prayerReminders = const {},
    this.ayahReminder = false,
    this.ayahTime = const TimeOfDay(hour: 8, minute: 0),
  });

  final int city;
  final bool useDevice;
  final CalculationMethod method;
  final Set<PrayerSlot> prayerReminders;
  final bool ayahReminder;
  final TimeOfDay ayahTime;

  PrayerSettings copyWith({
    int? city,
    bool? useDevice,
    CalculationMethod? method,
    Set<PrayerSlot>? prayerReminders,
    bool? ayahReminder,
    TimeOfDay? ayahTime,
  }) => PrayerSettings(
    city: city ?? this.city,
    useDevice: useDevice ?? this.useDevice,
    method: method ?? this.method,
    prayerReminders: prayerReminders ?? this.prayerReminders,
    ayahReminder: ayahReminder ?? this.ayahReminder,
    ayahTime: ayahTime ?? this.ayahTime,
  );
}
