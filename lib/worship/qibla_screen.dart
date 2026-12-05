import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'prayer.dart';
import '../mushaf/reading_widgets.dart';
import 'worship_state.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(prayerPlaceProvider);
    final device = ref.watch(prayerLocationProvider).place;
    return Scaffold(
      appBar: AppBar(title: const Text('اتجاه القبلة')),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: _QiblaCompass(
              key: ValueKey(place),
              place: place,
              live: identical(place, device),
            ),
          ),
        ),
      ),
    );
  }
}

class _QiblaCompass extends StatefulWidget {
  const _QiblaCompass({super.key, required this.place, required this.live});

  final PrayerPlace place;
  final bool live;

  @override
  State<_QiblaCompass> createState() => _QiblaCompassState();
}

class _QiblaCompassState extends State<_QiblaCompass> {
  static const _channel = EventChannel('quran_app/true_heading');
  Stream<Object?>? _heading;

  @override
  void initState() {
    super.initState();
    if (widget.live &&
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      _heading = _channel.receiveBroadcastStream({
        'latitude': widget.place.latitude,
        'longitude': widget.place.longitude,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bearing = qiblaBearing(widget.place);
    final theme = Theme.of(context);
    final value = arabicNumberString(bearing.toStringAsFixed(1));
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        children: [
          Text(widget.place.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('$value°', style: theme.textTheme.headlineLarge),
          const Text('مع عقارب الساعة من الشمال الحقيقي'),
          const SizedBox(height: 24),
          StreamBuilder<Object?>(
            stream: _heading,
            builder: (context, snapshot) {
              final heading = snapshot.data;
              final active = heading is double && heading.isFinite;
              final rotation = active ? heading : 0.0;

              return Column(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Semantics(
                        label: 'البوصلة: القبلة $value درجة من الشمال الحقيقي',
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.surfaceContainer,
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Transform.rotate(
                                angle: -rotation * math.pi / 180,
                                child: const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: _CompassDirections(),
                                ),
                              ),
                              Transform.rotate(
                                angle: (bearing - rotation) * math.pi / 180,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.navigation,
                                      size: 64,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(height: 64),
                                  ],
                                ),
                              ),
                              Center(
                                child: Icon(
                                  Icons.fiber_manual_record,
                                  size: 12,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    active
                        ? 'أمسك الجهاز أفقيًا ووجّه أعلاه نحو السهم.'
                        : 'أعلى القرص هو الشمال الحقيقي.',
                    textAlign: TextAlign.center,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CompassDirections extends StatelessWidget {
  const _CompassDirections();

  @override
  Widget build(BuildContext context) => const Stack(
    children: [
      Align(alignment: Alignment.topCenter, child: Text('شمال')),
      Align(alignment: Alignment.centerRight, child: Text('شرق')),
      Align(alignment: Alignment.bottomCenter, child: Text('جنوب')),
      Align(alignment: Alignment.centerLeft, child: Text('غرب')),
    ],
  );
}
