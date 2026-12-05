import 'dart:async';

import 'package:adhan_dart/adhan_dart.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../mushaf/reading_widgets.dart';
import 'prayer.dart';
import 'qibla_screen.dart';
import 'reminders.dart';
import 'worship_state.dart';

class PrayerScreen extends ConsumerWidget {
  const PrayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(worshipStoreProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('مواقيت الصلاة')),
      body: SafeArea(
        top: false,
        child: switch (store) {
          AsyncData() => const _PrayerSettingsView(),
          AsyncError() => Center(
            child: FilledButton.icon(
              onPressed: () => ref.invalidate(worshipStoreProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('تعذّر فتح المواقيت. إعادة المحاولة'),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _PrayerSettingsView extends ConsumerStatefulWidget {
  const _PrayerSettingsView();

  @override
  ConsumerState<_PrayerSettingsView> createState() =>
      _PrayerSettingsViewState();
}

class _PrayerSettingsViewState extends ConsumerState<_PrayerSettingsView> {
  bool _saving = false;

  Future<void> _perform(Future<void> Function() action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await action();
    } catch (error) {
      debugPrint('Prayer settings: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تعذّر تطبيق التغيير')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _save(PrayerSettings settings, {bool ask = false}) =>
      _perform(() async {
        final controller = ref.read(prayerSettingsProvider.notifier);
        if (ask) await ref.read(remindersProvider).requestPermission();
        await controller.save(settings);
      });

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerSettingsProvider);
    final location = ref.watch(prayerLocationProvider);
    final place = ref.watch(prayerPlaceProvider);
    final reminders = ref.watch(reminderStatusProvider).value;
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _PrayerSchedule(
              key: ValueKey((place, settings.method)),
              place: place,
              method: settings.method,
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.explore_outlined),
              label: const Text('اتجاه القبلة'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(name: 'qibla'),
                  builder: (_) => const QiblaScreen(),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('الموقع وطريقة الحساب', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey((settings.city, settings.useDevice)),
              initialValue: settings.city,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: settings.useDevice ? 'المدينة البديلة' : 'المدينة',
                border: const OutlineInputBorder(),
              ),
              items: [
                for (var i = 0; i < cities.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      cities[i].name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (city) {
                      if (city != null) {
                        _save(settings.copyWith(city: city, useDevice: false));
                      }
                    },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.my_location),
                  label: const Text('استخدام موقع الجهاز'),
                  onPressed: _saving
                      ? null
                      : () => _perform(() async {
                          final controller = ref.read(
                            prayerSettingsProvider.notifier,
                          );
                          await ref
                              .read(prayerLocationProvider.notifier)
                              .locate(requestPermission: true);
                          await controller.save(
                            settings.copyWith(useDevice: true),
                          );
                        }),
                ),
                if (settings.useDevice)
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => _save(settings.copyWith(useDevice: false)),
                    child: const Text('استخدام المدينة المختارة'),
                  ),
              ],
            ),
            if (settings.useDevice && location.message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(location.message!),
              ),
            if (_saving) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            DropdownButtonFormField<CalculationMethod>(
              key: ValueKey(settings.method),
              initialValue: settings.method,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'طريقة الحساب',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final method in CalculationMethod.values)
                  if (method != CalculationMethod.other)
                    DropdownMenuItem(
                      value: method,
                      child: Text(
                        methodLabel(method),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged: _saving
                  ? null
                  : (method) {
                      if (method != null) {
                        _save(settings.copyWith(method: method));
                      }
                    },
            ),
            const SizedBox(height: 20),
            Text('التنبيهات', style: theme.textTheme.titleMedium),
            for (final prayer in PrayerSlot.prayers)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(prayer.label),
                value: settings.prayerReminders.contains(prayer),
                onChanged: _saving
                    ? null
                    : (enabled) {
                        final selected = {...settings.prayerReminders};
                        enabled
                            ? selected.add(prayer)
                            : selected.remove(prayer);
                        _save(
                          settings.copyWith(prayerReminders: selected),
                          ask: enabled,
                        );
                      },
              ),
            const Divider(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تذكير بآية اليوم'),
              value: settings.ayahReminder,
              onChanged: _saving
                  ? null
                  : (enabled) => _save(
                      settings.copyWith(ayahReminder: enabled),
                      ask: enabled,
                    ),
            ),
            if (settings.ayahReminder)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('وقت التذكير'),
                trailing: Text(
                  localizations.formatTimeOfDay(settings.ayahTime),
                ),
                onTap: _saving
                    ? null
                    : () async {
                        final time = await showTimePicker(
                          context: context,
                          initialTime: settings.ayahTime,
                        );
                        if (mounted && time != null) {
                          await _save(settings.copyWith(ayahTime: time));
                        }
                      },
              ),
            if (reminders == ReminderStatus.permission)
              const Text('اسمح بالتنبيهات من إعدادات الجهاز لتفعيل التذكير.'),
            if (reminders == ReminderStatus.unavailable)
              const Text('تعذّرت جدولة بعض التنبيهات على هذا الجهاز.'),
            if (reminders == ReminderStatus.approximate)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _saving
                      ? null
                      : () => _perform(() async {
                          await ref
                              .read(remindersProvider)
                              .requestExactAlarms();
                          if (mounted) ref.invalidate(reminderStatusProvider);
                        }),
                  child: const Text('السماح بتنبيهات الصلاة في الموعد المحدد'),
                ),
              ),
            if (settings.prayerReminders.isNotEmpty)
              Text(
                'تُجدول مواقيت الأيام العشرة القادمة وتتجدّد عند فتح التطبيق.',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _PrayerSchedule extends StatefulWidget {
  const _PrayerSchedule({super.key, required this.place, required this.method});

  final PrayerPlace place;
  final CalculationMethod method;

  @override
  State<_PrayerSchedule> createState() => _PrayerScheduleState();
}

class _PrayerScheduleState extends State<_PrayerSchedule> {
  late final Timer _timer;
  late tz.TZDateTime _now;
  late PrayerDay _day;
  late ScheduledPrayer _next;
  ({int year, int month, int day})? _date;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(_update),
    );
  }

  void _update() {
    _now = tz.TZDateTime.now(widget.place.timeZone);
    final date = (year: _now.year, month: _now.month, day: _now.day);
    if (date != _date) {
      _date = date;
      _day = PrayerDay(place: widget.place, date: _now, method: widget.method);
      _next = _day.nextPrayer(_now);
    } else if (!_next.time.isAfter(_now)) {
      _next = _day.nextPrayer(_now);
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localization = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final seconds = (_next.time.difference(_now).inMilliseconds + 999) ~/ 1000;
    final countdown = [
      seconds ~/ 3600,
      seconds ~/ 60 % 60,
      seconds % 60,
    ].map((value) => value.toString().padLeft(2, '0')).join(':');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.place.name, style: theme.textTheme.titleMedium),
                Text(localization.formatFullDate(_now)),
                const SizedBox(height: 12),
                Text('الصلاة القادمة · ${_next.slot.label}'),
                Text(
                  arabicNumberString(countdown),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.headlineMedium,
                ),
              ],
            ),
          ),
        ),
        for (final entry in _day.schedule)
          ListTile(
            dense: true,
            title: Text(entry.slot.label),
            trailing: Text(
              localization.formatTimeOfDay(
                TimeOfDay(hour: entry.time.hour, minute: entry.time.minute),
                alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                  context,
                ),
              ),
              style: theme.textTheme.titleMedium,
            ),
          ),
      ],
    );
  }
}
