import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ibrahim/generated/app_localizations.dart';
import 'package:ibrahim/core/services/locale_provider.dart';

void main() {
  test('locale switch persists and reloads', () async {
    SharedPreferences.setMockInitialValues({});
    final notifier = LocaleNotifier();
    await notifier.setLocale(const Locale('en'));
    expect(notifier.state.languageCode, 'en');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'en');
    final reloaded = LocaleNotifier();
    await reloaded.load();
    expect(reloaded.state.languageCode, 'en');
  });

  test('RTL only for Arabic among offered languages', () {
    expect(isRTL(const Locale('ar')), isTrue);
    for (final c in ['en', 'es', 'fr', 'ru', 'tr', 'de']) {
      expect(isRTL(Locale(c)), isFalse, reason: c);
    }
  });

  testWidgets('nav labels follow selected language immediately',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(localeProvider.notifier)
        .setLocale(const Locale('en'));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: Consumer(builder: (context, ref, _) {
        final locale = ref.watch(localeProvider);
        return MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(builder: (context) {
            final l = AppLocalizations.of(context)!;
            return Scaffold(
                body: Text('${l.navHome}|${l.navListen}|${l.languageTitle}'));
          }),
        );
      }),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Home|Listen|Language'), findsOneWidget);
    await container
        .read(localeProvider.notifier)
        .setLocale(const Locale('es'));
    await tester.pumpAndSettle();
    expect(find.text('Inicio|Escuchar|Idioma'), findsOneWidget);
    await container
        .read(localeProvider.notifier)
        .setLocale(const Locale('de'));
    await tester.pumpAndSettle();
    expect(find.text('Startseite|Anhören|Sprache'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_locale'), 'de');
    expect(AppLocalizations.supportedLocales, contains(const Locale('de')));
  });
}
