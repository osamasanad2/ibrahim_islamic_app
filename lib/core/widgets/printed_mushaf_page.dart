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

  /// صندوق رقم الصفحة يقطع شريط الزخرفة السفلي نفسه كالمصحف
  /// المطبوع، فلا ارتفاع إضافيًا له خارج الإطار.
  static const double pageNumberHeight = 0;

  /// عرض شريط الزخرفة الكثيف والحدود من كل جهة؛ نص الصفحة أضيق
  /// من الإطار بمقدار ضعفها.
  static const double frameInset = 30;

  /// الشريط العلوي بخرطوشتي السورة والجزء والفاصل تحته حتى النص.
  static const double headerHeight = 38;

  /// الشريط السفلي بصندوق رقم الصفحة والفاصل فوقه حتى النص.
  static const double frameVerticalPadding = 38;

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
        final textHeight = MushafKhattPage.heightFor(textWidth, page);
        final framed = SizedBox(
          key: const ValueKey('printed_mushaf_ornamental_frame'),
          width: width,
          height: textHeight + frameExtraHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _OrnamentalFramePainter(palette)),
              ),
              Positioned(
                left: frameInset,
                top: headerHeight,
                width: textWidth,
                height: textHeight,
                child: SizedBox(
                  key: const ValueKey('printed_mushaf_page_frame'),
                  child: printedPage(textWidth),
                ),
              ),
              // خرطوشتا السورة والجزء تقطعان شريط الزخرفة العلوي
              // كما في المصحف المطبوع.
              Positioned(
                left: frameInset + 6,
                right: frameInset + 6,
                top: 3,
                height: 30,
                child: _FrameHeader(page: page, palette: palette),
              ),
              // صندوق رقم الصفحة يقطع الشريط السفلي منتصفًا.
              Positioned(
                left: 0,
                right: 0,
                bottom: 3,
                height: 30,
                child: Center(
                  child: _PageNumberBox(pageNumber: page, palette: palette),
                ),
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

/// ألوان برواز المصحف المطبوع: ورق كريمي وأحمر وأخضر وذهبي نهارًا
/// كالمصحف الورقي، وورق داكن دافئ بالألوان نفسها مقروءة ليلًا.
class _FramePalette {
  final Color ink;
  final Color paper;
  final Color accent; // الأخضر
  final Color gold;
  final Color red;
  final Color band; // خلفية شريط الزخرفة والخراطيش

  const _FramePalette({
    required this.ink,
    required this.paper,
    required this.accent,
    required this.gold,
    required this.red,
    required this.band,
  });

  factory _FramePalette.of(bool isNightMode) => isNightMode
      ? const _FramePalette(
          ink: Color(0xFFEDE3CC),
          paper: Color(0xFF161310),
          accent: Color(0xFF4CAF83),
          gold: Color(0xFFD4AF37),
          red: Color(0xFFD96C5F),
          band: Color(0xFF211A12),
        )
      : const _FramePalette(
          ink: Color(0xFF201913),
          paper: Color(0xFFFBF3DC),
          accent: Color(0xFF1E6B4F),
          gold: Color(0xFFB8860B),
          red: Color(0xFFA93226),
          band: Color(0xFFF6EAC6),
        );
}

/// ترويسة الإطار كالمصحف المطبوع: خرطوشة اسم السورة يمينًا وخرطوشة
/// الجزء يسارًا، تقطعان شريط الزخرفة العلوي وبينهما الشريط نفسه.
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
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
              child: _Cartouche(
            key: const ValueKey('printed_mushaf_surah_header'),
            text: 'سورة ${PrintedMushafPage.surahNameForPage(page)}',
            palette: palette,
          )),
          const SizedBox(width: 40),
          Flexible(
              child: _Cartouche(
            key: const ValueKey('printed_mushaf_juz_header'),
            text: 'الجزء ${PrintedMushafPage.arabicIndicNumerals(juz)}',
            palette: palette,
          )),
        ],
      ),
    );
  }
}

/// خرطوشة ترويسة مستطيلة كالمطبوع: حدّ مزدوج رفيع وخلفية ورقية
/// تحجب زخرفة الشريط خلفها.
class _Cartouche extends StatelessWidget {
  final String text;
  final _FramePalette palette;

  const _Cartouche({super.key, required this.text, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 86),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: palette.paper,
        border: Border.all(color: palette.accent, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: palette.paper,
            blurRadius: 0,
            spreadRadius: 2.2,
          ),
          BoxShadow(
            color: palette.red.withValues(alpha: 0.55),
            blurRadius: 0,
            spreadRadius: 3.4,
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
            fontFamily: 'AmiriQuran',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: palette.ink,
            height: 1.25,
          ),
        ),
      ),
    );
  }
}

/// رقم الصفحة في صندوق صغير يقطع شريط الزخرفة السفلي منتصفًا كما
/// في المصحف المطبوع (مثل ٢٠٣).
class _PageNumberBox extends StatelessWidget {
  final int pageNumber;
  final _FramePalette palette;

  const _PageNumberBox({required this.pageNumber, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'صفحة ${PrintedMushafPage.arabicIndicNumerals(pageNumber)}',
      child: Container(
        key: const ValueKey('printed_mushaf_page_number_box'),
        constraints: const BoxConstraints(minWidth: 54),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(
          color: palette.paper,
          border: Border.all(color: palette.accent, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: palette.paper,
              blurRadius: 0,
              spreadRadius: 2.2,
            ),
            BoxShadow(
              color: palette.red.withValues(alpha: 0.55),
              blurRadius: 0,
              spreadRadius: 3.4,
            ),
          ],
        ),
        child: Text(
          PrintedMushafPage.arabicIndicNumerals(pageNumber),
          key: const ValueKey('printed_mushaf_page_number'),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'AmiriQuran',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: palette.ink,
            height: 1.25,
          ),
        ),
      ),
    );
  }
}

/// برواز المصحف المطبوع الحقيقي برسم متجهي: شريط زخرفة كثيف متكرر
/// (بتلة حمراء ومعيّن أخضر ونقاط ذهبية وأقواس) بين حدّين رفيعين
/// مزدوجين من الداخل والخارج، ووردات في الزوايا الأربع، على ورق
/// كريمي نهارًا وداكن دافئ ليلًا. لا يمسّ نص الصفحة.
class _OrnamentalFramePainter extends CustomPainter {
  final _FramePalette palette;

  const _OrnamentalFramePainter(this.palette);

  static const double _bandCenter = 15;
  static const double _step = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = palette.paper);
    // خلفية الشريط بين الحدّين الخارجي والداخلي.
    canvas.drawRect(rect.deflate(3), Paint()..color = palette.band);
    canvas.drawRect(rect.deflate(27), Paint()..color = palette.paper);

    _motifs(canvas, size);
    _corners(canvas, size);

    void rule(double inset, Color color, double width) {
      canvas.drawRect(
        rect.deflate(inset),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }

    // حدّان رفيعان مزدوجان خارج الشريط وداخله كالمطبوع.
    rule(1.6, palette.accent, 1.6);
    rule(4.2, palette.red.withValues(alpha: 0.8), 0.8);
    rule(25.8, palette.red.withValues(alpha: 0.8), 0.8);
    rule(28.4, palette.accent, 1.6);
  }

  /// وحدة الزخرفة المتكررة على الجهات الأربع، بتلتها نحو الخارج.
  void _motifs(Canvas canvas, Size size) {
    void side(double length, Offset origin, double angle) {
      final count = (length / _step).floor();
      if (count < 1) return;
      final start = (length - (count - 1) * _step) / 2;
      for (var i = 0; i < count; i++) {
        canvas.save();
        canvas.translate(origin.dx, origin.dy);
        canvas.rotate(angle);
        canvas.translate(start + i * _step, 0);
        _motif(canvas, i.isEven);
        canvas.restore();
      }
    }

    side(size.width - 2 * _bandCenter, const Offset(_bandCenter, _bandCenter),
        0);
    side(size.width - 2 * _bandCenter,
        Offset(size.width - _bandCenter, size.height - _bandCenter), math.pi);
    side(size.height - 2 * _bandCenter,
        Offset(_bandCenter, size.height - _bandCenter), -math.pi / 2);
    side(size.height - 2 * _bandCenter,
        Offset(size.width - _bandCenter, _bandCenter), math.pi / 2);
  }

  /// وحدة واحدة: بتلة حمراء للخارج، معيّن أخضر، نقطتان ذهبيتان،
  /// وقوسان أخضران صغيران على الجانبين.
  void _motif(Canvas canvas, bool alternate) {
    final petal = Path()
      ..moveTo(0, -10.5)
      ..quadraticBezierTo(4.6, -5.5, 3.4, -1)
      ..quadraticBezierTo(1.6, 1.6, 0, 2.2)
      ..quadraticBezierTo(-1.6, 1.6, -3.4, -1)
      ..quadraticBezierTo(-4.6, -5.5, 0, -10.5)
      ..close();
    canvas.drawPath(petal, Paint()..color = palette.red);
    canvas.drawCircle(
      const Offset(0, -5.2),
      1.5,
      Paint()..color = palette.paper,
    );

    final diamond = Path()
      ..moveTo(0, 2.6)
      ..lineTo(4.4, 7)
      ..lineTo(0, 11.4)
      ..lineTo(-4.4, 7)
      ..close();
    canvas.drawPath(
      diamond,
      Paint()..color = alternate ? palette.accent : palette.gold,
    );
    canvas.drawCircle(
      const Offset(0, 7),
      1.4,
      Paint()..color = palette.paper,
    );

    for (final dx in [-7.2, 7.2]) {
      canvas.drawCircle(
        Offset(dx, -3.4),
        1.7,
        Paint()..color = palette.gold,
      );
      canvas.drawCircle(
        Offset(dx, 4.6),
        1.7,
        Paint()..color = palette.red,
      );
      final arc = Path()
        ..moveTo(dx - 2.6, 9.6)
        ..quadraticBezierTo(dx, 5.8, dx + 2.6, 9.6);
      canvas.drawPath(
        arc,
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3,
      );
    }
  }

  /// وردة زاوية: مربع بمعيّنات متداخلة حمراء وخضراء وذهبية ونقاط.
  void _corners(Canvas canvas, Size size) {
    for (final corner in [
      const Offset(_bandCenter, _bandCenter),
      Offset(size.width - _bandCenter, _bandCenter),
      Offset(_bandCenter, size.height - _bandCenter),
      Offset(size.width - _bandCenter, size.height - _bandCenter),
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: corner, width: 25, height: 25),
        Paint()..color = palette.band,
      );
      void diamond(double radius, Color color) {
        final path = Path()
          ..moveTo(corner.dx, corner.dy - radius)
          ..lineTo(corner.dx + radius, corner.dy)
          ..lineTo(corner.dx, corner.dy + radius)
          ..lineTo(corner.dx - radius, corner.dy)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
      }

      diamond(11.5, palette.red);
      diamond(8.6, palette.paper);
      diamond(7.2, palette.accent);
      diamond(4.4, palette.gold);
      canvas.drawCircle(corner, 1.8, Paint()..color = palette.red);
      for (final d in [
        const Offset(-10, -10),
        const Offset(10, -10),
        const Offset(-10, 10),
        const Offset(10, 10),
      ]) {
        canvas.drawCircle(corner + d, 1.6, Paint()..color = palette.gold);
      }
    }
  }

  @override
  bool shouldRepaint(_OrnamentalFramePainter oldDelegate) =>
      oldDelegate.palette != palette;
}
