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
      // نسبة نص الصفحة داخل الإطار محفوظة كما هي (~1.485) دون تشويه؛
      // النص أضيق من الإطار بحشوة الزخرفة من الجهتين.
      final textWidth = width - 2 * PrintedMushafPage.frameInset;
      expect(
        MushafKhattPage.heightFor(textWidth, 315) / textWidth,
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
      // الإطار كاملًا (نص + ترويسة + حشوة + صندوق الرقم) يملأ الارتفاع.
      expect(
        MushafKhattPage.heightFor(
              width - 2 * PrintedMushafPage.frameInset,
              315,
            ) +
            PrintedMushafPage.frameExtraHeight,
        closeTo(500, 0.001),
      );
    });

    test('arabic-indic numerals', () {
      expect(PrintedMushafPage.arabicIndicNumerals(1), '١');
      expect(PrintedMushafPage.arabicIndicNumerals(2), '٢');
      expect(PrintedMushafPage.arabicIndicNumerals(203), '٢٠٣');
      expect(PrintedMushafPage.arabicIndicNumerals(305), '٣٠٥');
      expect(PrintedMushafPage.arabicIndicNumerals(312), '٣١٢');
      expect(PrintedMushafPage.arabicIndicNumerals(315), '٣١٥');
      expect(PrintedMushafPage.arabicIndicNumerals(604), '٦٠٤');
    });

    test('surah/juz header data for key pages', () {
      // صفحة 203 من صورة المصحف المطبوع: سورة التوبة، الجزء 11.
      final expected = <int, (String, int)>{
        1: ('الفاتحة', 1),
        2: ('البقرة', 1),
        203: ('التوبة', 11),
        312: ('مريم', 16),
        106: ('النساء', 6),
        255: ('الرعد', 13),
        267: ('الحجر', 14),
        293: ('الإسراء', 15),
        313: ('طه', 16),
        315: ('طه', 16),
        359: ('النور', 18),
        510: ('محمد', 26),
        511: ('الفتح', 26),
        587: ('الانفطار', 30),
        603: ('الكافرون', 30),
        604: ('الإخلاص', 30),
      };
      for (final e in expected.entries) {
        expect(PrintedMushafPage.surahNameForPage(e.key), e.value.$1,
            reason: 'page ${e.key}');
        expect(juzHizbForPage(e.key).juz, e.value.$2, reason: 'page ${e.key}');
      }
    });
  });

  group('PrintedMushafPage layout', () {
    for (final page in [1, 2, 203, 312, 315, 604]) {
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
        // الإطار المزخرف يملأ العرض ومتمركز أفقيًا (390-360)/2=15،
        // ونص الصفحة داخله أضيق بحشوة الزخرفة من الجهتين دون قصّ.
        final ornamental = tester.getRect(
          find.byKey(const ValueKey('printed_mushaf_ornamental_frame')),
        );
        expect(ornamental.width, closeTo(360, 0.001));
        expect(ornamental.left, closeTo(15, 0.001));
        expect(
          frame.width,
          closeTo(360 - 2 * PrintedMushafPage.frameInset, 0.001),
        );
        expect(frame.left, closeTo(15 + PrintedMushafPage.frameInset, 0.001));
        // ترويسة السورة والجزء وصندوق رقم الصفحة أسفل الإطار منتصفًا.
        expect(
          find.byKey(const ValueKey('printed_mushaf_surah_header')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('printed_mushaf_juz_header')),
          findsOneWidget,
        );
        final box = tester.getRect(
          find.byKey(const ValueKey('printed_mushaf_page_number_box')),
        );
        expect(box.top, greaterThanOrEqualTo(ornamental.bottom - 38));
        expect((box.center.dx - ornamental.center.dx).abs(), lessThan(1));
        // لا فراغ متراكم أسفل: التذييل ثابت في أسفل الحاوية،
        // والفراغ حول الصفحة موزع فوقها وتحتها بالتساوي تقريبًا.
        const containerTop = (844 - 720) / 2;
        const containerBottom = containerTop + 720;
        expect(number.bottom, lessThanOrEqualTo(containerBottom));
        // الإطار متمركز عموديًا: الفراغ فوقه وتحته متساوٍ تقريبًا.
        final gapAbove = ornamental.top - containerTop;
        final gapBelow = containerBottom - ornamental.bottom;
        expect(gapAbove, greaterThan(0));
        expect((gapAbove - gapBelow).abs(), lessThan(2));
      });
    }

    testWidgets('light/dark and tajweed toggle render without overflow',
        (tester) async {
      for (final night in [false, true]) {
        for (final tajweed in [false, true]) {
          await tester.pumpWidget(
            _host(
              PrintedMushafPage(
                pageNumber: 203,
                isNightMode: night,
                tajweedColors: tajweed,
                showPageNumber: true,
              ),
              const Size(360, 720),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          // كصورة المصحف المطبوع صفحة 203: التوبة، الجزء ١١، الرقم ٢٠٣.
          expect(find.text('سورة التوبة'), findsOneWidget);
          expect(find.text('الجزء ١١'), findsOneWidget);
          expect(find.text('٢٠٣'), findsOneWidget);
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
      // الارتفاع هو القيد هنا: الإطار كاملًا = الارتفاع المتاح.
      final ornamental = tester.getRect(
        find.byKey(const ValueKey('printed_mushaf_ornamental_frame')),
      );
      expect(ornamental.height, closeTo(420, 0.001));
      expect(
        frame.height + PrintedMushafPage.frameExtraHeight,
        closeTo(420, 0.001),
      );
      expect(ornamental.width, lessThan(320));
      expect(ornamental.left, greaterThan(0));
      expect(320 - ornamental.right, closeTo(ornamental.left, 0.001));
    });

        testWidgets('small height + large font: page number does not overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 480),
              textScaler: TextScaler.linear(2),
            ),
            child: const Scaffold(
              body: PrintedMushafPage(pageNumber: 312, showPageNumber: true),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('٣١٢'), findsOneWidget);
      expect(find.text('سورة مريم'), findsOneWidget);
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
      expect(
        find.byKey(const ValueKey('printed_mushaf_ornamental_frame')),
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
      expect(find.textContaining('صفحة ٣١٥'), findsOneWidget);
      expect(find.text('٣١٥'), findsOneWidget);

      // سحب نحو اليمين = الصفحة التالية في المصحف العربي.
      await tester.drag(find.byType(PageView), const Offset(320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٣١٦'), findsOneWidget);
      expect(find.text('٣١٦'), findsOneWidget);

      // سحب نحو اليسار = الصفحة السابقة.
      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٣١٥'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-320, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٣١٤'), findsOneWidget);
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
      expect(find.textContaining('صفحة ٣١٥'), findsOneWidget);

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
      expect(find.textContaining('صفحة ٣١٥'), findsOneWidget);
      expect(find.text('٣١٥'), findsOneWidget);
    });
  });
}
