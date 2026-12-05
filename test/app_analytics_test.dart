import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/app_analytics.dart';

void main() {
  test(
    'forwards the launch and feature events to the injected logger',
    () async {
      final fake = _FakeEventLogger();
      final container = ProviderContainer(
        overrides: [
          analyticsProvider.overrideWithValue(AppAnalytics(logEvent: fake.log)),
        ],
      );
      addTearDown(container.dispose);
      final analytics = container.read(analyticsProvider);

      await analytics.appOpened();
      await analytics.reciterSelected('alafasy');
      await analytics.audioPlay(surahNumber: 2, reciterId: 'alafasy');
      await analytics.surahDownloaded(114);

      expect(fake.events, [
        {'name': 'app_open', 'parameters': <String, Object>{}},
        {
          'name': 'reciter_selected',
          'parameters': {'reciter_id': 'alafasy'},
        },
        {
          'name': 'audio_play',
          'parameters': {'surah_number': 2, 'reciter_id': 'alafasy'},
        },
        {
          'name': 'surah_downloaded',
          'parameters': {'surah_number': 114},
        },
      ]);
    },
  );

  test('contains synchronous and asynchronous logger failures', () async {
    final analytics = AppAnalytics(
      logEvent: ({required name, required parameters}) {
        if (name == 'reciter_selected') throw StateError('Unavailable');
        return Future<void>.error(StateError('Unavailable'));
      },
    );

    await analytics.reciterSelected('alafasy');
    await analytics.surahDownloaded(114);
  });
}

class _FakeEventLogger {
  final events = <Map<String, Object>>[];

  Future<void> log({
    required String name,
    required Map<String, Object> parameters,
  }) async {
    events.add({'name': name, 'parameters': parameters});
  }
}
