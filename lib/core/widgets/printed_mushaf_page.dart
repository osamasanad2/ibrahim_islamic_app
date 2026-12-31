import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_mushaf/quran_mushaf.dart';

import '../providers/mushaf_style_provider.dart' show juzHizbForPage;

/// صفحة مصحف المدينة المطبوعة (15 سطرًا/604 صفحات) برسم Digital Khatt.
///
/// تُستخدم في القارئ الأساسي ومصحف التجويد وبطاقات معاينة الطبعات.
/// الخطوط مضمّنة في الحزمة (SIL OFL 1.1) وتعمل دون إنترنت.
///
/// في القارئ ([showPageNumber]) تُعرض الصفحة داخل إطار مزخرف كالمصحف
/// المطبوع: حدود مزدوجة بسلسلة معيّنات وزخارف زوايا، وترويسة فيها
/// اسم السورة والجزء في خرطوشتين، ورقم الصفحة في صندوق صغير أسفل
/// الإطار منتصفًا (مثل ٢٠٣). الإطار لا يمسّ نص الصفحة: يُحسب عرضه
/// من المساحة المتاحة وتُحتوى الصفحة داخله بنسبتها المطبوعة دون قصّ
/// أو تشويه. المعاينات المصغرة ([fixedWidth]) تبقى بلا إطار.
class PrintedMushafPage extends StatelessWidget {
  final int pageNumber;
  final bool isNightMode;
  final bool tajweedColors;

  /// عرض ثابت اختياري (لبطاقات المعاينة المصغرة)؛ وإلا تُحتوى الصفحة
  /// داخل المساحة المتاحة كلها (عرضًا وارتفاعًا) وتُوسَّط فيها.
  final double? fixedWidth;

  /// إظهار الإطار المزخرف الكامل مع ترويسة السورة/الجزء ورقم الصفحة
  /// في صندوق أسفل الإطار بالأرقام العربية المشرقية (٠١٢٣…) كما في
  /// المصحف المطبوع. لا يظهر في المعاينات.
  final bool showPageNumber;

  final void Function(int surah, int ayah)? onAyahLongPress;

  const PrintedMushafPage({
    super.key,
    required this.pageNumber,
    this.isNightMode = false,
    this.tajweedColors = false,
    this.fixedWidth,
    this.showPageNumber = false,
    this.onAyahLongPress,
  });

  /// ارتفاع شريط رقم الصفحة أسفل الإطار (فاصل + الصندوق).
  static const double pageNumberHeight = 38;

  /// الحشوة الأفقية داخل الإطار المزخرف من كل جهة (شريط الزخرفة
  /// والحدود الداخلية)؛ نص الصفحة أضيق من الإطار بمقدار ضعفها.
  static const double frameInset = 16;

  /// ارتفاع ترويسة السورة/الجزء داخل الإطار مع الفاصل تحتها.
  static const double headerHeight = 36;

  /// الحشوة العمودية داخل الإطار فوق الترويسة وتحت النص.
  static const double frameVerticalPadding = 22;

  /// الارتفاع الإضافي الكلي حول نص الصفحة داخل الإطار وحوله:
  /// ترويسة + حشوة عمودية + صندوق رقم الصفحة.
  static const double frameExtraHeight =
      headerHeight + frameVerticalPadding + pageNumberHeight;

  /// تحويل العدد إلى أرقام عربية مشرقية: 203 ← ٢٠٣.
  static String arabicIndicNumerals(int value) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return value
        .toString()
        .split('')
        .map((c) => digits[int.tryParse(c) ?? 0])
        .join();
  }

  /// أول صفحة تبدأ فيها كل سورة في مصحف المدينة (604 صفحات)،
  /// مطابقة لبيانات `assets/quran/surah_pages.json`.
  static const List<int> _surahStartPages = [
    1, 2, 50, 77, 106, 128, 151, 177, 187, 208, //
    221, 235, 249, 255, 262, 267, 282, 293, 305, 312, //
    322, 332, 342, 350, 359, 367, 377, 385, 396, 404, //
    411, 415, 418, 428, 434, 440, 446, 453, 458, 467, //
    477, 483, 489, 496, 499, 502, 507, 510, 515, 518, //
    520, 523, 526, 528, 531, 534, 537, 542, 545, 549, //
    551, 553, 554, 556, 558, 560, 562, 564, 566, 568, //
    570, 572, 574, 575, 577, 578, 580, 582, 583, 585, //
    586, 587, 587, 589, 590, 591, 591, 592, 593, 594, //
    595, 595, 596, 596, 597, 597, 598, 598, 599, 599, //
    600, 600, 601, 601, 601, 602, 602, 602, 603, 603, //
    603, 604, 604, 604,
  ];

  static const List<String> _surahNames = [
    'الفاتحة',
    'البقرة',
    'آل عمران',
    'النساء',
    'المائدة',
    'الأنعام',
    'الأعراف',
    'الأنفال',
    'التوبة',
    'يونس',
    'هود',
    'يوسف',
    'الرعد',
    'إبراهيم',
    'الحجر',
    'النحل',
    'الإسراء',
    'الكهف',
    'مريم',
    'طه',
    'الأنبياء',
    'الحج',
    'المؤمنون',
    'النور',
    'الفرقان',
    'الشعراء',
    'النمل',
    'القصص',
    'العنكبوت',
    'الروم',
    'لقمان',
    'السجدة',
    'الأحزاب',
    'سبأ',
    'فاطر',
    'يس',
    'الصافات',
    'ص',
    'الزمر',
    'غافر',
    'فصلت',
    'الشورى',
    'الزخرف',
    'الدخان',
    'الجاثية',
    'الأحقاف',
    'محمد',
    'الفتح',
    'الحجرات',
    'ق',
    'الذاريات',
    'الطور',
    'النجم',
    'القمر',
    'الرحمن',
    'الواقعة',
    'الحديد',
    'المجادلة',
    'الحشر',
    'الممتحنة',
    'الصف',
    'الجمعة',
    'المنافقون',
    'التغابن',
    'الطلاق',
    'التحريم',
    'الملك',
    'القلم',
    'الحاقة',
    'المعارج',
    'نوح',
    'الجن',
    'المزمل',
    'المدثر',
    'القيامة',
    'الإنسان',
    'المرسلات',
    'النبأ',
    'النازعات',
    'عبس',
    'التكوير',
    'الانفطار',
    'المطففين',
    'الانشقاق',
    'البروج',
    'الطارق',
    'الأعلى',
    'الغاشية',
    'الفجر',
    'البلد',
    'الشمس',
    'الليل',
    'الضحى',
    'الشرح',
    'التين',
    'العلق',
    'القدر',
    'البينة',
    'الزلزلة',
    'العاديات',
    'القارعة',
    'التكاثر',
    'العصر',
    'الهمزة',
    'الفيل',
    'قريش',
    'الماعون',
    'الكوثر',
    'الكافرون',
    'النصر',
    'المسد',
    'الإخلاص',
    'الفلق',
    'الناس',
  ];

  /// رقم السورة التي تخصّها الصفحة (آخر سورة بدأت عندها أو قبلها)،
  /// وهو ما تعرضه ترويسة الإطار وشريط القارئ العلوي معًا.
  /// مثال: صفحة 203 ← 9 (التوبة).
  static int surahForPage(int page) {
    final p = page.clamp(1, 604);
    var surah = 1;
    for (var i = 0; i < _surahStartPages.length; i++) {
      if (_surahStartPages[i] <= p) surah = i + 1;
    }
    return surah;
  }

  /// اسم سورة الصفحة لترويسة الإطار. مثال: 203 ← «التوبة».
  static String surahNameForPage(int page) =>
      _surahNames[surahForPage(page) - 1];

  /// أكبر عرض للإطار المزخرف (أو للصفحة وحدها دون إطار) داخل
  /// [maxWidth]×[maxHeight] دون قصّ أو تشويه لنسبة الصفحة المطبوعة:
  /// إن كان الارتفاع هو القيد (شاشات قصيرة/عريضة) ملأ الإطارُ
  /// الارتفاعَ المتاح كله، وإن كان العرض هو القيد (هواتف طويلة) ملأ
  /// العرضَ كله ووُسِّط عموديًا فلا يتراكم الفراغ أسفله. يُحجز ارتفاع
  /// الترويسة والحشوة وصندوق رقم الصفحة من الارتفاع المتاح، وعرض
  /// النص داخل الإطار أضيق بمقدار [frameInset] من كل جهة.
  static double fitWidth({
    required double maxWidth,
    required double maxHeight,
    required int pageNumber,
    bool showPageNumber = false,
  }) {
    if (!maxHeight.isFinite) return maxWidth;
    // نسبة ارتفاع الصفحة المطبوعة إلى عرضها ثابتة لكل الصفحات.
    final heightPerWidth =
        MushafKhattPage.heightFor(100, pageNumber.clamp(1, 604)) / 100;
    final double widthByHeight;
    if (showPageNumber) {
      // الارتفاع الكلي = (العرض − 2×الحشوة) × النسبة + الارتفاع الإضافي.
      final textHeight = math.max(0.0, maxHeight - frameExtraHeight);
      widthByHeight = textHeight / heightPerWidth + 2 * frameInset;
    } else {
      widthByHeight = maxHeight / heightPerWidth;
    }
    if (!maxWidth.isFinite) return widthByHeight;
    return math.min(maxWidth, widthByHeight);
  }

  @override
  Widget build(BuildContext context) {
    final palette = _FramePalette.of(isNightMode);
    final page = pageNumber.clamp(1, 604);

    Widget printedPage(double width) => MushafKhattPage(
          pageNumber: page,
          width: width,
          script: MushafScript.modern1421h,
          inkColor: palette.ink,
          paperColor: palette.paper,
          accentColor: palette.accent,
          tajweedColors: tajweedColors,
          onLongPressAyah: onAyahLongPress == null
              ? null
              : (surah, ayah, details) => onAyahLongPress!(surah, ayah),
        );

    if (fixedWidth != null) return printedPage(fixedWidth!);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final width = fitWidth(
          maxWidth: maxWidth,
          maxHeight: constraints.maxHeight,
          pageNumber: page,
          showPageNumber: showPageNumber,
        );

        if (!showPageNumber) {
          final frame = SizedBox(
            key: const ValueKey('printed_mushaf_page_frame'),
            width: width,
            height: MushafKhattPage.heightFor(width, page),
            child: printedPage(width),
          );
          return Center(child: frame);
        }

        final textWidth = math.max(0.0, width - 2 * frameInset);
        final framed = SizedBox(
          key: const ValueKey('printed_mushaf_ornamental_frame'),
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomPaint(
                painter: _OrnamentalFramePainter(palette),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    frameInset,
                    10,
                    frameInset,
                    12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: headerHeight,
                        child: _FrameHeader(page: page, palette: palette),
                      ),
                      SizedBox(
                        key: const ValueKey('printed_mushaf_page_frame'),
                        width: textWidth,
                        height: MushafKhattPage.heightFor(textWidth, page),
                        child: printedPage(textWidth),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                height: pageNumberHeight,
                width: width,
                child: _PageNumberBox(pageNumber: page, palette: palette),
              ),
            ],
          ),
        );

        if (!constraints.maxHeight.isFinite) {
          return Center(child: framed);
        }

        // الإطار بأقصى احتواء ممكن دون قصّ أو تشويه لنسبة الصفحة
        // المطبوعة (1.485) ومتمركز في المساحة: الفراغ المتبقي يتوزع
        // حوله بالتساوي ولا يتراكم أسفله.
        return Center(child: framed);
      },
    );
  }
}

/// ألوان الإطار المزخرف بهوية التطبيق: ورق كريمي وأخضر وذهبي نهارًا،
/// وورق داكن دافئ وذهبي وأخضر مطفأ ليلًا.
class _FramePalette {
  final Color ink;
  final Color paper;
  final Color accent; // الأخضر نهارًا، الذهبي ليلًا
  final Color gold;
  final Color band; // خلفية شريط الزخرفة والخراطيش

  const _FramePalette({
    required this.ink,
    required this.paper,
    required this.accent,
    required this.gold,
    required this.band,
  });

  factory _FramePalette.of(bool isNightMode) => isNightMode
      ? const _FramePalette(
          ink: Color(0xFFE8DFCE),
          paper: Color(0xFF171410),
          accent: Color(0xFFD4AF37),
          gold: Color(0xFFD4AF37),
          band: Color(0xFF241E14),
        )
      : const _FramePalette(
          ink: Color(0xFF1E1914),
          paper: Color(0xFFFDF7E7),
          accent: Color(0xFF2E7D5B),
          gold: Color(0xFFC59B27),
          band: Color(0xFFF3E8C8),
        );
}

/// ترويسة الإطار كالمصحف المطبوع: خرطوشة اسم السورة يمينًا (بداية
/// الاتجاه العربي) وخرطوشة الجزء يسارًا وبينهما زخرفة معيّن.
class _FrameHeader extends StatelessWidget {
  final int page;
  final _FramePalette palette;

  const _FrameHeader({required this.page, required this.palette});

  @override
  Widget build(BuildContext context) {
    final juz = juzHizbForPage(page).juz;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        children: [
          Flexible(
            child: _Cartouche(
              key: const ValueKey('printed_mushaf_surah_header'),
              text: 'سورة ${PrintedMushafPage.surahNameForPage(page)}',
              palette: palette,
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _diamond(palette.gold, 7),
                const SizedBox(width: 6),
                _diamond(palette.accent, 9),
                const SizedBox(width: 6),
                _diamond(palette.gold, 7),
              ],
            ),
          ),
          Flexible(
            child: _Cartouche(
              key: const ValueKey('printed_mushaf_juz_header'),
              text: 'الجزء ${PrintedMushafPage.arabicIndicNumerals(juz)}',
              palette: palette,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _diamond(Color color, double size) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: Container(width: size, height: size, color: color),
    );
  }
}

/// خرطوشة ترويسة: نص أميري داخل إطار مزدوج الحواف بخلفية مذهّبة خفيفة.
class _Cartouche extends StatelessWidget {
  final String text;
  final _FramePalette palette;

  const _Cartouche({super.key, required this.text, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: palette.band,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.gold, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: palette.accent.withValues(alpha: 0.35),
            blurRadius: 0,
            spreadRadius: 1.6,
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          maxLines: 1,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: palette.accent,
            height: 1.25,
          ),
        ),
      ),
    );
  }
}

/// رقم الصفحة في صندوق صغير أسفل الإطار منتصفًا كما في المصحف
/// المطبوع (مثل ٢٠٣)، تحفّه خطوط زخرفية بمعيّنات.
class _PageNumberBox extends StatelessWidget {
  final int pageNumber;
  final _FramePalette palette;

  const _PageNumberBox({required this.pageNumber, required this.palette});

  @override
  Widget build(BuildContext context) {
    final lineColor = palette.gold.withValues(alpha: 0.7);
    return Semantics(
      label: 'صفحة ${PrintedMushafPage.arabicIndicNumerals(pageNumber)}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ornamentalLine(lineColor, palette.accent),
          const SizedBox(width: 10),
          Container(
            key: const ValueKey('printed_mushaf_page_number_box'),
            constraints: const BoxConstraints(minWidth: 52),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: palette.band,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: palette.gold, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: palette.accent.withValues(alpha: 0.35),
                  blurRadius: 0,
                  spreadRadius: 1.6,
                ),
              ],
            ),
            child: Text(
              PrintedMushafPage.arabicIndicNumerals(pageNumber),
              key: const ValueKey('printed_mushaf_page_number'),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: palette.accent,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: 10),
          _ornamentalLine(lineColor, palette.accent),
        ],
      ),
    );
  }

  static Widget _ornamentalLine(Color line, Color diamond) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(width: 6, height: 6, color: diamond),
        ),
        Container(width: 34, height: 1.2, color: line),
      ],
    );
  }
}

/// رسم الإطار المزخرف: حدّ خارجي سميك بلون الهوية، شريط زخرفة
/// بسلسلة معيّنات متناوبة الألوان، حدّ داخلي ذهبي، وزخرفة معيّن
/// مزدوجة في الزوايا الأربع كإطارات المصحف المطبوع.
class _OrnamentalFramePainter extends CustomPainter {
  final _FramePalette palette;

  const _OrnamentalFramePainter(this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // شريط الزخرفة بين الحدّين.
    final bandPaint = Paint()..color = palette.band;
    canvas.drawRect(rect, bandPaint);
    canvas.drawRect(
      rect.deflate(11),
      Paint()..color = palette.paper,
    );

    final outer = Paint()
      ..color = palette.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    canvas.drawRect(rect.deflate(1.2), outer);

    final inner = Paint()
      ..color = palette.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRect(rect.deflate(11), inner);
    canvas.drawRect(
      rect.deflate(13.5),
      Paint()
        ..color = palette.accent.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // سلسلة معيّنات على منتصف الشريط (إزاحة 6.5 من الحافة).
    const inset = 6.5;
    const step = 22.0;
    var i = 0;
    void diamondAt(Offset center, double radius, Color color) {
      final path = Path()
        ..moveTo(center.dx, center.dy - radius)
        ..lineTo(center.dx + radius, center.dy)
        ..lineTo(center.dx, center.dy + radius)
        ..lineTo(center.dx - radius, center.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    Color chainColor(int n) => n.isEven ? palette.gold : palette.accent;
    for (var x = inset + step; x < size.width - inset - 4; x += step) {
      diamondAt(Offset(x, inset), 3.2, chainColor(i));
      diamondAt(Offset(x, size.height - inset), 3.2, chainColor(i + 1));
      i++;
    }
    i = 0;
    for (var y = inset + step; y < size.height - inset - 4; y += step) {
      diamondAt(Offset(inset, y), 3.2, chainColor(i + 1));
      diamondAt(Offset(size.width - inset, y), 3.2, chainColor(i));
      i++;
    }

    // زخارف الزوايا: معيّن كبير بلون الهوية داخله معيّن ذهبي ونقطة.
    for (final corner in [
      const Offset(inset, inset),
      Offset(size.width - inset, inset),
      Offset(inset, size.height - inset),
      Offset(size.width - inset, size.height - inset),
    ]) {
      diamondAt(corner, 6.5, palette.accent);
      diamondAt(corner, 4.2, palette.gold);
      canvas.drawCircle(corner, 1.6, Paint()..color = palette.paper);
    }
  }

  @override
  bool shouldRepaint(_OrnamentalFramePainter oldDelegate) =>
      oldDelegate.palette != palette;
}
