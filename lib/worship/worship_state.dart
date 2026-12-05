import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';

final worshipStoreProvider = FutureProvider<Box<dynamic>>((ref) async {
  final directory = await getApplicationDocumentsDirectory();
  final box = await Hive.openBox<dynamic>('worship', path: directory.path);
  if (ref.mounted) {
    ref.onDispose(() => unawaited(box.close()));
  } else {
    await box.close();
  }
  return box;
});

final localDateProvider = NotifierProvider<LocalDate, DateTime>(LocalDate.new);

class LocalDate extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    return _schedule();
  }

  void refresh() {
    state = _schedule();
  }

  DateTime _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(tomorrow.difference(now), refresh);
    return today;
  }
}

const _prayerSettingsKey = 'prayerSettings';

final prayerSettingsProvider =
    NotifierProvider<PrayerSettingsController, PrayerSettings>(
      PrayerSettingsController.new,
    );

class PrayerSettingsController extends Notifier<PrayerSettings> {
  Box<dynamic> get _box => ref.read(worshipStoreProvider).requireValue;

  @override
  PrayerSettings build() {
    final box = ref.watch(worshipStoreProvider).requireValue;
    final data = box.get(_prayerSettingsKey);
    if (data is! Map) return const PrayerSettings();

    final city = data['city'];
    final minutes = data['ayahTime'];
    final prayers = data['prayers'];
    return PrayerSettings(
      city: city is int && city >= 0 && city < cities.length ? city : 0,
      useDevice: data['useDevice'] == true,
      method:
          CalculationMethod.values
              .where((method) => method.name == data['method'])
              .firstOrNull ??
          defaultPrayerMethod,
      prayerReminders: {
        if (prayers is List)
          for (final slot in PrayerSlot.prayers)
            if (prayers.contains(slot.name)) slot,
      },
      ayahReminder: data['ayahReminder'] == true,
      ayahTime: minutes is int && minutes >= 0 && minutes < 1440
          ? TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)
          : const TimeOfDay(hour: 8, minute: 0),
    );
  }

  Future<void> save(PrayerSettings value) async {
    await _box.put(_prayerSettingsKey, {
      'city': value.city,
      'useDevice': value.useDevice,
      'method': value.method.name,
      'prayers': value.prayerReminders.map((slot) => slot.name).toList(),
      'ayahReminder': value.ayahReminder,
      'ayahTime': value.ayahTime.hour * 60 + value.ayahTime.minute,
    });
    if (ref.mounted) state = value;
  }
}

final timeZoneDataProvider = Provider<void>(
  (ref) => tzdata.initializeTimeZones(),
);

final deviceTimeZoneProvider = FutureProvider<tz.Location?>((ref) async {
  ref.watch(timeZoneDataProvider);
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    return tz.getLocation(zone.identifier);
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  } on tz.LocationNotFoundException {
    return null;
  }
});

typedef LocationResult = ({PrayerPlace? place, String? message});

final prayerLocationProvider =
    NotifierProvider<PrayerLocationController, LocationResult>(
      PrayerLocationController.new,
    );

class PrayerLocationController extends Notifier<LocationResult> {
  @override
  LocationResult build() => (place: null, message: null);

  Future<bool> locate({required bool requestPermission}) async {
    final result = await _locate(requestPermission);
    if (ref.mounted) state = result;
    return result.place != null;
  }

  Future<LocationResult> _locate(bool requestPermission) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (
          place: null,
          message: 'خدمة الموقع متوقفة. تُستخدم المدينة المختارة.',
        );
      }
      var permission = await Geolocator.checkPermission();
      if (requestPermission && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return (
          place: null,
          message: permission == LocationPermission.deniedForever
              ? 'يمكن السماح بالموقع من إعدادات الجهاز. تُستخدم المدينة المختارة.'
              : 'لم يُسمح بالوصول إلى الموقع. تُستخدم المدينة المختارة.',
        );
      }
      final zone = await ref.read(deviceTimeZoneProvider.future);
      if (zone == null) {
        return (
          place: null,
          message: 'تعذّر تحديد المنطقة الزمنية. تُستخدم المدينة المختارة.',
        );
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return (
        place: PrayerPlace(
          'موقع الجهاز',
          position.latitude,
          position.longitude,
          zone.name,
        ),
        message: null,
      );
    } catch (error) {
      debugPrint('Prayer location: $error');
      return (
        place: null,
        message: 'تعذّر تحديد الموقع. تُستخدم المدينة المختارة.',
      );
    }
  }
}

final prayerPlaceProvider = Provider<PrayerPlace>((ref) {
  ref.watch(timeZoneDataProvider);
  final settings = ref.watch(prayerSettingsProvider);
  final devicePlace = ref.watch(
    prayerLocationProvider.select((result) => result.place),
  );
  return settings.useDevice && devicePlace != null
      ? devicePlace
      : cities[settings.city];
});
