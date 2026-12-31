import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/utils/prayer_calculator.dart';

class PrayerTimesList extends StatelessWidget {
  final PrayerScheduleModel schedule;
  const PrayerTimesList({super.key, required this.schedule});

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseCard = theme.cardColor;

    final prayers = [
      ('الفجر', schedule.fajr, Icons.wb_twilight_rounded),
      ('الشروق', schedule.sunrise, Icons.wb_sunny_outlined),
      ('الظهر', schedule.dhuhr, Icons.wb_sunny_rounded),
      ('العصر', schedule.asr, Icons.wb_cloudy_rounded),
      ('المغرب', schedule.maghrib, Icons.nights_stay_outlined),
      ('العشاء', schedule.isha, Icons.bedtime_rounded),
    ];

    return GestureDetector(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.sm,
          AppDimensions.md,
          AppDimensions.sm,
          AppDimensions.sm,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                cs.primary.withValues(alpha: isDark ? 0.16 : 0.10),
                baseCard,
              ),
              baseCard,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.40),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.14),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < prayers.length; i++) ...[
                    Expanded(
                      child: _buildPrayerColumn(
                        context: context,
                        name: prayers[i].$1,
                        time: prayers[i].$2,
                        icon: prayers[i].$3,
                        isNext: prayers[i].$1 == schedule.nextPrayerName,
                      ),
                    ),
                    if (i < prayers.length - 1)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: 8,
                        endIndent: 8,
                        color: cs.primary.withValues(alpha: 0.16),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            Divider(
              height: 1,
              thickness: 1,
              color: cs.primary.withValues(alpha: 0.14),
            ),
            Padding(
              padding: const EdgeInsets.only(
                top: AppDimensions.xs,
                left: AppDimensions.xs,
                right: AppDimensions.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 13,
                    color: cs.primary.withValues(alpha: 0.80),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'مواقيت الصلاة اليوم',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.72),
                      fontFamily: 'Amiri',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'التالي: ${schedule.nextPrayerName}',
                    style: TextStyle(
                      color: cs.primary,
                      fontFamily: 'Amiri',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 10,
                    color: cs.primary.withValues(alpha: 0.70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerColumn({
    required BuildContext context,
    required String name,
    required DateTime time,
    required IconData icon,
    required bool isNext,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: isNext
          ? BoxDecoration(
              color: cs.primary.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              border: Border.all(
                color: cs.primary,
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.24),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 17,
            color: isNext ? cs.primary : cs.onSurface.withValues(alpha: 0.62),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              maxLines: 1,
              style: TextStyle(
                color: isNext ? cs.primary : cs.onSurface.withValues(alpha: 0.82),
                fontFamily: 'Amiri',
                fontSize: 12,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _formatTime(time),
              maxLines: 1,
              style: TextStyle(
                color: isNext ? cs.onSurface : cs.onSurface.withValues(alpha: 0.72),
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
          if (isNext) ...[
            const SizedBox(height: 5),
            Container(
              width: 18,
              height: 3,
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                boxShadow: [
                  BoxShadow(
                    color: cs.primary.withValues(alpha: 0.75),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
