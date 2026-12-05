import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef AnalyticsEventLogger = Future<void> Function({
  required String name,
  required Map<String, Object> parameters,
});

final analyticsProvider = Provider<AppAnalytics>((ref) => const AppAnalytics());

class AppAnalytics {
  const AppAnalytics({this._logEvent, this.navigatorObserver});

  final AnalyticsEventLogger? _logEvent;
  final NavigatorObserver? navigatorObserver;

  Future<void> appOpened() => _record('app_open', const {});

  Future<void> reciterSelected(String reciterId) =>
      _record('reciter_selected', {'reciter_id': reciterId});

  Future<void> audioPlay({
    required int surahNumber,
    required String reciterId,
  }) => _record('audio_play', {
    'surah_number': surahNumber,
    'reciter_id': reciterId,
  });

  Future<void> surahDownloaded(int surahNumber) =>
      _record('surah_downloaded', {'surah_number': surahNumber});

  Future<void> _record(String name, Map<String, Object> parameters) async {
    try {
      await _logEvent?.call(name: name, parameters: parameters);
    } catch (error) {
      debugPrint('Analytics could not log $name: $error');
    }
  }
}
