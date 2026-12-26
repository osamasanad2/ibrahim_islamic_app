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
    'محمود الحصري': ReciterInfo(code: 'husr', baseUrl: 'https://server13.mp3quran.net/husr'),
    'المنشاوي': ReciterInfo(code: 'minsh', baseUrl: 'https://server10.mp3quran.net/minsh'),
    'ماهر المعيقلي': ReciterInfo(code: 'maher', baseUrl: 'https://server12.mp3quran.net/maher'),
    'أبو بكر الشاطري': ReciterInfo(code: 'shatri', baseUrl: 'https://server11.mp3quran.net/shatri'),
    'ياسر الدوسري': ReciterInfo(code: 'yasser', baseUrl: 'https://server11.mp3quran.net/yasser'),
    'بدر التركي': ReciterInfo(code: 'bader', baseUrl: 'https://server10.mp3quran.net/bader/Rewayat-Hafs-A-n-Assem'),
    'العفاسي': ReciterInfo(code: 'afs', baseUrl: 'https://server8.mp3quran.net/afs'),
    'عبد الباسط': ReciterInfo(code: 'basit', baseUrl: 'https://server7.mp3quran.net/basit'),
    'محمد اللحيدان': ReciterInfo(code: 'lhdan', baseUrl: 'https://server8.mp3quran.net/lhdan'),
    'إسلام صبحي': ReciterInfo(code: 'islam', baseUrl: 'https://server14.mp3quran.net/islam/Rewayat-Hafs-A-n-Assem'),
    'محمد أيوب': ReciterInfo(code: 'ayyub', baseUrl: 'https://server8.mp3quran.net/ayyub'),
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
    'وديع اليمني': ReciterInfo(code: 'wdee3', baseUrl: 'https://server6.mp3quran.net/wdee3'),
    'مصطفى إسماعيل': ReciterInfo(code: 'mustafa', baseUrl: 'https://server8.mp3quran.net/mustafa'),
    'محمود علي البنا': ReciterInfo(code: 'bna', baseUrl: 'https://server8.mp3quran.net/bna'),
    'هاني الرفاعي': ReciterInfo(code: 'hani', baseUrl: 'https://server8.mp3quran.net/hani'),
    'خالد القحطاني': ReciterInfo(code: 'qht', baseUrl: 'https://server10.mp3quran.net/qht'),
    'عبد الله عواد الجهني': ReciterInfo(code: 'jhn', baseUrl: 'https://server13.mp3quran.net/jhn'),
    'صلاح بو خاطر': ReciterInfo(code: 'bu_khtr', baseUrl: 'https://server8.mp3quran.net/bu_khtr'),
    'أحمد نعينع': ReciterInfo(code: 'ahmad_nu', baseUrl: 'https://server11.mp3quran.net/ahmad_nu'),
    'عبد الرشيد صوفي': ReciterInfo(code: 'soufi', baseUrl: 'https://server16.mp3quran.net/soufi/Rewayat-Hafs-A-n-Assem'),
    'محمود الحصري (مجود)': ReciterInfo(code: 'husr_mjwd', baseUrl: 'https://server13.mp3quran.net/husr/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - مجود'),
    'المنشاوي (مجود)': ReciterInfo(code: 'minsh_mjwd', baseUrl: 'https://server10.mp3quran.net/minsh/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - مجود'),
    'عبد الباسط (مجود)': ReciterInfo(code: 'basit_mjwd', baseUrl: 'https://server7.mp3quran.net/basit/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - مجود'),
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
