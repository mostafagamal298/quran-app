import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/audio/playback.dart';
import 'package:quran_app/audio/reciter.dart';
import 'package:quran_app/main.dart';
import 'package:quran_app/mushaf/quran.dart';
import 'package:quran_app/mushaf/reader_screen.dart';
import 'package:quran_app/mushaf/reading_state.dart';
import 'package:quran_app/mushaf/reading_widgets.dart';
import 'package:quran_app/mushaf/tafsir.dart';
import 'package:quran_app/worship/daily_ayah.dart';
import 'package:quran_app/worship/worship_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Quran quran;
  late Directory directory;
  late ReadingStore store;

  setUpAll(() async => quran = await Quran.load(rootBundle));
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('mushaf-widget-');
    store = await ReadingStore.open(directory.path);
  });
  tearDown(() async {
    await store.close();
    await directory.delete(recursive: true);
  });

  Future<void> launch(
    WidgetTester tester, {
    RecitationController? recitation,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          readingStoreProvider.overrideWith((ref) async => store),
          if (recitation != null)
            recitationProvider.overrideWith(() => recitation),
        ],
        child: const QuranApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await store.close();
    store = await ReadingStore.open(directory.path);
    await launch(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder ayah(AyahRef ref) => find.byKey(ValueKey(ref));

  void testReader(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      // Drive frames while letting Hive's file I/O complete on the real clock.
      await tester.runAsync(() async {
        try {
          await body(tester);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          await store.close();
        }
      });
    });
  }

  testReader('selects dark from the library theme menu', (tester) async {
    await launch(tester);
    final home = find.byKey(const Key('surah-1'));
    final menu = find.byTooltip('مظهر التطبيق');
    final options = find.byType(CheckedPopupMenuItem<ThemeMode>);
    expect(Theme.of(tester.element(home)).brightness, Brightness.light);

    await tap(tester, menu);
    expect(find.text('فاتح'), findsOneWidget);
    expect(find.text('حسب نظام الجهاز'), findsOneWidget);
    expect(
      tester
          .widgetList<CheckedPopupMenuItem<ThemeMode>>(options)
          .singleWhere((item) => item.checked)
          .value,
      ThemeMode.light,
    );
    await tap(
      tester,
      find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'غامق'),
    );
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    expect(Theme.of(tester.element(home)).brightness, Brightness.dark);

    await tap(tester, menu);
    expect(
      tester
          .widgetList<CheckedPopupMenuItem<ThemeMode>>(options)
          .singleWhere((item) => item.checked)
          .value,
      ThemeMode.dark,
    );
  });

  testReader('reader tracks system brightness and can override it', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    platform.platformBrightnessTestValue = Brightness.light;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    await launch(tester);
    await tap(tester, find.byTooltip('مظهر التطبيق'));
    await tap(
      tester,
      find.widgetWithText(CheckedPopupMenuItem<ThemeMode>, 'حسب نظام الجهاز'),
    );
    expect(store.read().themeMode, ThemeMode.system);

    await tap(tester, find.byKey(const Key('surah-1')));
    await tap(tester, find.byTooltip('خيارات القراءة'));
    final toggle = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

    await tap(tester, toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(store.read().themeMode, ThemeMode.light);

    platform.platformBrightnessTestValue = Brightness.light;
    await tap(tester, toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(store.read().themeMode, ThemeMode.dark);
  });

  testReader('opens the exact daily ayah from the library card', (
    tester,
  ) async {
    await launch(tester);
    final card = find.byKey(const Key('daily-ayah'));
    final container = ProviderScope.containerOf(tester.element(card));
    final date = container.read(localDateProvider);
    final expected = dailyAyah(quran, date);
    await tap(tester, card);
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(ayah(expected.ref), findsOneWidget);
  });

  testReader('lists the surahs in Arabic with counts and a developer credit', (
    tester,
  ) async {
    await launch(tester);
    expect(find.text('نور القرآن'), findsOneWidget);
    final credit = find.text('تطوير: المهندس مصطفى جمال');
    expect(credit.hitTestable(), findsNothing);
    final first = find.byKey(const Key('surah-1'));
    expect(Directionality.of(tester.element(first)), TextDirection.rtl);
    expect(
      find.descendant(of: first, matching: find.text('٧ آيات')),
      findsOneWidget,
    );

    final last = find.byKey(const Key('surah-114'));
    await tester.scrollUntilVisible(last, 800);
    expect(
      find.descendant(of: last, matching: find.text('الناس')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: last, matching: find.text('٦ آيات')),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(credit, 160);
    expect(credit.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(credit).dy,
      greaterThan(tester.getBottomLeft(last).dy),
    );
  });

  testReader('adds a bookmark from an ayah and removes it after reopening', (
    tester,
  ) async {
    const saved = (surah: 1, ayah: 2);
    await launch(tester);
    await tap(tester, find.byKey(const Key('surah-1')));
    await tap(tester, ayah(saved));
    await tap(tester, find.text('إضافة علامة'));

    await restart(tester);
    await tap(tester, find.byTooltip('العلامات'));
    final label = find.text(ayahLabel(quran, saved));
    expect(label, findsOneWidget);
    await tap(tester, label);
    expect(ayah(saved).hitTestable(), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.byTooltip('إزالة العلامة'));
    expect(find.text('لا توجد علامات محفوظة'), findsOneWidget);

    await restart(tester);
    await tap(tester, find.byTooltip('العلامات'));
    expect(find.text('لا توجد علامات محفوظة'), findsOneWidget);
    expect(label, findsNothing);
  });

  testReader('auto-saves after scrolling and resumes the same ayah', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.byKey(const Key('surah-2')));
    final scrollable = find.descendant(
      of: find.byType(ReaderScreen),
      matching: find.byType(Scrollable),
    );
    await tester.drag(scrollable, const Offset(0, -500));
    await tester.pumpAndSettle();
    final saved = store.read().position!;
    expect(saved.ref.surah, 2);
    expect(saved.ref.ayah, greaterThan(1));
    expect(saved.mode, ReadingMode.surah);

    await restart(tester);
    final resume = find.byKey(const Key('resume-reading'));
    expect(
      find.descendant(
        of: resume,
        matching: find.text(ayahLabel(quran, saved.ref)),
      ),
      findsOneWidget,
    );
    await tap(tester, resume);
    expect(ayah(saved.ref).hitTestable(), findsOneWidget);
    expect(store.read().position, saved);
  });

  testReader(
    'switches modes, navigates Madani pages and restores reading options',
    (tester) async {
      await launch(tester);
      await tap(tester, find.byKey(const Key('surah-2')));
      await tap(tester, find.byTooltip('عرض الصفحة'));
      expect(find.text('صفحة ٢'), findsOneWidget);
      await tap(tester, find.byTooltip('الصفحة التالية'));
      expect(find.text('صفحة ٣'), findsOneWidget);
      expect(ayah((surah: 2, ayah: 6)).hitTestable(), findsOneWidget);
      await tap(tester, find.text('٣ / ٦٠٤'));
      await tester.enterText(find.byType(TextFormField), '٦٠٤');
      await tap(tester, find.text('انتقال'));
      expect(find.text('صفحة ٦٠٤'), findsOneWidget);
      expect(ayah((surah: 112, ayah: 1)).hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'الصفحة التالية',
              ),
            )
            .onPressed,
        isNull,
      );

      await tap(tester, find.byTooltip('خيارات القراءة'));
      await tap(tester, find.byTooltip('تكبير الخط'));
      await tap(tester, find.byType(SwitchListTile));
      await restart(tester);
      await tap(tester, find.byKey(const Key('resume-reading')));
      expect(find.text('صفحة ٦٠٤'), findsOneWidget);
      final first = ayah((surah: 112, ayah: 1));
      expect(Theme.of(tester.element(first)).brightness, Brightness.dark);
      final text = find.descendant(
        of: first,
        matching: find.text(quran.surah(112).ayahs.first.text),
      );
      expect(tester.widget<Text>(text).style?.fontSize, 32);
      expect(tester.widget<Text>(text).textDirection, TextDirection.rtl);
    },
  );

  testReader('keeps ayah text right to left inside a left-to-right layout', (
    tester,
  ) async {
    const firstRef = (surah: 1, ayah: 1);
    await launch(tester);
    final context = tester.element(find.byKey(const Key('surah-1')));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Directionality(
          textDirection: TextDirection.ltr,
          child: ReaderScreen(
            quran: quran,
            initialPosition: (ref: firstRef, mode: ReadingMode.surah),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final first = ayah(firstRef);
    expect(Directionality.of(tester.element(first)), TextDirection.ltr);
    final text = find.descendant(
      of: first,
      matching: find.text(quran.surah(1).ayahs.first.text),
    );
    expect(tester.widget<Text>(text).textDirection, TextDirection.rtl);
  });

  testReader('offers all seven reciters in Arabic in the reader', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.byKey(const Key('surah-2')));
    await tap(tester, find.byTooltip('الاستماع'));

    final picker = find.byType(DropdownButton<Reciter>);
    final items = tester.widget<DropdownButton<Reciter>>(picker).items!;
    expect(
      [for (final item in items) (item.child as Text).data],
      [
        'مشاري راشد العفاسي',
        'محمود خليل الحصري',
        'محمد صديق المنشاوي',
        'هزاع البلوشي',
        'ماهر المعيقلي',
        'ناصر القطامي',
        'بدر التركي',
      ],
    );

    const unavailable = 'هذه السورة غير متوفّرة بصوت القارئ المختار.';
    await tap(tester, picker);
    await tap(tester, find.text('هزاع البلوشي').hitTestable());
    expect(find.text(unavailable), findsOneWidget);

    await tap(tester, picker);
    await tap(tester, find.text('بدر التركي').hitTestable());
    expect(find.text(unavailable), findsNothing);
    expect(tester.widget<DropdownButton<Reciter>>(picker).value, Reciter.badr);
  });

  testReader('follows and highlights the playing ayah in both reader modes', (
    tester,
  ) async {
    final player = _TestRecitationController();
    await launch(tester, recitation: player);
    await tap(tester, find.byKey(const Key('surah-2')));

    const later = (surah: 2, ayah: 180);
    player.moveTo(later);
    await tester.pumpAndSettle();
    expect(ayah(later).hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: ayah(later), matching: find.byIcon(Icons.volume_up)),
      findsOneWidget,
    );

    await tap(tester, find.byTooltip('عرض الصفحة'));
    const first = (surah: 2, ayah: 1);
    player.moveTo(first);
    await tester.pumpAndSettle();
    expect(find.text('صفحة ٢'), findsOneWidget);
    expect(ayah(first).hitTestable(), findsOneWidget);
    expect(
      find.descendant(of: ayah(first), matching: find.byIcon(Icons.volume_up)),
      findsOneWidget,
    );
  });

  testReader('search opens an ayah in context and finds surah names', (
    tester,
  ) async {
    const result = (surah: 2, ayah: 255);
    await launch(tester);
    await tap(tester, find.byTooltip('البحث'));
    await tester.enterText(find.byType(TextField), 'لا تأخذه سنة ولا نوم');
    await tester.pumpAndSettle();
    await tap(tester, find.text(ayahLabel(quran, result)));
    expect(ayah(result).hitTestable(), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    await tester.enterText(find.byType(TextField), 'الاخلاص');
    await tester.pumpAndSettle();
    await tap(tester, find.text(quran.surah(112).name));
    expect(ayah((surah: 112, ayah: 1)).hitTestable(), findsOneWidget);
  });

  testReader('opens About from the library and shows the developer credit', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.byTooltip('حول التطبيق'));

    final credit = find.text('تطوير: المهندس مصطفى جمال');
    expect(credit.hitTestable(), findsOneWidget);
    expect(Directionality.of(tester.element(credit)), TextDirection.rtl);
    expect(find.text('الإصدار 1.0.0'), findsOneWidget);
    expect(find.text('المصادر'), findsOneWidget);
    expect(find.textContaining(Tafsir.publisher), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    expect(find.byKey(const Key('surah-1')), findsOneWidget);
  });

  testReader('opens Tafsir from the reader and the selected ayah options', (
    tester,
  ) async {
    const first = (surah: 1, ayah: 1);
    const second = (surah: 1, ayah: 2);
    final tafsir = await Tafsir.load(rootBundle);
    await launch(tester);
    await tap(tester, find.byKey(const Key('surah-1')));
    await tap(tester, find.byTooltip('تفسير الآية الظاهرة'));
    expect(find.text(ayahLabel(quran, first)), findsOneWidget);
    expect(find.text(tafsir.entries[first]!), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    await tap(tester, ayah(second));
    await tap(tester, find.text('تفسير الآية'));
    expect(find.text(ayahLabel(quran, second)), findsOneWidget);
    expect(find.text(tafsir.entries[second]!), findsOneWidget);
  });
}

class _TestRecitationController extends RecitationController {
  void moveTo(AyahRef ayah) {
    state = RecitationState(
      activeReciter: Reciter.alafasy,
      activeSurah: ayah.surah,
      playing: true,
      currentAyah: ayah,
    );
  }
}
