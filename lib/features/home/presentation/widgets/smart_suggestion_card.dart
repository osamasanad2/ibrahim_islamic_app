import 'package:flutter/material.dart';
import '../../../../core/constants/app_dimensions.dart';

class SmartSuggestionCard extends StatelessWidget {
  const SmartSuggestionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final baseCard = theme.cardColor;
    final suggestion = _getSuggestion();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.alphaBlend(
              cs.primary.withValues(alpha: isDark ? 0.24 : 0.18),
              baseCard,
            ),
            baseCard,
          ],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        ),
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
        border: Border.all(
          color: cs.primary.withValues(alpha: 0.48),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: cs.primary.withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.md,
        vertical: AppDimensions.sm + 2,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  cs.primary.withValues(alpha: 0.30),
                  cs.primary.withValues(alpha: 0.14),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: cs.primary.withValues(alpha: 0.55),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.28),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Center(
              child: Text(
                suggestion.emoji,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اقتراح الآن',
                  style: TextStyle(
                    color: cs.primary,
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  suggestion.text,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            color: cs.primary.withValues(alpha: 0.75),
            size: 14,
          ),
          const SizedBox(width: AppDimensions.xs),
        ],
      ),
    );
  }

  _Suggestion _getSuggestion() {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 6) {
      return const _Suggestion('🌙', 'صلِّ ركعتي الفجر');
    } else if (hour >= 6 && hour < 9) {
      return const _Suggestion('🌅', 'أذكار الصباح');
    } else if (hour >= 12 && hour < 13) {
      return const _Suggestion('☀️', 'صلاة الظهر في وقتها');
    } else if (hour >= 15 && hour < 16) {
      return const _Suggestion('📖', 'اقرأ ورد القرآن');
    } else if (hour >= 18 && hour < 20) {
      return const _Suggestion('🌇', 'أذكار المساء');
    } else if (hour >= 20) {
      return const _Suggestion('⭐', 'قيام الليل');
    }
    return const _Suggestion('🤲', 'تذكّر الله دائماً');
  }
}

class _Suggestion {
  final String emoji;
  final String text;
  const _Suggestion(this.emoji, this.text);
}
