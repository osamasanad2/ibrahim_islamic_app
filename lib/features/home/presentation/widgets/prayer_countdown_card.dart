import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/utils/prayer_background_helper.dart';
import '../../../../core/utils/prayer_calculator.dart';

class PrayerCountdownCard extends StatefulWidget {
  final PrayerScheduleModel schedule;
  const PrayerCountdownCard({super.key, required this.schedule});

  @override
  State<PrayerCountdownCard> createState() => _PrayerCountdownCardState();
}

class _PrayerCountdownCardState extends State<PrayerCountdownCard> {
  late Timer _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _update();
    });
  }

  void _update() {
    setState(() {
      _remaining = widget.schedule.timeUntilNextPrayer;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseCard = theme.cardColor;

    return GestureDetector(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                cs.primary.withValues(alpha: isDark ? 0.28 : 0.20),
                baseCard,
              ),
              Color.alphaBlend(
                cs.primary.withValues(alpha: isDark ? 0.14 : 0.08),
                baseCard,
              ),
              baseCard,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
          border: Border.all(
            color: cs.primary.withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.radiusXl - 1),
          child: Stack(
            children: [
              Positioned.fill(
                child: PrayerBackgroundHelper.buildDynamicBackground(
                  context,
                  widget.schedule.nextPrayerName,
                  accentColor: cs.primary,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppDimensions.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusFull,
                            ),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.40),
                            ),
                          ),
                          child: Text(
                            'الصلاة القادمة',
                            style: TextStyle(
                              color: cs.primary,
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Icon(
                            Icons.mosque_rounded,
                            color: cs.primary,
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.sm),
                    Text(
                      widget.schedule.nextPrayerName,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontFamily: 'Amiri',
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.xs),
                    Text(
                      _formatDuration(_remaining),
                      style: TextStyle(
                        color: cs.primary,
                        fontFamily: 'Inter',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.sm),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'اضغط لرؤية جميع المواقيت',
                          style: TextStyle(
                            color: cs.onSurface.withValues(alpha: 0.72),
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: cs.primary.withValues(alpha: 0.75),
                          size: 10,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MosqueSkylinePainter extends CustomPainter {
  final Color accentColor;
  final bool isDark;

  const _MosqueSkylinePainter({
    required this.accentColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft radial glow behind the moon on the left side
    final moonCenter = Offset(w * 0.17, h * 0.30);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: isDark ? 0.28 : 0.22),
          accentColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: moonCenter, radius: h * 0.42));
    canvas.drawCircle(moonCenter, h * 0.42, glowPaint);

    // Glowing crescent moon
    final moonRadius = math.min(w, h) * 0.10;
    final moonPath = Path()
      ..addOval(Rect.fromCircle(center: moonCenter, radius: moonRadius));
    final cutoutPath = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(
            moonCenter.dx + moonRadius * 0.42,
            moonCenter.dy - moonRadius * 0.16,
          ),
          radius: moonRadius * 0.86,
        ),
      );
    final crescent = Path.combine(
      PathOperation.difference,
      moonPath,
      cutoutPath,
    );
    canvas.drawPath(
      crescent,
      Paint()
        ..color = accentColor.withValues(alpha: isDark ? 0.48 : 0.38)
        ..style = PaintingStyle.fill,
    );

    // Atmospheric mosque silhouette on the left side
    final silhouettePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accentColor.withValues(alpha: isDark ? 0.22 : 0.16),
          accentColor.withValues(alpha: isDark ? 0.08 : 0.05),
        ],
      ).createShader(Rect.fromLTWH(0, h * 0.35, w * 0.55, h * 0.65))
      ..style = PaintingStyle.fill;

    final path = Path();
    final baseY = h;
    final horizonY = h * 0.82;

    path.moveTo(0, baseY);
    path.lineTo(0, horizonY);

    // Left minaret
    final m1X = w * 0.06;
    path.lineTo(m1X - 4, horizonY);
    path.lineTo(m1X - 3, h * 0.48);
    path.lineTo(m1X, h * 0.40);
    path.lineTo(m1X + 3, h * 0.48);
    path.lineTo(m1X + 4, horizonY);

    // Small side dome
    path.lineTo(w * 0.11, horizonY);
    path.quadraticBezierTo(w * 0.15, h * 0.64, w * 0.19, horizonY);

    // Main central dome
    path.lineTo(w * 0.21, horizonY);
    path.cubicTo(
      w * 0.21,
      h * 0.54,
      w * 0.35,
      h * 0.54,
      w * 0.35,
      horizonY,
    );

    // Right minaret
    final m2X = w * 0.40;
    path.lineTo(m2X - 3.5, horizonY);
    path.lineTo(m2X - 2.5, h * 0.52);
    path.lineTo(m2X, h * 0.44);
    path.lineTo(m2X + 2.5, h * 0.52);
    path.lineTo(m2X + 3.5, horizonY);

    // Soft slope fading out toward the right
    path.quadraticBezierTo(w * 0.48, horizonY, w * 0.54, baseY);
    path.close();

    canvas.drawPath(path, silhouettePaint);
  }

  @override
  bool shouldRepaint(covariant _MosqueSkylinePainter oldDelegate) {
    return oldDelegate.accentColor != accentColor ||
        oldDelegate.isDark != isDark;
  }
}
