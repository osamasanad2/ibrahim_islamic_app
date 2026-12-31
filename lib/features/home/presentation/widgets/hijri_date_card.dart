import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_dimensions.dart';

class HijriDateCard extends StatefulWidget {
  const HijriDateCard({super.key});

  @override
  State<HijriDateCard> createState() => _HijriDateCardState();
}

class _HijriDateCardState extends State<HijriDateCard> {
  late HijriCalendar _today;

  static const _dayNames = [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];
  static const _hijriMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الثاني',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
  static const _miladiMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();
    _today = HijriCalendar.now();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseCard = theme.cardColor;

    final now = DateTime.now();
    final dayName = _dayNames[now.weekday - 1];
    final hijriMonth = _hijriMonths[_today.hMonth - 1];
    final miladiMonth = _miladiMonths[now.month - 1];

    return GestureDetector(
      onTap: () => context.push('/calendar'),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.lg,
          vertical: AppDimensions.md,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                cs.primary.withValues(alpha: isDark ? 0.20 : 0.14),
                baseCard,
              ),
              baseCard,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.45),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.16),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.18),
                shape: BoxShape.circle,
                border: Border.all(
                  color: cs.primary.withValues(alpha: 0.45),
                ),
                boxShadow: [
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.20),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Icon(
                Icons.calendar_month_rounded,
                color: cs.primary,
                size: 21,
              ),
            ),
            const SizedBox(width: AppDimensions.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$dayName ${_today.hDay} $hijriMonth ${_today.hYear} هـ',
                    style: TextStyle(
                      color: cs.primary,
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${now.day} $miladiMonth ${now.year}م',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.70),
                      fontFamily: 'Amiri',
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: cs.primary.withValues(alpha: 0.65),
              size: 13,
            ),
          ],
        ),
      ),
    );
  }
}
