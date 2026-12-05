import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
// Keep the SDK-provided Material library to avoid an external UI dependency.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app_analytics.dart';
import 'mushaf/library_screen.dart';
import 'mushaf/reading_state.dart';
import 'worship/reminders.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('data/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Amiri Quran'], license);
  });
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.example.quran_app.recitation',
    androidNotificationChannelName: 'تلاوة القرآن',
    androidNotificationOngoing: true,
    androidStopForegroundOnPause: false,
  );
  final analytics = await _initializeAnalytics();
  runApp(
    ProviderScope(
      overrides: [analyticsProvider.overrideWithValue(analytics)],
      child: const QuranApp(),
    ),
  );
  unawaited(analytics.appOpened());
}

Future<AppAnalytics> _initializeAnalytics() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return const AppAnalytics();
  }
  try {
    // Android's default Firebase app is configured by google-services.json.
    await Firebase.initializeApp().timeout(const Duration(seconds: 5));
    final analytics = FirebaseAnalytics.instance;
    return AppAnalytics(
      logEvent: analytics.logEvent,
      navigatorObserver: FirebaseAnalyticsObserver(
        analytics: analytics,
        nameExtractor: (settings) => settings.name == Navigator.defaultRouteName
            ? 'home'
            : settings.name,
      ),
    );
  } catch (error) {
    debugPrint('Firebase Analytics initialization failed: $error');
    return const AppAnalytics();
  }
}

class QuranApp extends ConsumerWidget {
  const QuranApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(analyticsProvider);
    final quran = ref.watch(quranProvider);
    final store = ref.watch(readingStoreProvider);
    final themeMode = store.hasValue
        ? ref.watch(readingProvider.select((state) => state.themeMode))
        : ThemeMode.light;
    final failed = quran.hasError || store.hasError;

    return MaterialApp(
      title: 'نور القرآن',
      navigatorObservers: [?analytics.navigatorObserver],
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      // ignore: deprecated_member_use
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: themeMode,
      home: quran.hasValue && store.hasValue
          ? WorshipLifecycle(child: LibraryScreen(quran: quran.requireValue))
          : Scaffold(
              appBar: AppBar(title: const Text('نور القرآن')),
              body: Center(
                child: failed
                    ? FilledButton.icon(
                        onPressed: () {
                          if (quran.hasError) ref.invalidate(quranProvider);
                          if (store.hasError) {
                            ref.invalidate(readingStoreProvider);
                          }
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('تعذّر فتح المصحف. إعادة المحاولة'),
                      )
                    : const CircularProgressIndicator(),
              ),
            ),
    );
  }

  static ThemeData _theme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF28584A),
      brightness: brightness,
      surface: brightness == Brightness.light
          ? const Color(0xFFFCF8EF)
          : const Color(0xFF151C19),
    );
    return ThemeData(
      colorScheme: colors,
      appBarTheme: AppBarTheme(backgroundColor: colors.surface),
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
