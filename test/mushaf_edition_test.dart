import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/providers/mushaf_style_provider.dart';

void main() {
  group('MushafScriptEdition', () {
    test('printed edition exists beside the previous editions', () {
      expect(
        MushafScriptEdition.values,
        containsAll([
          MushafScriptEdition.madaniPrinted1421,
          MushafScriptEdition.madani1405,
          MushafScriptEdition.madani1441,
          MushafScriptEdition.warshMadinah,
          MushafScriptEdition.amiriClassic,
        ]),
      );
      expect(MushafScriptEdition.madaniPrinted1421.isPrinted, isTrue);
      expect(MushafScriptEdition.madani1405.isPrinted, isFalse);
    });

    test('unknown saved id falls back to the printed default', () {
      expect(
        MushafScriptEditionX.fromId('nope'),
        MushafScriptEdition.madaniPrinted1421,
      );
      expect(
        MushafScriptEditionX.fromId('warshMadinah'),
        MushafScriptEdition.warshMadinah,
      );
    });

    test('the widened-spacing edition is not labelled 1441', () {
      expect(MushafScriptEdition.madani1441.title, isNot(contains('1441')));
    });

    test('v2 migration forces printed default over any saved edition', () {
      // جهاز أبلغ أن القارئ يعرض نصًا مُعادًا تدفقه رغم ترحيل v1.
      for (final saved in ['madani1405', 'warshMadinah', 'amiriClassic', '']) {
        expect(
          MushafStyleNotifier.resolveInitialEdition(
            savedId: saved,
            migrated: false,
          ),
          MushafScriptEdition.madaniPrinted1421,
        );
      }
    });

    test('after migration the user choice beside printed is respected', () {
      expect(
        MushafStyleNotifier.resolveInitialEdition(
          savedId: 'warshMadinah',
          migrated: true,
        ),
        MushafScriptEdition.warshMadinah,
      );
      expect(
        MushafStyleNotifier.resolveInitialEdition(
          savedId: 'madaniPrinted1421',
          migrated: true,
        ),
        MushafScriptEdition.madaniPrinted1421,
      );
    });
  });

  group('juzHizbForPage', () {
    test('reference pages', () {
      expect(juzHizbForPage(1), (juz: 1, hizb: 1));
      expect(juzHizbForPage(2), (juz: 1, hizb: 1));
      // صفحة 305 بداية مريم و312 نهايتها وبداية طه في مصحف المدينة.
      expect(juzHizbForPage(305), (juz: 16, hizb: 31));
      expect(juzHizbForPage(312), (juz: 16, hizb: 31));
      expect(juzHizbForPage(604), (juz: 30, hizb: 60));
    });
  });

  group('globalAyahId', () {
    test('known anchors', () {
      expect(globalAyahId(1, 1), 1);
      expect(globalAyahId(2, 1), 8);
      expect(globalAyahId(114, 6), 6236);
    });
  });
}
