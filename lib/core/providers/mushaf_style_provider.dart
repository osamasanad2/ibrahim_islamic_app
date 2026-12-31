import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_mushaf/quran_mushaf.dart' show MushafScript;
import '../storage/local_storage.dart';

/// طبعات رسم المصحف المتاحة للمستخدم.
///
/// [madaniPrinted1421] هي الطبعة المطبوعة الجديدة (رسم Digital Khatt
/// لطبعة المدينة 1421هـ، 15 سطرًا/604 صفحات بإطارات السور) وتُضاف بجانب
/// الطبعات السابقة دون حذف أيٍّ منها، وهي الافتراضية.
enum MushafScriptEdition {
  madaniPrinted1421,
  goldenAllah,
  madani1405,
  madani1441,
  warshMadinah,
  amiriClassic,
}

extension MushafScriptEditionX on MushafScriptEdition {
  String get id => name;

  /// هل تُرسم هذه الطبعة كصفحة مطبوعة حقيقية (15 سطرًا/604 صفحات)؟
  bool get isPrinted => this == MushafScriptEdition.madaniPrinted1421;

  /// هل هي طبعة المصحف الذهبي بتلوين لفظ الجلالة؟
  bool get isGoldenAllah => this == MushafScriptEdition.goldenAllah;

  /// محرك الرسم المطبوع المقابل، أو null للطبعات النصية.
  MushafScript? get printedScript => isPrinted
      ? MushafScript.modern1421h
      : null;

  String get title {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 'مصحف المدينة المطبوع (1421 هـ)';
      case MushafScriptEdition.goldenAllah:
        return 'المصحف الذهبي (لفظ الجلالة)';
      case MushafScriptEdition.madani1405:
        return 'المصحف المدني (1405 هـ)';
      case MushafScriptEdition.madani1441:
        // تسمية صادقة: ليست طبعة 1441، بل نفس الرسم العثماني بتباعد أوسع.
        return 'المصحف المدني بتباعد أوسع';
      case MushafScriptEdition.warshMadinah:
        return 'مصحف المدينة (خط ورش)';
      case MushafScriptEdition.amiriClassic:
        return 'المصحف الكلاسيكي (أميري)';
    }
  }

  String get subtitle {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 'رسم الصفحة المطبوعة كما في مصحف المسجد • 15 سطراً / 604 صفحة';
      case MushafScriptEdition.goldenAllah:
        return 'ورق كريمي وزخرفة ذهبية وتلوين لفظ الجلالة والأسماء الحسنى بالأحمر';
      case MushafScriptEdition.madani1405:
        return 'الرسم العثماني الأصلي لمجمع الملك فهد • 15 سطراً / 604 صفحة';
      case MushafScriptEdition.madani1441:
        return 'نفس الرسم العثماني بتباعد أسطر أوسع لراحة القراءة • 604 صفحة';
      case MushafScriptEdition.warshMadinah:
        return 'خط مجمع الملك فهد لرواية ورش بالرسم المغربي الجميل';
      case MushafScriptEdition.amiriClassic:
        return 'خط النسخ الأميري القرآني الكلاسيكي الواضح';
    }
  }

  String get fontFamily {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 'UthmanicHafs';
      case MushafScriptEdition.goldenAllah:
        return 'UthmanicHafs';
      case MushafScriptEdition.madani1405:
        return 'UthmanicHafs';
      case MushafScriptEdition.madani1441:
        return 'UthmanicHafs';
      case MushafScriptEdition.warshMadinah:
        return 'WarshMadinah';
      case MushafScriptEdition.amiriClassic:
        return 'AmiriQuran';
    }
  }

  double get lineHeight {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 1.95;
      case MushafScriptEdition.goldenAllah:
        return 2.0;
      case MushafScriptEdition.madani1405:
        return 1.95;
      case MushafScriptEdition.madani1441:
        return 2.20;
      case MushafScriptEdition.warshMadinah:
        return 2.05;
      case MushafScriptEdition.amiriClassic:
        return 2.15;
    }
  }

  double get fontSizeDelta {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 0.0;
      case MushafScriptEdition.goldenAllah:
        return 1.0;
      case MushafScriptEdition.madani1405:
        return 0.0;
      case MushafScriptEdition.madani1441:
        return 1.5;
      case MushafScriptEdition.warshMadinah:
        return 0.0;
      case MushafScriptEdition.amiriClassic:
        return -1.0;
    }
  }

  static MushafScriptEdition fromId(String? id) {
    return MushafScriptEdition.values.firstWhere(
      (e) => e.id == id,
      orElse: () => MushafScriptEdition.madaniPrinted1421,
    );
  }
}

class MushafStyleNotifier extends StateNotifier<MushafScriptEdition> {
  static const String _storageKey = 'mushaf_script_edition';

  /// v2: أبلغ مستخدم على جهازه أن القارئ ما زال يعرض نصًا مُعاد
  /// تدفقه لا الصفحة المطبوعة، رغم ترحيل v1 — فإما أن اختيارًا
  /// سابقًا بقي محفوظًا أو أن الترحيل لم يصل لجهازه. نعيد فرض
  /// الطبعة المطبوعة افتراضية مرة واحدة بهذا المفتاح الجديد، ثم
  /// يتنقل المستخدم بحرية ويُحفظ اختياره ولا يُفرض عليه مجددًا.
  static const String _migrationKey = 'mushaf_printed_default_migrated_v2';

  MushafStyleNotifier() : super(_loadInitial());

  /// قرار الطبعة الابتدائية، معزول للاختبار: قبل الترحيل تُفرض
  /// المطبوعة مهما كان المحفوظ، وبعده يُحترم اختيار المستخدم.
  static MushafScriptEdition resolveInitialEdition({
    required String? savedId,
    required bool migrated,
  }) {
    if (!migrated) return MushafScriptEdition.madaniPrinted1421;
    return MushafScriptEditionX.fromId(savedId);
  }

  static MushafScriptEdition _loadInitial() {
    final storage = LocalStorage();
    final migrated = storage.getBool(_migrationKey);
    final edition = resolveInitialEdition(
      savedId: storage.getString(_storageKey, defaultValue: ''),
      migrated: migrated,
    );
    if (!migrated) {
      storage.saveBool(_migrationKey, true);
      storage.saveString(_storageKey, edition.id);
    }
    return edition;
  }

  Future<void> setEdition(MushafScriptEdition edition) async {
    state = edition;
    final storage = LocalStorage();
    // اختيار صريح من المستخدم يُنهي أي ترحيل معلّق حتى لا يُفرض
    // الافتراضي فوق اختياره في التشغيل التالي.
    await storage.saveBool(_migrationKey, true);
    await storage.saveString(_storageKey, edition.id);
  }
}

final mushafStyleProvider =
    StateNotifierProvider<MushafStyleNotifier, MushafScriptEdition>((ref) {
  return MushafStyleNotifier();
});

/// مفتاح «إظهار ألوان التجويد» — يعمل فورًا على الطبعة المطبوعة
/// وعلى مصحف التجويد، ويُحفظ اختيار المستخدم.
class MushafTajweedColorsNotifier extends StateNotifier<bool> {
  static const String _storageKey = 'mushaf_tajweed_colors';

  MushafTajweedColorsNotifier()
      : super(LocalStorage().getBool(_storageKey));

  Future<void> setEnabled(bool enabled) async {
    state = enabled;
    await LocalStorage().saveBool(_storageKey, enabled);
  }
}

final mushafTajweedColorsProvider =
    StateNotifierProvider<MushafTajweedColorsNotifier, bool>((ref) {
  return MushafTajweedColorsNotifier();
});

/// أول صفحة تظهر ترويستها كل حزب في مصحف المدينة (604 صفحات).
///
/// الحزب الفردي يبدأ مع جزئه، والحزب الزوجي من أول صفحة تبدأ بآية منه:
/// فحزب يبدأ وسط صفحة تظل ترويسة تلك الصفحة على الحزب السابق، مثل صفحة
/// 312 التي تبدأ بمريم 96 (الحزب 31) وتبدأ طه وسطها (الحزب 32)، فتكون
/// أول صفحة بترويسة الحزب 32 هي 313. مشتقة من بيانات تنزيل الوصفية
/// (بدايات أرباع الأحزاب وبدايات الصفحات، CC BY).
const List<int> _hizbStartPages = [
  1, 12, 22, 32, 42, 52, 63, 73, 82, 93, //
  102, 113, 122, 132, 142, 151, 162, 173, 182, 193, //
  202, 212, 222, 232, 242, 252, 262, 273, 282, 293, //
  302, 313, 322, 332, 342, 352, 362, 372, 382, 392, //
  402, 414, 422, 432, 442, 452, 462, 472, 482, 491, //
  502, 513, 522, 531, 542, 553, 562, 572, 582, 592,
];

/// الجزء والحزب لصفحة من مصحف المدينة.
/// مثال: صفحة 312 ← الجزء 16، الحزب 31.
({int juz, int hizb}) juzHizbForPage(int page) {
  final p = page.clamp(1, 604);
  var hizb = 1;
  for (var i = 0; i < _hizbStartPages.length; i++) {
    if (_hizbStartPages[i] <= p) hizb = i + 1;
  }
  return (juz: (hizb + 1) ~/ 2, hizb: hizb);
}

/// أول صفحة تظهر في ترويستها كل سورة باصطلاح المصحف المطبوع:
/// الترويسة لسورة أول آية في الصفحة، فسورة تبدأ وسط صفحة تظل ترويسة
/// تلك الصفحة على السورة السابقة (312 تبدأ بمريم 96 فترويستها مريم،
/// وطه من 313)، وسور قصيرة تبدأ وتنتهي وسط صفحة لا تظهر في الترويسة
/// أصلًا (مثل الناس في 604 التي ترويستها الإخلاص). مشتقة من بيانات
/// صفحات طبعة المدينة في حزمة quran_mushaf (مواضع عناوين السور).
/// كل زوج: (أول صفحة بالترويسة، رقم السورة).
const List<(int, int)> _headerSurahStartPages = [
  (1, 1), (2, 2), (50, 3), (77, 4), (107, 5), (128, 6),
  (151, 7), (177, 8), (187, 9), (208, 10), (222, 11), (236, 12),
  (249, 13), (256, 14), (262, 15), (268, 16), (282, 17), (294, 18),
  (305, 19), (313, 20), (322, 21), (332, 22), (342, 23), (350, 24),
  (360, 25), (367, 26), (377, 27), (386, 28), (397, 29), (405, 30),
  (411, 31), (415, 32), (418, 33), (428, 34), (435, 35), (441, 36),
  (446, 37), (453, 38), (459, 39), (468, 40), (477, 41), (483, 42),
  (490, 43), (496, 44), (499, 45), (503, 46), (507, 47), (511, 48),
  (516, 49), (518, 50), (521, 51), (524, 52), (526, 53), (529, 54),
  (532, 55), (535, 56), (538, 57), (542, 58), (546, 59), (549, 60),
  (552, 61), (553, 62), (555, 63), (556, 64), (558, 65), (560, 66),
  (562, 67), (565, 68), (567, 69), (569, 70), (571, 71), (572, 72),
  (574, 73), (576, 74), (578, 75), (579, 76), (581, 77), (582, 78),
  (584, 79), (585, 80), (587, 82), (588, 83), (590, 84), (591, 86),
  (592, 87), (593, 88), (594, 89), (595, 90), (596, 92), (597, 94),
  (598, 96), (599, 98), (600, 100), (601, 103), (602, 106), (603, 109),
  (604, 112),
];

/// رقم سورة ترويسة الصفحة (سورة أول آية فيها) في مصحف المدينة.
/// مثال: 312 ← 19 (مريم)، 604 ← 112 (الإخلاص).
int headerSurahForPage(int page) {
  final p = page.clamp(1, 604);
  var surah = 1;
  for (final (startPage, surahNumber) in _headerSurahStartPages) {
    if (startPage <= p) surah = surahNumber;
  }
  return surah;
}

/// عدد آيات كل سورة، لتحويل (سورة، آية) إلى الرقم العام للآية.
const List<int> _ayahCounts = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, //
  123, 111, 43, 52, 99, 128, 111, 110, 98, 135, //
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60, //
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85, //
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45, //
  60, 49, 62, 55, 78, 96, 29, 22, 24, 13, //
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44, //
  28, 28, 20, 56, 40, 31, 50, 40, 46, 42, //
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20, //
  15, 21, 11, 8, 8, 19, 5, 8, 8, 11, //
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3, //
  5, 4, 5, 6,
];

int globalAyahId(int surah, int ayah) {
  var id = ayah;
  for (var s = 1; s < surah && s <= 114; s++) {
    id += _ayahCounts[s - 1];
  }
  return id;
}
