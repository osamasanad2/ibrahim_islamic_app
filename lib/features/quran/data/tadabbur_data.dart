import 'dart:convert';

import 'package:flutter/services.dart';

/// «القرآن تدبر وعمل» — مركز المنهاج للإشراف والتدريب التربوي (الرياض).
///
/// حقوق الكتاب محفوظة لأصحابه، ولم نجد ترخيصًا مفتوحًا أو إذنًا منشورًا
/// بإعادة نشر نصه داخل التطبيقات، لذلك لا نضمّن نص الوقفات التدبرية ولا
/// الأعمال من الكتاب، ولا ننسخه من نسخ مقرصنة، ولا نولّد نصًا وننسبه إليه.
/// البنية جاهزة: متى حصلنا على إذن مكتوب من المركز تُملأ [entries]
/// في `assets/tafsir/tadabbur.json` بمفتاح رقم صفحة المصحف (وحدة الكتاب
/// الدراسية = وجه مصحف المدينة)، فيظهر النص فورًا دون تغيير في الكود.
class TadabburEntry {
  /// وقفات تدبرية من الكتاب (بإذن فقط).
  final List<String> reflections;

  /// أعمال تطبيقية من الكتاب (بإذن فقط).
  final List<String> actions;

  const TadabburEntry({this.reflections = const [], this.actions = const []});

  bool get isEmpty => reflections.isEmpty && actions.isEmpty;
}

class TadabburData {
  static const String assetPath = 'assets/tafsir/tadabbur.json';

  static const String bookTitle = 'القرآن تدبر وعمل';
  static const String publisher =
      'مركز المنهاج للإشراف والتدريب التربوي — الرياض';

  final Map<int, TadabburEntry> entriesByPage;

  const TadabburData(this.entriesByPage);

  static TadabburData parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return const TadabburData({});
    final rawEntries = decoded['entries'];
    if (rawEntries is! Map) return const TadabburData({});
    final entries = <int, TadabburEntry>{};
    rawEntries.forEach((key, value) {
      final page = int.tryParse(key.toString());
      if (page == null || page < 1 || page > 604 || value is! Map) return;
      List<String> strings(Object? v) => v is List
          ? v.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
          : const [];
      final entry = TadabburEntry(
        reflections: strings(value['reflections']),
        actions: strings(value['actions']),
      );
      if (!entry.isEmpty) entries[page] = entry;
    });
    return TadabburData(entries);
  }

  static Future<TadabburData> load() async {
    try {
      return parse(await rootBundle.loadString(assetPath));
    } catch (_) {
      return const TadabburData({});
    }
  }

  /// نص القسم لصفحة المصحف [page]، أو ملاحظة صادقة عند غياب الإذن/النص.
  String textForPage(int page) {
    final entry = entriesByPage[page];
    if (entry == null || entry.isEmpty) {
      return 'التدبر والعمل بالآيات\n\n'
          'هذا القسم مهيأ لعرض وقفات كتاب «$bookTitle» '
          '($publisher) وأعماله التطبيقية لوحدة هذه الصفحة '
          '(الوحدة الدراسية $page من 604)، بجانب التفسير عند الضغط على الآية.\n\n'
          'حقوق الكتاب محفوظة لأصحابه، ولم يصلنا إذن مكتوب بإعادة نشر نصه '
          'داخل التطبيق، فلا نعرض نصه ولا ننسخه من مصدر غير مأذون، '
          'ولا نولّد تدبرًا وننسبه إلى الكتاب.\n\n'
          'متى حصلنا على إذن المركز ظهرت الوقفات والأعمال هنا مباشرة. '
          'وإلى ذلك الحين راجع التفسير الميسّر في هذا الشريط، '
          'ويمكنك اقتناء الكتاب أو تطبيقه الرسمي من مصدره.';
    }
    final buffer = StringBuffer()
      ..writeln('التدبر والعمل بالآيات — الوحدة الدراسية $page')
      ..writeln('من كتاب «$bookTitle» ($publisher)، بإذن أصحابه.');
    if (entry.reflections.isNotEmpty) {
      buffer.writeln('\nوقفات تدبرية:');
      for (final r in entry.reflections) {
        buffer.writeln('• $r');
      }
    }
    if (entry.actions.isNotEmpty) {
      buffer.writeln('\nالعمل بالآيات:');
      for (final a in entry.actions) {
        buffer.writeln('• $a');
      }
    }
    return buffer.toString().trim();
  }
}
