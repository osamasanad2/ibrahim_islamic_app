import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/date_utils.dart';
import 'package:ibrahim/features/home/presentation/home_screen.dart';
import 'package:ibrahim/generated/app_localizations.dart';

const _verse = DailyVerse(
  arabic: 'وَتَوَكَّلْ عَلَى اللَّهِ',
  translation: 'And rely upon Allah',
  surah: 'الأحزاب',
  surahEn: 'Al-Ahzab',
  ayah: 3,
  surahNumber: 33,
);

Widget _app(ThemeData theme) => MaterialApp(
      theme: theme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      home: const Scaffold(body: CompactVerseCard(verse: _verse)),
    );

void main() {
  // Regression: PR #30 recolored the unused DailyVerseCard while the home
  // screen renders CompactVerseCard, so the ayah stayed blue on device.
  testWidgets('home ayah of day body is ivory white in dark theme',
      (tester) async {
    await tester.pumpWidget(_app(ThemeData.dark()));
    await tester.pumpAndSettle();
    final darkText = tester.widget<Text>(find.textContaining('وَتَوَكَّلْ'));
    expect(darkText.style?.color, const Color(0xFFFFF8E7));
    expect(darkText.style?.fontFamily, 'UthmanicHafs');
  });

  testWidgets('home ayah of day body stays dark in light theme',
      (tester) async {
    await tester.pumpWidget(_app(ThemeData.light()));
    await tester.pumpAndSettle();
    final lightText = tester.widget<Text>(find.textContaining('وَتَوَكَّلْ'));
    expect(lightText.style?.color, isNot(const Color(0xFFFFF8E7)));
  });
}
