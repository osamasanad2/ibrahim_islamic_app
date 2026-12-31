import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/theme/image_overlay_theme.dart';
import 'package:ibrahim/core/theme/portfolio_themes.dart';
import 'package:ibrahim/core/utils/date_utils.dart';
import 'package:ibrahim/features/home/presentation/home_screen.dart';
import 'package:ibrahim/generated/app_localizations.dart';

void main() {
  test('every palette gets the same strong darkening token per brightness', () {
    for (final palette in kPortfolioThemes) {
      final dark = buildPortfolioTheme(palette, isDark: true).imageOverlay;
      expect(dark.cardOverlay.a, closeTo(0.58, 0.001), reason: palette.id);
      expect(
        dark.cardOverlay.withValues(alpha: 1),
        palette.darkBg.withValues(alpha: 1),
        reason: palette.id,
      );
      expect(dark.gradientBase, palette.darkBg, reason: palette.id);
      expect(
        dark.gradientColors(palette.darkPrimary).first.a,
        closeTo(0.96, 0.001),
        reason: palette.id,
      );

      final light = buildPortfolioTheme(palette, isDark: false).imageOverlay;
      expect(light.cardOverlay.a, closeTo(0.55, 0.001), reason: palette.id);
      expect(
        light.cardOverlay.withValues(alpha: 1),
        palette.lightBg.withValues(alpha: 1),
        reason: palette.id,
      );
      // Prayer photo card text is white, so its gradient stays dark.
      expect(light.gradientBase, palette.darkBg, reason: palette.id);
    }
  });

  testWidgets('ayah card uses the unified token overlay', (tester) async {
    final theme = buildPortfolioTheme(kPortfolioThemes[1], isDark: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: const Scaffold(
          body: CompactVerseCard(
            verse: DailyVerse(
              arabic: 'وَتَوَكَّلْ عَلَى اللَّهِ',
              translation: 'And rely upon Allah',
              surah: 'الأحزاب',
              surahEn: 'Al-Ahzab',
              ayah: 3,
              surahNumber: 33,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final overlays = tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .where((b) => b.color == theme.imageOverlay.cardOverlay);
    expect(overlays, isNotEmpty);
    final text = tester.widget<Text>(find.textContaining('وَتَوَكَّلْ'));
    expect(text.style?.color, const Color(0xFFFFF8E7));
  });
}
