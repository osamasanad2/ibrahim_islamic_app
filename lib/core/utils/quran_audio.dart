class ReciterInfo {
  final String code;
  final String baseUrl;
  final String riwayah;
  final String? imageUrl;

  const ReciterInfo({
    required this.code,
    required this.baseUrl,
    this.riwayah = 'حفص عن عاصم - مرتل',
    this.imageUrl,
  });
}

class QuranAudio {
  static const Map<String, ReciterInfo> reciters = {
    'العفاسي': ReciterInfo(code: 'afs', baseUrl: 'https://server8.mp3quran.net/afs'),
    'المنشاوي': ReciterInfo(code: 'minsh', baseUrl: 'https://server10.mp3quran.net/minsh'),
    'عبد الباسط': ReciterInfo(code: 'basit', baseUrl: 'https://server7.mp3quran.net/basit'),
    'ماهر المعيقلي': ReciterInfo(code: 'maher', baseUrl: 'https://server12.mp3quran.net/maher'),
    'ياسر الدوسري': ReciterInfo(code: 'yasser', baseUrl: 'https://server11.mp3quran.net/yasser'),
    'محمد اللحيدان': ReciterInfo(code: 'lhdan', baseUrl: 'https://server8.mp3quran.net/lhdan'),
    'محمود الحصري': ReciterInfo(code: 'husr', baseUrl: 'https://server13.mp3quran.net/husr'),
    'إسلام صبحي': ReciterInfo(code: 'islam', baseUrl: 'https://server14.mp3quran.net/islam/Rewayat-Hafs-A-n-Assem'),
    'محمد أيوب': ReciterInfo(code: 'ayyub', baseUrl: 'https://server8.mp3quran.net/ayyub'),
    'أبو بكر الشاطري': ReciterInfo(code: 'shatri', baseUrl: 'https://server11.mp3quran.net/shatri'),
    'سعد الغامدي': ReciterInfo(code: 's_gmd', baseUrl: 'https://server7.mp3quran.net/s_gmd'),
    'علي جابر': ReciterInfo(code: 'a_jbr', baseUrl: 'https://server11.mp3quran.net/a_jbr'),
    'فارس عباد': ReciterInfo(code: 'frs_a', baseUrl: 'https://server8.mp3quran.net/frs_a'),
    'عبد الرحمن السديس': ReciterInfo(code: 'sds', baseUrl: 'https://server11.mp3quran.net/sds'),
    'سعود الشريم': ReciterInfo(code: 'shur', baseUrl: 'https://server7.mp3quran.net/shur'),
    'ناصر القطامي': ReciterInfo(code: 'qtm', baseUrl: 'https://server6.mp3quran.net/qtm'),
    'أحمد العجمي': ReciterInfo(code: 'ajm', baseUrl: 'https://server10.mp3quran.net/ajm'),
    'خالد الجليل': ReciterInfo(code: 'jleel', baseUrl: 'https://server10.mp3quran.net/jleel'),
    'إدريس أبكر': ReciterInfo(code: 'abkr', baseUrl: 'https://server6.mp3quran.net/abkr'),
    'هزاع البلوشي': ReciterInfo(code: 'hazza', baseUrl: 'https://server11.mp3quran.net/hazza'),
    'بندر بليلة': ReciterInfo(code: 'balilah', baseUrl: 'https://server6.mp3quran.net/balilah'),
    'علي الحذيفي': ReciterInfo(code: 'hthfi', baseUrl: 'https://server9.mp3quran.net/hthfi'),
    'محمد جبريل': ReciterInfo(code: 'jbrl', baseUrl: 'https://server8.mp3quran.net/jbrl'),
    'عبد الله بصفر': ReciterInfo(code: 'bsfr', baseUrl: 'https://server6.mp3quran.net/bsfr'),
    'رعد محمد الكردي': ReciterInfo(code: 'kurdi', baseUrl: 'https://server6.mp3quran.net/kurdi'),
  };

  static String getSurahUrl(int surahNumber, {String reciterCode = 'afs'}) {
    final num = surahNumber.toString().padLeft(3, '0');
    final entry = reciters.values.firstWhere(
      (r) => r.code == reciterCode,
      orElse: () => reciters.values.first,
    );
    return '${entry.baseUrl}/$num.mp3';
  }

  static String getAyahUrl(int surahNumber, int ayahNumber) {
    return 'https://quran.com/audio/ayah/${surahNumber}_$ayahNumber.mp3';
  }
}

class AdhanAudio {
  static const String adhanUrl = 'https://www.islamcan.com/audio/adhan/azan1.mp3';

  static const String adhanMakkahUrl = 'https://www.islamcan.com/audio/adhan/azan_makkah.mp3';
  static const String adhanMadinahUrl = 'https://www.islamcan.com/audio/adhan/azan_madinah.mp3';

  static String getAdhanUrl({bool makkah = true}) {
    return makkah ? adhanMakkahUrl : adhanMadinahUrl;
  }
}
