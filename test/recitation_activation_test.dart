import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/features/quran_recitation/quran_recitation_screen.dart';

void main() {
  testWidgets('activation banner offers one-time offline download',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RecitationActivationBanner(onActivate: () => tapped = true),
        ),
      ),
    );

    expect(find.textContaining('كلمة بكلمة دون إنترنت'), findsOneWidget);
    expect(find.textContaining('153 ميجا'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsNothing);

    await tester.tap(find.text('تنزيل وتفعيل'));
    expect(tapped, isTrue);
  });

  test('recitation screen has no cloud-key banner or dialog', () {
    final source = File(
      'lib/features/quran_recitation/quran_recitation_screen.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('Gemini')));
    expect(source, isNot(contains('غير مهيأ')));
    // المسار الافتراضي: حوار تنزيل النموذج ثم بدء محلي مباشرة.
    expect(source, contains('_showModelDownloadDialog'));
    expect(source, contains('RecitationActivationBanner'));
  });
}
