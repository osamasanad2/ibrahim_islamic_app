import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/prayer_background_helper.dart';

void main() {
  test('app-wide Amiri alias removed, Uthmani ayah font kept', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, isNot(contains('- family: Amiri\n')));
    expect(pubspec, contains('- family: UthmanicHafs'));
    final home = File(
      'lib/features/home/presentation/home_screen.dart',
    ).readAsStringSync();
    expect(home, contains("fontFamily: 'UthmanicHafs'"));
    // طبقة تعتيم موحدة فوق صورتي آية اليوم وحديث اليوم
    expect('theme.imageOverlay.cardOverlay'.allMatches(home).length, 2);
  });

  testWidgets('prayer background has readability dim gradient', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => PrayerBackgroundHelper.buildDynamicBackground(
              context,
              'الشروق',
              accentColor: Colors.teal,
            ),
          ),
        ),
      ),
    );
    final boxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox));
    final gradients = boxes
        .map((b) => (b.decoration as BoxDecoration).gradient)
        .whereType<LinearGradient>();
    expect(gradients, isNotEmpty);
    expect(gradients.first.colors.first.a, greaterThan(0.9));
  });
}
