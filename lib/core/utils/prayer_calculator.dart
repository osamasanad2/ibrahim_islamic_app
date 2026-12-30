import 'package:adhan/adhan.dart';

class PrayerScheduleModel {
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  const PrayerScheduleModel({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  String get nextPrayerName {
    final now = DateTime.now();
    if (now.isBefore(fajr)) return 'الفجر';
    if (now.isBefore(sunrise)) return 'الشروق';
    if (now.isBefore(dhuhr)) return 'الظهر';
    if (now.isBefore(asr)) return 'العصر';
    if (now.isBefore(maghrib)) return 'المغرب';
    if (now.isBefore(isha)) return 'العشاء';
    return 'الفجر';
  }

  Duration get timeUntilNextPrayer {
    final now = DateTime.now();
    final prayers = [fajr, sunrise, dhuhr, asr, maghrib, isha];
    for (final p in prayers) {
      if (now.isBefore(p)) return p.difference(now);
    }
    return fajr.add(const Duration(days: 1)).difference(now);
  }
}

/// طرق حساب المواقيت المتاحة في الإعدادات (معرّف، اسم عربي).
const List<({String id, String nameAr})> kPrayerCalcMethods = [
  (id: 'egyptian', nameAr: 'الهيئة المصرية العامة للمساحة'),
  (id: 'ummAlQura', nameAr: 'أم القرى (مكة المكرمة)'),
  (id: 'muslimWorldLeague', nameAr: 'رابطة العالم الإسلامي'),
  (id: 'karachi', nameAr: 'جامعة العلوم الإسلامية (كراتشي)'),
  (id: 'kuwait', nameAr: 'الكويت'),
  (id: 'qatar', nameAr: 'قطر'),
  (id: 'dubai', nameAr: 'دبي'),
  (id: 'turkey', nameAr: 'تركيا (ديانت)'),
  (id: 'northAmerica', nameAr: 'أمريكا الشمالية (ISNA)'),
  (id: 'singapore', nameAr: 'سنغافورة'),
  (id: 'moonSightingCommittee', nameAr: 'لجنة رؤية الهلال'),
  (id: 'custom', nameAr: 'زوايا المدينة المختارة'),
];

CalculationMethod prayerMethodById(String id) {
  switch (id) {
    case 'ummAlQura':
      return CalculationMethod.umm_al_qura;
    case 'muslimWorldLeague':
      return CalculationMethod.muslim_world_league;
    case 'karachi':
      return CalculationMethod.karachi;
    case 'kuwait':
      return CalculationMethod.kuwait;
    case 'qatar':
      return CalculationMethod.qatar;
    case 'dubai':
      return CalculationMethod.dubai;
    case 'turkey':
      return CalculationMethod.turkey;
    case 'northAmerica':
      return CalculationMethod.north_america;
    case 'singapore':
      return CalculationMethod.singapore;
    case 'moonSightingCommittee':
      return CalculationMethod.moon_sighting_committee;
    case 'egyptian':
    default:
      return CalculationMethod.egyptian;
  }
}

class PrayerCalculator {
  static PrayerScheduleModel calculate({
    required double latitude,
    required double longitude,
    DateTime? date,
    double fajrAngle = 18.0,
    double ishaAngle = 17.0,
    String methodId = 'egyptian',
    bool hanafiAsr = false,
  }) {
    final coords = Coordinates(latitude, longitude);
    final params = methodId == 'custom'
        ? CalculationParameters(fajrAngle: fajrAngle, ishaAngle: ishaAngle)
        : prayerMethodById(methodId).getParameters();
    params.madhab = hanafiAsr ? Madhab.hanafi : Madhab.shafi;
    final dateComponents = DateComponents.from(date ?? DateTime.now());
    final prayerTimes = PrayerTimes(coords, dateComponents, params);

    return PrayerScheduleModel(
      fajr: prayerTimes.fajr,
      sunrise: prayerTimes.sunrise,
      dhuhr: prayerTimes.dhuhr,
      asr: prayerTimes.asr,
      maghrib: prayerTimes.maghrib,
      isha: prayerTimes.isha,
    );
  }

  static String getPrayerName(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr: return 'الفجر';
      case Prayer.sunrise: return 'الشروق';
      case Prayer.dhuhr: return 'الظهر';
      case Prayer.asr: return 'العصر';
      case Prayer.maghrib: return 'المغرب';
      case Prayer.isha: return 'العشاء';
      case Prayer.none: return 'لا يوجد';
    }
  }
}
