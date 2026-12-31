import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/prayer_calculator.dart';

void main() {
  group('الثلث الأخير من الليل', () {
    test('المغرب 18:00 والفجر 06:00 يبدأ 02:00', () {
      final start = PrayerScheduleModel.lastThirdStart(
        maghrib: DateTime(2026, 12, 31, 18),
        fajr: DateTime(2027, 1, 1, 6),
      );
      expect(start, DateTime(2027, 1, 1, 2));
    });

    test('ليل قصير: المغرب 19:30 والفجر 04:30 يبدأ 01:30', () {
      final start = PrayerScheduleModel.lastThirdStart(
        maghrib: DateTime(2026, 6, 1, 19, 30),
        fajr: DateTime(2026, 6, 2, 4, 30),
      );
      expect(start, DateTime(2026, 6, 2, 1, 30));
    });

    test('البداية بين العشاء والفجر دائمًا وقبل الفجر بثلث الليل', () {
      final maghrib = DateTime(2026, 12, 31, 17, 5);
      final fajr = DateTime(2027, 1, 1, 5, 18);
      final start =
          PrayerScheduleModel.lastThirdStart(maghrib: maghrib, fajr: fajr);
      expect(start.isAfter(maghrib), isTrue);
      expect(start.isBefore(fajr), isTrue);
      expect(fajr.difference(start).inMinutes,
          closeTo(fajr.difference(maghrib).inMinutes ~/ 3, 1));
    });
  });
}
