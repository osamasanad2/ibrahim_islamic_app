import 'package:flutter/material.dart';

/// Maps the live upcoming prayer name (Arabic or English) to its dedicated
/// atmospheric mosque sky background asset.
class PrayerBackgroundHelper {
  static String assetForPrayer(String prayerName) {
    final lower = prayerName.trim().toLowerCase();
    if (lower.contains('فجر') || lower.contains('fajr')) {
      return 'assets/images/prayers/fajr.jpg';
    }
    if (lower.contains('ظهر') ||
        lower.contains('dhuhr') ||
        lower.contains('zuhr') ||
        lower.contains('شروق') ||
        lower.contains('sunrise')) {
      return 'assets/images/prayers/dhuhr.jpg';
    }
    if (lower.contains('عصر') || lower.contains('asr')) {
      return 'assets/images/prayers/asr.jpg';
    }
    if (lower.contains('مغرب') || lower.contains('maghrib')) {
      return 'assets/images/prayers/maghrib.jpg';
    }
    if (lower.contains('عشاء') || lower.contains('isha')) {
      return 'assets/images/prayers/isha.jpg';
    }
    return 'assets/images/prayers/fajr.jpg';
  }

  /// Builds a smooth crossfading atmospheric background for the upcoming prayer.
  static Widget buildDynamicBackground(
    String prayerName, {
    required Color accentColor,
  }) {
    final asset = assetForPrayer(prayerName);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 700),
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      child: Stack(
        key: ValueKey(asset),
        fit: StackFit.expand,
        children: [
          Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: Alignment.centerLeft,
          ),
          // Readability gradient: darker on the text side (right in RTL),
          // transparent on the mosque/sky side (left in RTL).
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [
                  const Color(0xFF020B1C).withValues(alpha: 0.86),
                  const Color(0xFF041430).withValues(alpha: 0.56),
                  accentColor.withValues(alpha: 0.14),
                ],
                stops: const [0.0, 0.52, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
