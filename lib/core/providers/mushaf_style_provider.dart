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
  madani1405,
  madani1441,
  warshMadinah,
  amiriClassic,
}

extension MushafScriptEditionX on MushafScriptEdition {
  String get id => name;

  /// هل تُرسم هذه الطبعة كصفحة مطبوعة حقيقية (15 سطرًا/604 صفحات)؟
  bool get isPrinted => this == MushafScriptEdition.madaniPrinted1421;

  /// محرك الرسم المطبوع المقابل، أو null للطبعات النصية.
  MushafScript? get printedScript => isPrinted
      ? MushafScript.modern1421h
      : null;

  String get title {
    switch (this) {
      case MushafScriptEdition.madaniPrinted1421:
        return 'مصحف المدينة المطبوع (1421 هـ)';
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
  static const String _migrationKey = 'mushaf_printed_default_migrated_v1';

  MushafStyleNotifier() : super(_loadInitial());

  static MushafScriptEdition _loadInitial() {
    final storage = LocalStorage();
    // ترحيل مرة واحدة: الطبعة المطبوعة الجديدة تصبح الافتراضية حتى
    // لمن اختار طبعة سابقة، ثم يتنقل المستخدم بحرية ويُحفظ اختياره.
    if (!storage.getBool(_migrationKey)) {
      storage.saveBool(_migrationKey, true);
      storage.saveString(
        _storageKey,
        MushafScriptEdition.madaniPrinted1421.id,
      );
      return MushafScriptEdition.madaniPrinted1421;
    }
    final saved = storage.getString(_storageKey, defaultValue: '');
    return MushafScriptEditionX.fromId(saved);
  }

  Future<void> setEdition(MushafScriptEdition edition) async {
    state = edition;
    await LocalStorage().saveString(_storageKey, edition.id);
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

/// مواضع بداية الأجزاء في مصحف المدينة (604 صفحات).
const List<int> _juzStartPages = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, //
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382, //
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
];

/// الجزء والحزب لصفحة من مصحف المدينة.
/// مثال: صفحة 312 ← الجزء 16، الحزب 31.
({int juz, int hizb}) juzHizbForPage(int page) {
  final p = page.clamp(1, 604);
  var juz = 1;
  for (var i = 0; i < _juzStartPages.length; i++) {
    if (_juzStartPages[i] <= p) juz = i + 1;
  }
  final offset = p - _juzStartPages[juz - 1];
  final hizb = (juz - 1) * 2 + (offset >= 10 ? 2 : 1);
  return (juz: juz, hizb: hizb.clamp(1, 60));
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
