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

  /// عرض ثابت اختياري (لبطاقات المعاينة المصغرة)؛ وإلا يملأ العرض المتاح.
  final double? fixedWidth;

  final void Function(int surah, int ayah)? onAyahLongPress;

  const PrintedMushafPage({
    super.key,
    required this.pageNumber,
    this.isNightMode = false,
    this.tajweedColors = false,
    this.fixedWidth,
    this.onAyahLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final ink = isNightMode
        ? const Color(0xFFE8DFCE)
        : const Color(0xFF1E1914);
    final paper = isNightMode
        ? const Color(0xFF121212)
        : const Color(0xFFFDF7E7);
    final accent = isNightMode
        ? const Color(0xFFD4AF37)
        : const Color(0xFF2E7D5B);

    Widget page(double width) => MushafKhattPage(
          pageNumber: pageNumber.clamp(1, 604),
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

    if (fixedWidth != null) return page(fixedWidth!);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        return SingleChildScrollView(
          child: Center(child: page(width)),
        );
      },
    );
  }
}
