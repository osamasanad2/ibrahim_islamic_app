import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/features/adhkar/data/comprehensive_duas.dart';
import 'package:ibrahim/features/adhkar/presentation/dua_collection_tab.dart';

void main() {
  group('الأدعية الشاملة', () {
    test('تبدأ بالحمد ثم الصلاة على النبي ثم الاستغفار', () {
      final sections = <String>[];
      for (final e in kComprehensiveDuas) {
        if (!sections.contains(e.section)) sections.add(e.section);
      }
      expect(sections.take(3), [
        'حمد الله والثناء',
        'الصلاة على النبي ﷺ',
        'الاستغفار والتوبة',
      ]);
      expect(sections, containsAll(['الرزق', 'الشفاء والعافية', 'الوالدين']));
    });

    test('كل دعاء له مصدر وعدد موجب', () {
      for (final e in [...kComprehensiveDuas, ...kProphetDuas]) {
        expect(e.text.trim(), isNotEmpty);
        expect(e.source.trim(), isNotEmpty, reason: e.text);
        expect(e.count, greaterThan(0));
      }
      expect(kComprehensiveDuas.length, greaterThanOrEqualTo(15));
    });
  });

  group('أدعية الرسول ﷺ', () {
    test('تبدأ بدعاء قنوت الوتر', () {
      expect(kProphetDuas.first.section, 'قنوت الوتر');
      expect(kProphetDuas.first.text, contains('اهْدِنَا فِيمَنْ هَدَيْتَ'));
      expect(kProphetDuas.length, greaterThanOrEqualTo(10));
    });
  });

  testWidgets('التبويبة تعرض الأقسام والمصادر والبحث يصفّي', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: DuaCollectionTab(
              entries: kComprehensiveDuas,
              intro: 'مقدمة',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('حمد الله والثناء'), findsWidgets);
    expect(find.textContaining('رواه البخاري'), findsWidgets);
    expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);

    await tester.enterText(find.byType(TextField), 'الرزق');
    await tester.pump();
    expect(find.textContaining('اكْفِنِي بِحَلَالِكَ'), findsOneWidget);
    expect(find.textContaining('سيد الاستغفار'), findsNothing);
  });
}
