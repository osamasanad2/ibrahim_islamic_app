import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/date_utils.dart';
import 'package:ibrahim/features/home/presentation/widgets/daily_verse_card.dart';

void main() {
  testWidgets('ayah of day body is ivory white in dark theme', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DailyVerseCard(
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
    final text = tester.widget<Text>(find.textContaining('وَتَوَكَّلْ'));
    // Default MaterialApp theme is light: body must stay dark/readable.
    expect(text.style?.color, isNot(const Color(0xFFFFF8E7)));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const Scaffold(
          body: DailyVerseCard(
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
    final darkText = tester.widget<Text>(find.textContaining('وَتَوَكَّلْ'));
    expect(darkText.style?.color, const Color(0xFFFFF8E7));
  });
}
