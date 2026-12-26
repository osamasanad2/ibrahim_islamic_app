import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_storage.dart';

enum MushafScriptEdition {
  madani1405,
  madani1441,
  warshMadinah,
  amiriClassic,
}

extension MushafScriptEditionX on MushafScriptEdition {
  String get id => name;

  String get title {
    switch (this) {
      case MushafScriptEdition.madani1405:
        return 'المصحف المدني (1405 هـ)';
      case MushafScriptEdition.madani1441:
        return 'المصحف المدني المحدث (1441 هـ)';
      case MushafScriptEdition.warshMadinah:
        return 'مصحف المدينة (خط ورش)';
      case MushafScriptEdition.amiriClassic:
        return 'المصحف الكلاسيكي (أميري)';
    }
  }

  String get subtitle {
    switch (this) {
      case MushafScriptEdition.madani1405:
        return 'الرسم العثماني الأصلي لمجمع الملك فهد • 15 سطراً / 604 صفحة';
      case MushafScriptEdition.madani1441:
        return 'طبعة المدينة المحدثة بتباعد أوسع لراحة القراءة • 604 صفحة';
      case MushafScriptEdition.warshMadinah:
        return 'خط مجمع الملك فهد لرواية ورش بالرسم المغربي الجميل';
      case MushafScriptEdition.amiriClassic:
        return 'خط النسخ الأميري القرآني الكلاسيكي الواضح';
    }
  }

  String get fontFamily {
    switch (this) {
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
      orElse: () => MushafScriptEdition.madani1405,
    );
  }
}

class MushafStyleNotifier extends StateNotifier<MushafScriptEdition> {
  static const String _storageKey = 'mushaf_script_edition';

  MushafStyleNotifier() : super(_loadInitial());

  static MushafScriptEdition _loadInitial() {
    final saved = LocalStorage().getString(_storageKey, defaultValue: '');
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
