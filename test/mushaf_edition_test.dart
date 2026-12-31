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
      // حدود مصححة باصطلاح أول آية: الجزء لا يتقدم صفحة (62/121/201
      // تبدأ قبل بدايته) والحزب لا يتأخر (491/513/531 تبدأ به).
      expect(juzHizbForPage(62), (juz: 3, hizb: 6));
      expect(juzHizbForPage(63), (juz: 4, hizb: 7));
      expect(juzHizbForPage(121), (juz: 6, hizb: 12));
      expect(juzHizbForPage(122), (juz: 7, hizb: 13));
      expect(juzHizbForPage(201), (juz: 10, hizb: 20));
      expect(juzHizbForPage(202), (juz: 11, hizb: 21));
      expect(juzHizbForPage(490).hizb, 49);
      expect(juzHizbForPage(491).hizb, 50);
      expect(juzHizbForPage(512).hizb, 51);
      expect(juzHizbForPage(513).hizb, 52);
      expect(juzHizbForPage(530).hizb, 53);
      expect(juzHizbForPage(531).hizb, 54);
    });
  });

  group('headerSurahForPage', () {
    test('first-ayah convention boundaries', () {
      expect(headerSurahForPage(1), 1);
      expect(headerSurahForPage(106), 4); // المائدة تبدأ وسطها
      expect(headerSurahForPage(107), 5);
      expect(headerSurahForPage(312), 19); // تبدأ بمريم 96
      expect(headerSurahForPage(313), 20);
      expect(headerSurahForPage(510), 47); // الفتح من 511
      expect(headerSurahForPage(511), 48);
      expect(headerSurahForPage(587), 82);
      expect(headerSurahForPage(603), 109);
      expect(headerSurahForPage(604), 112);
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
