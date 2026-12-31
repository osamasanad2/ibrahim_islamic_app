import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:ibrahim/core/providers/mushaf_style_provider.dart';
import 'package:ibrahim/core/storage/local_storage.dart';
import 'package:ibrahim/core/widgets/printed_mushaf_page.dart';
import 'package:ibrahim/features/quran/presentation/quran_mushaf_screen.dart';
import 'package:quran_mushaf/quran_mushaf.dart';

Widget _host(Widget child, Size size) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Center(
          child: SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // تحميل خط Digital Khatt وبيانات الصفحات قبل أي اختبار حتى لا
    // يكتمل التحميل بعد تخلص إطار الاختبار من الشجرة.
    await DigitalKhattFontLoader.ensureLoaded(MushafScript.modern1421h);
    await MadinaPageData.instance();
    final tempDir =
        await Directory.systemTemp.createTemp('ibrahim_mushaf_page_test');
    Hive.init(tempDir.path);
    for (final box in ['prayer_tracker', 'settings', 'progress', 'bookmarks']) {
      await Hive.openBox(box);
    }
  });

  group('PrintedMushafPage.fitWidth', () {
    test('tall phone: width-limited, fills width without distortion', () {
      final width = PrintedMushafPage.fitWidth(
        maxWidth: 360,
        maxHeight: 720,
        pageNumber: 315,
        showPageNumber: true,
      );
      expect(width, 360);
      // نسبة الصفحة المطبوعة محفوظة كما هي (~1.485) دون تشويه.
      expect(
        MushafKhattPage.heightFor(width, 315) / width,
        closeTo(1.485, 0.01),
      );
    });

    test('short/wide screen: height-limited, fills available height', () {
      final width = PrintedMushafPage.fitWidth(
        maxWidth: 800,
        maxHeight: 500,
        pageNumber: 315,
        showPageNumber: true,
      );
      expect(width, lessThan(800));
      expect(
        MushafKhattPage.heightFor(width, 315) +
            PrintedMushafPage.pageNumberHeight,
        closeTo(500, 0.001),
      );
    });

    test('arabic-indic numerals', () {
      expect(PrintedMushafPage.arabicIndicNumerals(1), '١');
      expect(PrintedMushafPage.arabicIndicNumerals(2), '٢');
      expect(PrintedMushafPage.arabicIndicNumerals(305), '٣٠٥');
      expect(PrintedMushafPage.arabicIndicNumerals(312), '٣١٢');
      expect(PrintedMushafPage.arabicIndicNumerals(315), '٣١٥');
      expect(PrintedMushafPage.arabicIndicNumerals(604), '٦٠٤');
    });
  });

  group('PrintedMushafPage layout', () {
    for (final page in [1, 2, 305, 312, 315, 604]) {
      testWidgets('page $page centered with footer page number',
          (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _host(
            PrintedMushafPage(pageNumber: page, showPageNumber: true),
            const Size(360, 720),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        final frame = tester.getRect(
          find.byKey(const ValueKey('printed_mushaf_page_frame')),
        );
        final number = tester.getRect(
          find.byKey(const ValueKey('printed_mushaf_page_number')),
        );
        expect(
          find.text(PrintedMushafPage.arabicIndicNumerals(page)),
          findsOneWidget,
        );
        // تملأ العرض، ومتمركزة أفقيًا داخل الحاوية (390-360)/2=15.
        expect(frame.width, closeTo(360, 0.001));
        expect(frame.left, closeTo(15, 0.001));
        // لا فراغ متراكم أسفل: التذييل ثابت في أسفل الحاوية،
        // والفراغ حول الصفحة موزع فوقها وتحتها بالتساوي تقريبًا.
        const containerTop = (844 - 720) / 2;
        const containerBottom = containerTop + 720;
        expect(number.bottom, lessThanOrEqualTo(containerBottom));
        expect(containerBottom - number.bottom, lessThan(12));
        final gapAbove = frame.top - containerTop;
        final gapBelowPage = number.top - frame.bottom;
        expect(gapAbove, greaterThan(0));
        expect((gapAbove - gapBelowPage).abs(), lessThan(40));
      });
    }

    testWidgets('light/dark and tajweed toggle render without overflow',
        (tester) async {
      for (final night in [false, true]) {
        for (final tajweed in [false, true]) {
          await tester.pumpWidget(
            _host(
              PrintedMushafPage(
                pageNumber: 315,
                isNightMode: night,
                tajweedColors: tajweed,
                showPageNumber: true,
              ),
              const Size(360, 720),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('٣١٥'), findsOneWidget);
        }
      }
    });

    testWidgets('small screen: no clipping, fills height, centered',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          const PrintedMushafPage(pageNumber: 315, showPageNumber: true),
          const Size(320, 420),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      final frame = tester.getRect(
        find.byKey(const ValueKey('printed_mushaf_page_frame')),
      );
      // الارتفاع هو القيد هنا: الصفحة + التذييل = الارتفاع المتاح.
      expect(
        frame.height + PrintedMushafPage.pageNumberHeight,
        closeTo(420, 0.001),
      );
      expect(frame.width, lessThan(320));
      expect(frame.left, greaterThan(0));
      expect(320 - frame.right, closeTo(frame.left, 0.001));
    });

    testWidgets('fixed-width preview shows no page number', (tester) async {
      await tester.pumpWidget(
        _host(
          const PrintedMushafPage(pageNumber: 312, fixedWidth: 104),
          const Size(160, 220),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('printed_mushaf_page_number')),
        findsNothing,
      );
    });
  });

  test('setEdition (sheet action) persists the chosen edition', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(mushafStyleProvider.notifier)
        .setEdition(MushafScriptEdition.amiriClassic);
    expect(
      container.read(mushafStyleProvider),
      MushafScriptEdition.amiriClassic,
    );
    expect(
      LocalStorage().getString('mushaf_script_edition'),
      MushafScriptEdition.amiriClassic.id,
    );
    // إعادة الافتراضية حتى لا تتأثر الاختبارات التالية.
    await container
        .read(mushafStyleProvider.notifier)
        .setEdition(MushafScriptEdition.madaniPrinted1421);
  });

  group('QuranMushafScreen', () {
    Future<ProviderContainer> pumpReader(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: QuranMushafScreen(initialPage: 315),
            ),
          ),
        ),
      );
      await tester.pump();
      return container;
    }

    testWidgets('RTL swipe: right goes to next page, left to previous',
        (tester) async {
      await pumpReader(tester);
      expect(find.textContaining('صفحة 315'), findsOneWidget);
      expect(find.text('٣١٥'), findsOneWidget);

      // سحب نحو اليمين = الصفحة التالية في المصحف العربي.
      await tester.drag(find.byType(PageView), const Offset(320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة 316'), findsOneWidget);
      expect(find.text('٣١٦'), findsOneWidget);

      // سحب نحو اليسار = الصفحة السابقة.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة 315'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة 314'), findsOneWidget);
      expect(find.text('٣١٤'), findsOneWidget);
    });

    testWidgets(
        'edition button beside index switches edition, keeps page, persists',
        (tester) async {
      final container = await pumpReader(tester);
      expect(
        container.read(mushafStyleProvider),
        MushafScriptEdition.madaniPrinted1421,
      );

      // الزر بجانب زر الفهرس في الترويسة.
      final editionButton = find.byKey(const ValueKey('mushaf_edition_button'));
      final indexButton = find.byIcon(Icons.format_list_bulleted);
      expect(editionButton, findsOneWidget);
      expect(indexButton, findsOneWidget);
      final editionCenter = tester.getCenter(editionButton);
      final indexCenter = tester.getCenter(indexButton);
      expect((editionCenter.dy - indexCenter.dy).abs(), lessThan(1));
      expect((editionCenter.dx - indexCenter.dx).abs(), lessThanOrEqualTo(48));

      await tester.tap(editionButton);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('mushaf_edition_sheet')),
        findsOneWidget,
      );
      for (final edition in MushafScriptEdition.values) {
        expect(
          find.byKey(ValueKey('mushaf_edition_${edition.id}')),
          findsOneWidget,
        );
      }
      // علامة اختيار على الطبعة المطبوعة الافتراضية.
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('mushaf_edition_amiriClassic')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      // الورقة أُغلقت، التبديل فوري ومحفوظ، ونبقى على نفس الصفحة.
      expect(find.byKey(const ValueKey('mushaf_edition_sheet')), findsNothing);
      expect(
        container.read(mushafStyleProvider),
        MushafScriptEdition.amiriClassic,
      );
      expect(find.textContaining('صفحة 315'), findsOneWidget);

      // إعادة الفتح: العلامة انتقلت للطبعة الجديدة، والعودة للمطبوعة
      // تعيد رقم الصفحة بالتذييل على نفس الصفحة.
      await tester.tap(editionButton);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('mushaf_edition_madaniPrinted1421')),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(
        container.read(mushafStyleProvider),
        MushafScriptEdition.madaniPrinted1421,
      );
      expect(find.textContaining('صفحة 315'), findsOneWidget);
      expect(find.text('٣١٥'), findsOneWidget);
    });
  });
}
