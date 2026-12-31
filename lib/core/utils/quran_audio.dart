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

class ReciterGroup {
  final String name;
  final String? imageUrl;
  final List<ReciterInfo> riwayat;

  const ReciterGroup({
    required this.name,
    this.imageUrl,
    required this.riwayat,
  });

  String get primaryCode => riwayat.first.code;
  bool get hasMultipleRiwayat => riwayat.length > 1;
}

class QuranAudio {
  static const String _imgHusr =
      'https://static.qurancdn.com/images/reciters/5/mahmoud-khalil-al-hussary-profile.png';
  static const String _imgMinsh =
      'https://static.qurancdn.com/images/reciters/7/mohamed-siddiq-el-minshawi-profile.jpeg';
  static const String _imgShatri =
      'https://static.qurancdn.com/images/reciters/3/abu-bakr-al-shatri-pofile.jpeg';
  static const String _imgAfs =
      'https://static.qurancdn.com/images/reciters/6/mishary-rashid-alafasy-profile.jpeg';
  static const String _imgBasit =
      'https://static.qurancdn.com/images/reciters/1/abdelbasset-profile.jpeg';
  static const String _imgSds =
      'https://static.qurancdn.com/images/reciters/2/abdul-rahman-al-sudais-profile.jpeg';
  static const String _imgShur =
      'https://static.qurancdn.com/images/reciters/8/saoud-shuraim-profile.jpeg';
  static const String _imgHani =
      'https://static.qurancdn.com/images/reciters/4/hani-ar-rifai-profile.jpeg';

  /// إسناد صور القرّاء الموثقة من Wikimedia Commons (مصوّر وترخيص ورابط).
  static const List<({String name, String photographerLicense, String url})>
      reciterPhotoCredits = [
    (name: 'ماهر المعيقلي', photographerLicense: 'وليد أيوب، CC BY-SA 3.0، 290×354', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/90/Maher_Al_Mueaqly.png/120px-Maher_Al_Mueaqly.png'),
    (name: 'ياسر الدوسري', photographerLicense: 'MAL MALDIVE، CC BY-SA 4.0، 1080×1621', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8b/Yasser_Al-Dosari_%28cropped%29.jpg/500px-Yasser_Al-Dosari_%28cropped%29.jpg'),
    (name: 'إسلام صبحي', photographerLicense: 'Moaz600، CC BY-SA 4.0، 900×900', url: 'https://upload.wikimedia.org/wikipedia/commons/e/e8/Islam_Sobhi.jpg'),
    (name: 'سعد الغامدي', photographerLicense: 'الشيخ هيثم الدخين، CC BY-SA 4.0، 1440×1440', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/43/Saad_al_Ghamdi.jpg/500px-Saad_al_Ghamdi.jpg'),
    (name: 'علي جابر', photographerLicense: 'Engalali9، CC0، 1026×1524', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7c/%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%B9%D9%84%D9%8A_%D8%AC%D8%A7%D8%A8%D8%B1.png/500px-%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%B9%D9%84%D9%8A_%D8%AC%D8%A7%D8%A8%D8%B1.png'),
    (name: 'ناصر القطامي', photographerLicense: 'أيمن ذو الغنى، CC BY-SA 4.0، 2664×2482', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/ca/%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg/500px-%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg'),
    (name: 'أحمد العجمي', photographerLicense: 'أحمد زين، CC BY-SA 3.0، 280×322', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Ahmad_bin_Ali_Al-Ajmi.png/120px-Ahmad_bin_Ali_Al-Ajmi.png'),
    (name: 'هزاع البلوشي', photographerLicense: 'فريق هزاع الرسمي، CC BY-SA 4.0، 1600×1600', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/61/Hazza_Al_Balushi_portrait.jpg/500px-Hazza_Al_Balushi_portrait.jpg'),
    (name: 'بندر بليلة', photographerLicense: 'محبين يحيى الزعبي، CC BY-SA 3.0، 4000×2752 (أفقية، تُقص مركزًا)', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/87/Bandar_Baleela.jpg/500px-Bandar_Baleela.jpg'),
    (name: 'علي الحذيفي', photographerLicense: 'Km.jahiruddin md. Babur، CC BY-SA 4.0، 191×144 (صغيرة/أفقية، جودة محدودة للهيدر)', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d7/Huthaify.jpg/120px-Huthaify.jpg'),
    (name: 'محمد جبريل', photographerLicense: 'Alhidaya Croydon (يوتيوب CC)، CC BY 3.0، 301×333', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Qari_Muhammad_Jebril%2C_Ramadan_2019.png/120px-Qari_Muhammad_Jebril%2C_Ramadan_2019.png'),
    (name: 'رعد محمد الكردي', photographerLicense: 'David Crétois، CC BY-SA 4.0، 824×1074', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3a/Raad_al_Kourdi.png/500px-Raad_al_Kourdi.png'),
    (name: 'مصطفى إسماعيل', photographerLicense: 'رياض شحاتة/مكتبة الإسكندرية، ملكية عامة (مصر)، 474×690', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/55/Mostafa_Ismaeel.jpg/120px-Mostafa_Ismaeel.jpg'),
    (name: 'محمود علي البنا', photographerLicense: 'مصور مجهول 1979، ملكية عامة (مصر)، 291×409', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0c/President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_%28cropped%29.jpg/120px-President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_%28cropped%29.jpg'),
    (name: 'عبد الله عواد الجهني', photographerLicense: 'الشيخ هيثم الدخين، CC BY-SA 4.0، 1024×1228', url: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/25/Abdullah_Al_Juhany_%28Cropped%29.png/500px-Abdullah_Al_Juhany_%28Cropped%29.png'),
    (name: 'أحمد نعينع', photographerLicense: 'NeinaaQari، CC BY-SA 4.0، 680×680', url: 'https://upload.wikimedia.org/wikipedia/commons/a/a9/DrAhmedNeinaa.jpg'),
  ];

  static const Map<String, ReciterInfo> reciters = {
    'محمود الحصري': ReciterInfo(code: 'husr', baseUrl: 'https://server13.mp3quran.net/husr', imageUrl: _imgHusr),
    'المنشاوي': ReciterInfo(code: 'minsh', baseUrl: 'https://server10.mp3quran.net/minsh', imageUrl: _imgMinsh),
    'ماهر المعيقلي': ReciterInfo(code: 'maher', baseUrl: 'https://server12.mp3quran.net/maher', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/90/Maher_Al_Mueaqly.png/120px-Maher_Al_Mueaqly.png'),
    'أبو بكر الشاطري': ReciterInfo(code: 'shatri', baseUrl: 'https://server11.mp3quran.net/shatri', imageUrl: _imgShatri),
    'ياسر الدوسري': ReciterInfo(code: 'yasser', baseUrl: 'https://server11.mp3quran.net/yasser', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8b/Yasser_Al-Dosari_%28cropped%29.jpg/500px-Yasser_Al-Dosari_%28cropped%29.jpg'),
    'بدر التركي': ReciterInfo(code: 'bader', baseUrl: 'https://server10.mp3quran.net/bader/Rewayat-Hafs-A-n-Assem'),
    'العفاسي': ReciterInfo(code: 'afs', baseUrl: 'https://server8.mp3quran.net/afs', imageUrl: _imgAfs),
    'عبد الباسط': ReciterInfo(code: 'basit', baseUrl: 'https://server7.mp3quran.net/basit', imageUrl: _imgBasit),
    'محمد اللحيدان': ReciterInfo(code: 'lhdan', baseUrl: 'https://server8.mp3quran.net/lhdan'),
    'إسلام صبحي': ReciterInfo(code: 'islam', baseUrl: 'https://server14.mp3quran.net/islam/Rewayat-Hafs-A-n-Assem', imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/e8/Islam_Sobhi.jpg'),
    'محمد أيوب': ReciterInfo(code: 'ayyub', baseUrl: 'https://server8.mp3quran.net/ayyub'),
    'سعد الغامدي': ReciterInfo(code: 's_gmd', baseUrl: 'https://server7.mp3quran.net/s_gmd', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/43/Saad_al_Ghamdi.jpg/500px-Saad_al_Ghamdi.jpg'),
    'علي جابر': ReciterInfo(code: 'a_jbr', baseUrl: 'https://server11.mp3quran.net/a_jbr', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7c/%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%B9%D9%84%D9%8A_%D8%AC%D8%A7%D8%A8%D8%B1.png/500px-%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D8%B9%D9%84%D9%8A_%D8%AC%D8%A7%D8%A8%D8%B1.png'),
    'فارس عباد': ReciterInfo(code: 'frs_a', baseUrl: 'https://server8.mp3quran.net/frs_a'),
    'عبد الرحمن السديس': ReciterInfo(code: 'sds', baseUrl: 'https://server11.mp3quran.net/sds', imageUrl: _imgSds),
    'سعود الشريم': ReciterInfo(code: 'shur', baseUrl: 'https://server7.mp3quran.net/shur', imageUrl: _imgShur),
    'ناصر القطامي': ReciterInfo(code: 'qtm', baseUrl: 'https://server6.mp3quran.net/qtm', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/ca/%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg/500px-%D8%B5%D9%88%D8%B1%D8%A9_%D8%B4%D8%AE%D8%B5%D9%8A%D8%A9_%D8%A7%D9%84%D8%B4%D9%8A%D8%AE_%D9%86%D8%A7%D8%B5%D8%B1_%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.jpg'),
    'أحمد العجمي': ReciterInfo(code: 'ajm', baseUrl: 'https://server10.mp3quran.net/ajm', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Ahmad_bin_Ali_Al-Ajmi.png/120px-Ahmad_bin_Ali_Al-Ajmi.png'),
    'خالد الجليل': ReciterInfo(code: 'jleel', baseUrl: 'https://server10.mp3quran.net/jleel'),
    'إدريس أبكر': ReciterInfo(code: 'abkr', baseUrl: 'https://server6.mp3quran.net/abkr'),
    'هزاع البلوشي': ReciterInfo(code: 'hazza', baseUrl: 'https://server11.mp3quran.net/hazza', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/6/61/Hazza_Al_Balushi_portrait.jpg/500px-Hazza_Al_Balushi_portrait.jpg'),
    'بندر بليلة': ReciterInfo(code: 'balilah', baseUrl: 'https://server6.mp3quran.net/balilah', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/87/Bandar_Baleela.jpg/500px-Bandar_Baleela.jpg'),
    'علي الحذيفي': ReciterInfo(code: 'hthfi', baseUrl: 'https://server9.mp3quran.net/hthfi', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d7/Huthaify.jpg/120px-Huthaify.jpg'),
    'محمد جبريل': ReciterInfo(code: 'jbrl', baseUrl: 'https://server8.mp3quran.net/jbrl', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Qari_Muhammad_Jebril%2C_Ramadan_2019.png/120px-Qari_Muhammad_Jebril%2C_Ramadan_2019.png'),
    'عبد الله بصفر': ReciterInfo(code: 'bsfr', baseUrl: 'https://server6.mp3quran.net/bsfr'),
    'رعد محمد الكردي': ReciterInfo(code: 'kurdi', baseUrl: 'https://server6.mp3quran.net/kurdi', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3a/Raad_al_Kourdi.png/500px-Raad_al_Kourdi.png'),
    'وديع اليمني': ReciterInfo(code: 'wdee3', baseUrl: 'https://server6.mp3quran.net/wdee3'),
    'مصطفى إسماعيل': ReciterInfo(code: 'mustafa', baseUrl: 'https://server8.mp3quran.net/mustafa', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/55/Mostafa_Ismaeel.jpg/120px-Mostafa_Ismaeel.jpg'),
    'محمود علي البنا': ReciterInfo(code: 'bna', baseUrl: 'https://server8.mp3quran.net/bna', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0c/President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_%28cropped%29.jpg/120px-President_Sadat_welcomes_Sheikh_Mahmoud_Ali_al-Banna_at_a_religious_celebration_%28cropped%29.jpg'),
    'هاني الرفاعي': ReciterInfo(code: 'hani', baseUrl: 'https://server8.mp3quran.net/hani', imageUrl: _imgHani),
    'خالد القحطاني': ReciterInfo(code: 'qht', baseUrl: 'https://server10.mp3quran.net/qht'),
    'عبد الله عواد الجهني': ReciterInfo(code: 'jhn', baseUrl: 'https://server13.mp3quran.net/jhn', imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/2/25/Abdullah_Al_Juhany_%28Cropped%29.png/500px-Abdullah_Al_Juhany_%28Cropped%29.png'),
    'صلاح بو خاطر': ReciterInfo(code: 'bu_khtr', baseUrl: 'https://server8.mp3quran.net/bu_khtr'),
    'أحمد نعينع': ReciterInfo(code: 'ahmad_nu', baseUrl: 'https://server11.mp3quran.net/ahmad_nu', imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/a/a9/DrAhmedNeinaa.jpg'),
    'عبد الرشيد صوفي': ReciterInfo(code: 'soufi', baseUrl: 'https://server16.mp3quran.net/soufi/Rewayat-Hafs-A-n-Assem'),
    'محمود الحصري (مجود)': ReciterInfo(code: 'husr_mjwd', baseUrl: 'https://server13.mp3quran.net/husr/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - المجود', imageUrl: _imgHusr),
    'محمود الحصري (ورش عن نافع)': ReciterInfo(code: 'husr_warsh', baseUrl: 'https://server13.mp3quran.net/husr/Rewayat-Warsh-A-n-Nafi', riwayah: 'ورش عن نافع - مرتل', imageUrl: _imgHusr),
    'المنشاوي (مجود)': ReciterInfo(code: 'minsh_mjwd', baseUrl: 'https://server10.mp3quran.net/minsh/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - المجود', imageUrl: _imgMinsh),
    'المنشاوي (المصحف المعلم)': ReciterInfo(code: 'minsh_molim', baseUrl: 'https://server10.mp3quran.net/minsh/Almusshaf-Al-Mo-lim', riwayah: 'المصحف المعلم', imageUrl: _imgMinsh),
    'عبد الباسط (مجود)': ReciterInfo(code: 'basit_mjwd', baseUrl: 'https://server7.mp3quran.net/basit/Almusshaf-Al-Mojawwad', riwayah: 'حفص عن عاصم - المجود', imageUrl: _imgBasit),
    'عبد الباسط (ورش عن نافع)': ReciterInfo(code: 'basit_warsh', baseUrl: 'https://server7.mp3quran.net/basit/Rewayat-Warsh-A-n-Nafi', riwayah: 'ورش عن نافع - مرتل', imageUrl: _imgBasit),
  };

  /// Grouped reciters directory where multi-riwayah reciters appear once
  /// with all their recitations nested inside their dedicated tab view.
  static List<ReciterGroup> get reciterGroups => [
        ReciterGroup(
          name: 'محمود خليل الحصري',
          imageUrl: _imgHusr,
          riwayat: [
            reciters['محمود الحصري']!,
            reciters['محمود الحصري (مجود)']!,
            reciters['محمود الحصري (ورش عن نافع)']!,
          ],
        ),
        ReciterGroup(
          name: 'محمد صديق المنشاوي',
          imageUrl: _imgMinsh,
          riwayat: [
            reciters['المنشاوي']!,
            reciters['المنشاوي (مجود)']!,
            reciters['المنشاوي (المصحف المعلم)']!,
          ],
        ),
        ReciterGroup(name: 'ماهر المعيقلي', riwayat: [reciters['ماهر المعيقلي']!]),
        ReciterGroup(name: 'أبو بكر الشاطري', imageUrl: _imgShatri, riwayat: [reciters['أبو بكر الشاطري']!]),
        ReciterGroup(name: 'ياسر الدوسري', riwayat: [reciters['ياسر الدوسري']!]),
        ReciterGroup(name: 'بدر التركي', riwayat: [reciters['بدر التركي']!]),
        ReciterGroup(name: 'مشاري راشد العفاسي', imageUrl: _imgAfs, riwayat: [reciters['العفاسي']!]),
        ReciterGroup(
          name: 'عبد الباسط عبد الصمد',
          imageUrl: _imgBasit,
          riwayat: [
            reciters['عبد الباسط']!,
            reciters['عبد الباسط (مجود)']!,
            reciters['عبد الباسط (ورش عن نافع)']!,
          ],
        ),
        ReciterGroup(name: 'محمد اللحيدان', riwayat: [reciters['محمد اللحيدان']!]),
        ReciterGroup(name: 'إسلام صبحي', riwayat: [reciters['إسلام صبحي']!]),
        ReciterGroup(name: 'محمد أيوب', riwayat: [reciters['محمد أيوب']!]),
        ReciterGroup(name: 'سعد الغامدي', riwayat: [reciters['سعد الغامدي']!]),
        ReciterGroup(name: 'علي جابر', riwayat: [reciters['علي جابر']!]),
        ReciterGroup(name: 'فارس عباد', riwayat: [reciters['فارس عباد']!]),
        ReciterGroup(name: 'عبد الرحمن السديس', imageUrl: _imgSds, riwayat: [reciters['عبد الرحمن السديس']!]),
        ReciterGroup(name: 'سعود الشريم', imageUrl: _imgShur, riwayat: [reciters['سعود الشريم']!]),
        ReciterGroup(name: 'ناصر القطامي', riwayat: [reciters['ناصر القطامي']!]),
        ReciterGroup(name: 'أحمد العجمي', riwayat: [reciters['أحمد العجمي']!]),
        ReciterGroup(name: 'خالد الجليل', riwayat: [reciters['خالد الجليل']!]),
        ReciterGroup(name: 'إدريس أبكر', riwayat: [reciters['إدريس أبكر']!]),
        ReciterGroup(name: 'هزاع البلوشي', riwayat: [reciters['هزاع البلوشي']!]),
        ReciterGroup(name: 'بندر بليلة', riwayat: [reciters['بندر بليلة']!]),
        ReciterGroup(name: 'علي الحذيفي', riwayat: [reciters['علي الحذيفي']!]),
        ReciterGroup(name: 'محمد جبريل', riwayat: [reciters['محمد جبريل']!]),
        ReciterGroup(name: 'عبد الله بصفر', riwayat: [reciters['عبد الله بصفر']!]),
        ReciterGroup(name: 'رعد محمد الكردي', riwayat: [reciters['رعد محمد الكردي']!]),
        ReciterGroup(name: 'وديع اليمني', riwayat: [reciters['وديع اليمني']!]),
        ReciterGroup(name: 'مصطفى إسماعيل', riwayat: [reciters['مصطفى إسماعيل']!]),
        ReciterGroup(name: 'محمود علي البنا', riwayat: [reciters['محمود علي البنا']!]),
        ReciterGroup(name: 'هاني الرفاعي', imageUrl: _imgHani, riwayat: [reciters['هاني الرفاعي']!]),
        ReciterGroup(name: 'خالد القحطاني', riwayat: [reciters['خالد القحطاني']!]),
        ReciterGroup(name: 'عبد الله عواد الجهني', riwayat: [reciters['عبد الله عواد الجهني']!]),
        ReciterGroup(name: 'صلاح بو خاطر', riwayat: [reciters['صلاح بو خاطر']!]),
        ReciterGroup(name: 'أحمد نعينع', riwayat: [reciters['أحمد نعينع']!]),
        ReciterGroup(name: 'عبد الرشيد صوفي', riwayat: [reciters['عبد الرشيد صوفي']!]),
      ];

  static ReciterGroup groupForCode(String code) {
    return reciterGroups.firstWhere(
      (g) => g.riwayat.any((r) => r.code == code),
      orElse: () => reciterGroups.first,
    );
  }

  /// صورة القارئ لعرضها في إشعار الوسائط/شاشة القفل، أو null
  /// إن لم تتوفر صورة موثقة لهذا الكود.
  static String? reciterImageUrl(String reciterCode) {
    for (final info in reciters.values) {
      if (info.code == reciterCode) return info.imageUrl;
    }
    return null;
  }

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
