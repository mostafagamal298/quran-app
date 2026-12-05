import 'dart:async';

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    show AppLifecycleListener, BuildContext, Widget;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import 'prayer.dart';
import 'worship_state.dart';

enum ReminderStatus {
  inactive,
  scheduled,
  approximate,
  permission,
  unavailable,
}

final remindersProvider = Provider<LocalReminders>((ref) => LocalReminders());

final reminderStatusProvider = FutureProvider<ReminderStatus>((ref) async {
  final store = ref.watch(worshipStoreProvider);
  if (!store.hasValue) return ReminderStatus.inactive;

  ref.watch(localDateProvider);
  final settings = ref.watch(prayerSettingsProvider);
  final place = ref.watch(prayerPlaceProvider);
  final reminders = ref.watch(remindersProvider);
  final deviceZone = settings.ayahReminder
      ? await ref.watch(deviceTimeZoneProvider.future)
      : null;
  if (!ref.mounted) return ReminderStatus.inactive;
  return reminders.sync(settings, place, deviceZone);
});

class LocalReminders {
  static const prayerHorizon = 10;
  static const _dailyId = 5000;
  static const _firstPrayerId = 5100;
  static const _prayerIdRange = 320;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<bool>? _initialization;
  Future<void> _pendingSync = Future.value();

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<bool> _ensureInitialized() => _initialization ??= () async {
    if (!_supported) return false;
    try {
      return await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_worship_notification'),
              iOS: IOSInitializationSettings(
                requestAlertPermission: false,
                requestSoundPermission: false,
                requestBadgePermission: false,
              ),
            ),
          ) ==
          true;
    } catch (error) {
      debugPrint('Local reminder initialization: $error');
      return false;
    }
  }();

  Future<void> requestPermission() async {
    if (!await _ensureInitialized() || await _permitted()) return;
    if (_android case final android?) {
      await android.requestNotificationsPermission();
    } else {
      await _ios?.requestPermissions(alert: true, sound: true);
    }
  }

  Future<void> requestExactAlarms() async {
    if (!await _ensureInitialized()) return;
    await _android?.requestExactAlarmsPermission();
  }

  Future<bool> _permitted() async =>
      await _android?.areNotificationsEnabled() ??
      (await _ios?.checkPermissions())?.isEnabled ??
      false;

  Future<ReminderStatus> sync(
    PrayerSettings settings,
    PrayerPlace place,
    tz.Location? deviceZone,
  ) {
    // Serialise rescheduling while settings and location are changing.
    final result = _pendingSync.then((_) => _sync(settings, place, deviceZone));
    _pendingSync = result.then((_) {});
    return result;
  }

  Future<ReminderStatus> _sync(
    PrayerSettings settings,
    PrayerPlace place,
    tz.Location? deviceZone,
  ) async {
    final enabled =
        settings.ayahReminder || settings.prayerReminders.isNotEmpty;
    if (!await _ensureInitialized()) {
      return enabled ? ReminderStatus.unavailable : ReminderStatus.inactive;
    }
    try {
      final permitted = enabled && await _permitted();
      final exact = await _android?.canScheduleExactNotifications() ?? true;
      final mode = exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      final desired = permitted
          ? _desired(settings, place, deviceZone, DateTime.now(), mode)
          : <_Reminder>[];
      final expected = {for (final reminder in desired) reminder.id: reminder};
      final existing = <int, String?>{};
      for (final request in await _plugin.pendingNotificationRequests()) {
        if (request.id != _dailyId &&
            (request.id < _firstPrayerId ||
                request.id >= _firstPrayerId + _prayerIdRange)) {
          continue;
        }
        if (expected[request.id]?.signature != request.payload ||
            !expected.containsKey(request.id)) {
          await _plugin.cancel(id: request.id);
        } else {
          existing[request.id] = request.payload;
        }
      }
      for (final reminder in desired) {
        if (existing.containsKey(reminder.id)) continue;
        if (!reminder.time.isAfter(DateTime.now())) continue;
        await _plugin.zonedSchedule(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          scheduledDate: reminder.time,
          androidScheduleMode: reminder.daily
              ? AndroidScheduleMode.inexactAllowWhileIdle
              : mode,
          notificationDetails: reminder.daily ? _ayahDetails : _prayerDetails,
          matchDateTimeComponents: reminder.daily
              ? DateTimeComponents.time
              : null,
          payload: reminder.signature,
        );
      }
      if (!enabled) return ReminderStatus.inactive;
      if (!permitted) return ReminderStatus.permission;
      if (settings.ayahReminder && deviceZone == null) {
        return ReminderStatus.unavailable;
      }
      return exact || settings.prayerReminders.isEmpty
          ? ReminderStatus.scheduled
          : ReminderStatus.approximate;
    } catch (error) {
      debugPrint('Local reminder scheduling: $error');
      return ReminderStatus.unavailable;
    }
  }

  List<_Reminder> _desired(
    PrayerSettings settings,
    PrayerPlace place,
    tz.Location? deviceZone,
    DateTime now,
    AndroidScheduleMode mode,
  ) {
    final local = tz.TZDateTime.from(now, place.timeZone);
    final reminders = <_Reminder>[];
    if (settings.prayerReminders.isNotEmpty) {
      for (var offset = 0; offset < prayerHorizon; offset++) {
        final date = DateTime.utc(local.year, local.month, local.day + offset);
        final dayKey =
            date.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
        final times = PrayerDay(
          place: place,
          date: date,
          method: settings.method,
        );
        for (final (:slot, :time) in times.schedule) {
          if (!settings.prayerReminders.contains(slot) || !time.isAfter(now)) {
            continue;
          }
          reminders.add(
            _Reminder(
              _firstPrayerId + (dayKey % 32) * 10 + slot.index,
              'حان وقت صلاة ${slot.label}',
              place.name,
              time,
              signature:
                  'prayer:${time.millisecondsSinceEpoch}:${place.zone}:${settings.method.name}:${place.name}:${mode.name}',
            ),
          );
        }
      }
    }
    if (settings.ayahReminder && deviceZone != null) {
      final day = tz.TZDateTime.from(now, deviceZone);
      final hour = settings.ayahTime.hour;
      final minute = settings.ayahTime.minute;
      var time = tz.TZDateTime(
        deviceZone,
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      if (!time.isAfter(now)) {
        time = tz.TZDateTime(
          deviceZone,
          day.year,
          day.month,
          day.day + 1,
          hour,
          minute,
        );
      }
      reminders.add(
        _Reminder(
          _dailyId,
          'آية اليوم',
          'اقرأ آية اليوم في نور القرآن',
          time,
          daily: true,
          signature: 'ayah:${deviceZone.name}:$hour:$minute',
        ),
      );
    }
    return reminders;
  }

  static const _prayerDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'prayer_times',
      'مواقيت الصلاة',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static const _ayahDetails = NotificationDetails(
    android: AndroidNotificationDetails('daily_ayah', 'آية اليوم'),
  );
}

class _Reminder {
  const _Reminder(
    this.id,
    this.title,
    this.body,
    this.time, {
    required this.signature,
    this.daily = false,
  });

  final int id;
  final String title;
  final String body;
  final tz.TZDateTime time;
  final bool daily;
  final String signature;
}

class WorshipLifecycle extends ConsumerStatefulWidget {
  const WorshipLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<WorshipLifecycle> createState() => _WorshipLifecycleState();
}

class _WorshipLifecycleState extends ConsumerState<WorshipLifecycle> {
  late final AppLifecycleListener _listener;
  bool _refreshingLocation = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _onResume);
  }

  void _onResume() {
    ref.read(localDateProvider.notifier).refresh();
    ref.invalidate(deviceTimeZoneProvider);
    ref.invalidate(reminderStatusProvider);
    if (ref.read(worshipStoreProvider).hasValue) unawaited(_refreshLocation());
  }

  Future<void> _refreshLocation() async {
    if (_refreshingLocation || !ref.read(prayerSettingsProvider).useDevice) {
      return;
    }
    _refreshingLocation = true;
    try {
      await ref
          .read(prayerLocationProvider.notifier)
          .locate(requestPermission: false);
    } finally {
      _refreshingLocation = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(worshipStoreProvider, (previous, next) {
      if (next.hasValue && (previous?.hasValue != true)) {
        unawaited(_refreshLocation());
      }
    });
    ref.watch(reminderStatusProvider);
    return widget.child;
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }
}
