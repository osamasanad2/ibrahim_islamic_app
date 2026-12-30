import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:ibrahim/core/theme/portfolio_themes.dart';
import 'package:ibrahim/features/profile/presentation/profile_screen.dart';

void main() {
  setUpAll(() async {
    final tempDir =
        await Directory.systemTemp.createTemp('ibrahim_themes_test');
    Hive.init(tempDir.path);
    for (final box in ['prayer_tracker', 'settings', 'progress', 'bookmarks']) {
      await Hive.openBox(box);
    }
  });

  test('profile themes section is a compact icon row, not the grid', () {
    final source = File(
      'lib/features/profile/presentation/profile_screen.dart',
    ).readAsStringSync();
    expect(source, contains("ValueKey('themes_icon_button')"));
    expect(source, contains('Icons.palette_outlined'));
    expect(source, contains('_showThemesSheet'));
    // الشبكة داخل ورقة الاختيار فقط.
    final sheetStart = source.indexOf('class ThemesSheet');
    expect(source.indexOf('kPortfolioThemes.map'), greaterThan(sheetStart));
  });

  testWidgets('themes sheet lists 10 themes and selecting applies',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildPortfolioTheme(kPortfolioThemes.first, isDark: true),
          home: const Scaffold(body: ThemesSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('themes_sheet')), findsOneWidget);
    expect(find.text('ثيمات التطبيق (10 ثيمات)'), findsOneWidget);
    for (final palette in kPortfolioThemes) {
      expect(find.text(palette.nameAr), findsWidgets);
    }

    final before = container.read(portfolioPaletteProvider);
    final other = kPortfolioThemes.firstWhere((p) => p.id != before);
    await tester.tap(find.text(other.nameAr).last);
    await tester.pumpAndSettle();
    expect(container.read(portfolioPaletteProvider), other.id);
  });
}
