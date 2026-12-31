import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/constants/explore_services.dart';
import 'package:ibrahim/generated/app_localizations.dart';

void main() {
  test('every explore service title is localized in all 7 languages', () async {
    const locales = ['ar', 'en', 'es', 'fr', 'ru', 'tr', 'de'];
    final byLocale = <String, AppLocalizations>{};
    for (final code in locales) {
      byLocale[code] = await AppLocalizations.delegate.load(Locale(code));
    }
    for (final item in kAllExploreServices) {
      for (final code in locales) {
        final l10n = byLocale[code]!;
        expect(item.localizedName(l10n), isNotEmpty, reason: '${item.id} $code name');
        expect(item.localizedDetail(l10n), isNotEmpty, reason: '${item.id} $code detail');
        if (code != 'ar') {
          expect(item.localizedName(l10n), isNot(item.name),
              reason: '${item.id} $code title must differ from Arabic');
        }
      }
    }
    // Spot-check switching actually changes titles.
    final qibla = findExploreServiceById('qibla')!;
    expect(qibla.localizedName(byLocale['ar']!), 'اتجاه القبلة');
    expect(qibla.localizedName(byLocale['en']!), 'Qibla Direction');
    expect(qibla.localizedName(byLocale['de']!), 'Qibla-Richtung');
    expect(byLocale['de']!.adhkarTabComprehensiveDuas, 'Umfassende Duas');
    expect(byLocale['en']!.exploreTitle, 'Explore');
  });
}
