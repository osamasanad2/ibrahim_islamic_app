import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_mushaf/quran_mushaf.dart';

/// صفحة مصحف المدينة المطبوعة (15 سطرًا/604 صفحات) برسم Digital Khatt.
///
/// تُستخدم في القارئ الأساسي ومصحف التجويد وبطاقات معاينة الطبعات.
/// الخطوط مضمّنة في الحزمة (SIL OFL 1.1) وتعمل دون إنترنت.
class PrintedMushafPage extends StatelessWidget {
  final int pageNumber;
  final bool isNightMode;
  final bool tajweedColors;

  /// عرض ثابت اختياري (لبطاقات المعاينة المصغرة)؛ وإلا تُحتوى الصفحة
  /// داخل المساحة المتاحة كلها (عرضًا وارتفاعًا) وتُوسَّط فيها.
  final double? fixedWidth;

  /// إظهار رقم الصفحة أسفل إطار الصفحة المطبوعة بالأرقام العربية
  /// المشرقية (٠١٢٣…) كما في المصحف المطبوع. لا يظهر في المعاينات.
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

  /// ارتفاع شريط رقم الصفحة أسفل الإطار (فاصل + الرقم).
  static const double pageNumberHeight = 36;

  /// تحويل العدد إلى أرقام عربية مشرقية: 315 ← ٣١٥.
  static String arabicIndicNumerals(int value) {
    const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return value
        .toString()
        .split('')
        .map((c) => digits[int.tryParse(c) ?? 0])
        .join();
  }

  /// أكبر عرض للصفحة المطبوعة داخل [maxWidth]×[maxHeight] دون قصّ
  /// أو تشويه لنسبة الصفحة المطبوعة: إن كان الارتفاع هو القيد (شاشات
  /// قصيرة/عريضة) ملأت الصفحةُ الارتفاعَ المتاح كله، وإن كان العرض
  /// هو القيد (هواتف طويلة) ملأت العرضَ كله ووُسِّطت عموديًا فلا
  /// يتراكم الفراغ أسفلها. يُحجز ارتفاع رقم الصفحة من الارتفاع المتاح.
  static double fitWidth({
    required double maxWidth,
    required double maxHeight,
    required int pageNumber,
    bool showPageNumber = false,
  }) {
    if (!maxHeight.isFinite) return maxWidth;
    final reserved = showPageNumber ? pageNumberHeight : 0.0;
    final availableHeight = math.max(0.0, maxHeight - reserved);
    // نسبة ارتفاع الصفحة المطبوعة إلى عرضها ثابتة لكل الصفحات.
    final heightPerWidth =
        MushafKhattPage.heightFor(100, pageNumber.clamp(1, 604)) / 100;
    final widthByHeight = availableHeight / heightPerWidth;
    if (!maxWidth.isFinite) return widthByHeight;
    return math.min(maxWidth, widthByHeight);
  }

  @override
  Widget build(BuildContext context) {
    final ink = isNightMode ? const Color(0xFFE8DFCE) : const Color(0xFF1E1914);
    final paper =
        isNightMode ? const Color(0xFF121212) : const Color(0xFFFDF7E7);
    final accent =
        isNightMode ? const Color(0xFFD4AF37) : const Color(0xFF2E7D5B);
    final page = pageNumber.clamp(1, 604);

    Widget printedPage(double width) => MushafKhattPage(
          pageNumber: page,
          width: width,
          script: MushafScript.modern1421h,
          inkColor: ink,
          paperColor: paper,
          accentColor: accent,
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
        final frame = SizedBox(
          key: const ValueKey('printed_mushaf_page_frame'),
          width: width,
          height: MushafKhattPage.heightFor(width, page),
          child: printedPage(width),
        );
        final footer = showPageNumber
            ? SizedBox(
                height: pageNumberHeight,
                width: width,
                child: _PageNumber(pageNumber: page, accent: accent),
              )
            : null;

        if (!constraints.maxHeight.isFinite) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [frame, if (footer != null) footer],
            ),
          );
        }

        // الصفحة بأقصى احتواء ممكن دون قصّ أو تشويه لنسبتها المطبوعة
        // (1.485) ومتمركزة في المساحة فوق التذييل، ورقم الصفحة تذييل
        // ثابت أسفل الإطار: الفراغ المتبقي يتوزع حول الصفحة ولا
        // يتراكم أسفلها، والتذييل يملأ أسفل الإطار بصريًا.
        return Column(
          children: [
            Expanded(child: Center(child: frame)),
            if (footer != null) Center(child: footer),
          ],
        );
      },
    );
  }
}

/// رقم الصفحة أسفل إطارها، بخط أميري ولون هوية التطبيق (الأخضر نهارًا
/// والذهبي ليلًا) بين خطين زخرفيين كما في المصحف المطبوع.
class _PageNumber extends StatelessWidget {
  final int pageNumber;
  final Color accent;

  const _PageNumber({required this.pageNumber, required this.accent});

  @override
  Widget build(BuildContext context) {
    final lineColor = accent.withValues(alpha: 0.55);
    return Semantics(
      label: 'صفحة ${PrintedMushafPage.arabicIndicNumerals(pageNumber)}',
      child: Row(
        children: [
          const Spacer(),
          Expanded(
            flex: 2,
            child: Divider(color: lineColor, thickness: 1),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              PrintedMushafPage.arabicIndicNumerals(pageNumber),
              key: const ValueKey('printed_mushaf_page_number'),
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: accent,
                height: 1.2,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Divider(color: lineColor, thickness: 1),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}
