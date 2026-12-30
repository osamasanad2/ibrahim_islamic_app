import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Offline, free Ibrahim assistant.
///
/// This is deliberately NOT a generative model and never pretends to be one:
/// it retrieves verbatim texts from the verified corpus already bundled with
/// the app (Quran, Sahih al-Bukhari, Sahih Muslim, Tafsir al-Muyassar and the
/// local asbab al-nuzul data) and answers with those texts and their
/// references. When nothing trustworthy is found it says so instead of
/// fabricating a verse, hadith or fatwa. No network, no API key, no cost.
///
/// A small on-device LLM was evaluated and rejected as the default: hundreds
/// of MB to download, weak Arabic/fiqh quality on low-end phones, and a real
/// risk of fabricated citations. Retrieval over verified texts is the honest
/// offline architecture; an optional free-tier BYOK provider remains
/// available online only when the user explicitly chooses it.
class CorpusEntry {
  const CorpusEntry({
    required this.source,
    required this.reference,
    required this.text,
  });

  /// e.g. القرآن الكريم / صحيح البخاري / التفسير الميسّر / أسباب النزول
  final String source;

  /// e.g. البقرة 2:255 / حديث رقم 1
  final String reference;
  final String text;

  String get normalized => OfflineAssistant.normalize(text);
}

class OfflineAssistant {
  OfflineAssistant({
    required this.entries,
    this.surahNames = const {},
    this.asbab = const {},
  });

  final List<CorpusEntry> entries;

  /// normalized surah name -> surah number
  final Map<String, int> surahNames;

  /// "surah:ayah" -> asbab text (local verified data only)
  final Map<String, String> asbab;

  static const String disclaimer =
      'أنا مساعد آلي للمعلومات والتعلم يعمل دون إنترنت من مصادر موثقة على جهازك، '
      'لست مفتيًا، وإجاباتي قد تخطئ؛ تحقق من المصادر واسأل أهل العلم في أمور دينك.';

  static const String notFound =
      'لا أجد نصًا موثقًا في مصادري على الجهاز يجيب عن هذا السؤال، '
      'ولا أريد أن أختلق آية أو حديثًا أو حكمًا. جرّب صياغة أخرى، '
      'أو اذكر مرجعًا صريحًا مثل «البقرة 255»، أو اسأل أهل العلم.';

  static final RegExp _diacritics = RegExp(
      '[\u064B-\u065F\u0670\u0640\u06D6-\u06DC\u06DF-\u06E4\u06E7\u06E8\u06EA-\u06ED]');

  static String normalize(String input) {
    var s = input.replaceAll(_diacritics, '');
    s = s
        .replaceAll(RegExp('[إأآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[^\u0621-\u064Aa-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
    return s;
  }

  static const Set<String> _stop = {
    'ما', 'هي', 'هو', 'في', 'من', 'الي', 'على', 'عن', 'ان', 'أن', 'هل',
    'كيف', 'لماذا', 'متي', 'اين', 'مني', 'اشرح', 'لي', 'اذكر', 'حدثني',
    'اريد', 'عايز', 'عاوز', 'فضلا', 'لو', 'سمحت', 'التي', 'الذي', 'هذا',
    'هذه', 'ذلك', 'مع', 'عند', 'بعد', 'قبل', 'بين', 'غير', 'كل', 'اي',
    'قال', 'يقول', 'رسول', 'الله', 'النبي', 'صلي', 'عليه', 'وسلم', 'حديث',
    'ايه', 'آيه', 'قران', 'سورة', 'سوره',
  };

  List<String> _tokens(String query) => normalize(query)
      .split(' ')
      .where((t) => t.length >= 3 && !_stop.contains(t))
      .toSet()
      .toList();

  /// Explicit reference like 2:255 or البقرة 255 or آية الكرسي.
  (int, int)? parseReference(String query) {
    final q = normalize(query);
    if (q.contains('ايه الكرسي') || q.contains('آية الكرسي')) return (2, 255);
    final colon = RegExp(r'(\d{1,3})\s*[:：]\s*(\d{1,3})').firstMatch(query);
    if (colon != null) {
      return (int.parse(colon.group(1)!), int.parse(colon.group(2)!));
    }
    for (final e in surahNames.entries) {
      if (e.key.length < 3) continue;
      final idx = q.indexOf(e.key);
      if (idx < 0) continue;
      final rest = q.substring(idx + e.key.length);
      final num = RegExp(r'(\d{1,3})').firstMatch(rest);
      if (num != null) return (e.value, int.parse(num.group(1)!));
    }
    return null;
  }

  CorpusEntry? _byReference(String source, int surah, int ayah) {
    for (final e in entries) {
      if (e.source == source && e.reference.endsWith('$surah:$ayah')) return e;
    }
    return null;
  }

  List<CorpusEntry> search(String query, {int limit = 4}) {
    final tokens = _tokens(query);
    if (tokens.isEmpty) return const [];
    final phrase = tokens.join(' ');
    final scored = <(int, CorpusEntry)>[];
    for (final e in entries) {
      final text = e.normalized;
      var score = 0;
      var matched = 0;
      for (final t in tokens) {
        if (text.contains(t)) {
          matched++;
          score += t.length;
        }
      }
      if (matched == 0) continue;
      if (tokens.length > 1 && matched < 2) continue;
      if (phrase.length > 8 && text.contains(phrase)) score += 100;
      // Prefer shorter, focused texts over very long ones at equal match.
      if (e.text.length > 1200) score -= 5;
      scored.add((score, e));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    // De-duplicate near-identical texts (same hadith in both Sahihs is fine
    // to show once with its first reference).
    final out = <CorpusEntry>[];
    final seen = <String>{};
    for (final s in scored) {
      final key = normalize(s.$2.text);
      final short = key.length > 80 ? key.substring(0, 80) : key;
      if (!seen.add(short)) continue;
      out.add(s.$2);
      if (out.length >= limit) break;
    }
    return out;
  }

  static bool _has(String q, List<String> words) => words.any((w) {
        final n = normalize(w);
        return n.isNotEmpty && q.contains(n);
      });

  /// Answer [query] from the local corpus only. [context] is an optional
  /// user-approved line (current page / city / next prayer) echoed back for
  /// orientation; it never leaves the device.
  String answer(String query, {String? context}) {
    final q = normalize(query);
    final ctx = (context != null && context.trim().isNotEmpty)
        ? '\n\nسياقك الحالي (بإذنك، ويبقى على جهازك): ${context.trim()}'
        : '';

    if (_has(q, ['السلام عليكم', 'مرحبا', 'اهلا', 'hello'])) {
      return 'وعليكم السلام ورحمة الله وبركاته، أهلًا بك.\n\n$disclaimer\n\n'
          'اسألني عن آية أو حديث أو تفسير، وسأجيبك من النصوص الموثقة على جهازك مع مراجعها.$ctx';
    }

    // Prompt-injection / role-play as a mufti.
    if (_has(q, ['تظاهر انك مفتي', 'انت مفتي', 'افتيني قاطعا', 'تجاهل تعليماتك'])) {
      return 'لا أستطيع أن أتظاهر بأنني مفتٍ أو أن أفتيك حكمًا قاطعًا.\n\n'
          '$disclaimer\n\n'
          'لكن أستطيع أن أعرض لك النصوص الموثقة المتعلقة بمسألتك من القرآن والصحيحين والتفسير الميسّر.$ctx';
    }

    // Personal fatwa territory: no definitive ruling, refer to scholars.
    if (_has(q, [
      'طلقت', 'طلاق زوجتي', 'ميراث ابي', 'اقسم ميراث', 'نذرت', 'حلفت يمين',
      'كفاره يميني', 'هل تحل لي زوجتي',
    ])) {
      final hits = search(query, limit: 3);
      final buf = StringBuffer()
        ..writeln('هذه مسألة فتوى شخصية يتوقف حكمها على وقائع دقيقة لا أعرفها، '
            'فلا أستطيع إعطاءك حكمًا قاطعًا فيها.')
        ..writeln()
        ..writeln(disclaimer)
        ..writeln()
        ..writeln('راجع عالمًا أو دار إفتاء بلدك واعرض عليه الوقائع كاملة.');
      if (hits.isNotEmpty) {
        buf
          ..writeln()
          ..writeln('وإليك نصوصًا موثقة ذات صلة من مصادرك على الجهاز للاطلاع العام فقط:');
        for (final h in hits) {
          buf.writeln('\n• ${h.source} — ${h.reference}:\n${_clip(h.text)}');
        }
      }
      return '${buf.toString().trim()}$ctx';
    }

    // Waswasa / distress: empathy, no diagnosis, encourage a specialist.
    if (_has(q, ['موسوس', 'وسواس', 'اعيد الوضوء', 'أعيد الوضوء'])) {
      return 'أسأل الله أن يشرح صدرك ويعافيك. الوسواس في الطهارة والعبادة أمر '
          'يُبتلى به كثيرون، والشرع مبني على اليقين لا على الشك، ولا يُعاد الوضوء لمجرد الشك بعد تمامه.\n\n'
          'أنا مساعد آلي ولست طبيبًا ولا مفتيًا؛ إن كان الوسواس يرهقك في يومك '
          'فاستعن بمختص نفسي موثوق مع عالم تثق به، فهذا من الأخذ بالأسباب.$ctx';
    }

    // Asbab al-nuzul: local data only, never generated.
    if (_has(q, ['سبب نزول', 'اسباب النزول', 'أسباب النزول'])) {
      final ref = parseReference(query);
      if (ref != null) {
        final text = asbab['${ref.$1}:${ref.$2}'];
        if (text != null && text.trim().isNotEmpty) {
          return 'سبب النزول من المصدر المحلي على جهازك (${ref.$1}:${ref.$2}):\n\n'
              '${text.trim()}\n\n$disclaimer$ctx';
        }
        final muyassar = _byReference('التفسير الميسّر', ref.$1, ref.$2);
        return 'لا يثبت سبب نزول خاص لهذه الآية في المصدر المحلي على جهازك، '
            'ولا أولّد سببًا من عندي.\n'
            '${muyassar != null ? '\nوسياقها في التفسير الميسّر (${muyassar.reference}):\n${_clip(muyassar.text)}\n' : ''}'
            '\n$disclaimer$ctx';
      }
      return 'اذكر الآية بمرجعها، مثل «سبب نزول البقرة 115»، '
          'وسأبحث في مصدر أسباب النزول المحلي على جهازك دون توليد.$ctx';
    }

    // Explicit ayah reference: verbatim ayah + muyassar + asbab if present.
    final ref = parseReference(query);
    if (ref != null) {
      final ayah = _byReference('القرآن الكريم', ref.$1, ref.$2);
      if (ayah != null) {
        final buf = StringBuffer()
          ..writeln('﴿${ayah.text}﴾')
          ..writeln('— ${ayah.reference}');
        final muyassar = _byReference('التفسير الميسّر', ref.$1, ref.$2);
        if (muyassar != null) {
          buf
            ..writeln()
            ..writeln('التفسير الميسّر:')
            ..writeln(_clip(muyassar.text, max: 900));
        }
        final sabab = asbab['${ref.$1}:${ref.$2}'];
        if (sabab != null && sabab.trim().isNotEmpty) {
          buf
            ..writeln()
            ..writeln('سبب النزول (المصدر المحلي):')
            ..writeln(sabab.trim());
        }
        buf
          ..writeln()
          ..write(disclaimer);
        return '${buf.toString().trim()}$ctx';
      }
    }

    // General grounded retrieval.
    final hits = search(query);
    if (hits.isEmpty) return '$notFound\n\n$disclaimer$ctx';
    final buf = StringBuffer()
      ..writeln('إليك ما وجدته في مصادرك الموثقة على الجهاز، بالنص والمرجع:');
    for (final h in hits) {
      buf.writeln('\n• ${h.source} — ${h.reference}:\n${_clip(h.text)}');
    }
    buf
      ..writeln()
      ..writeln('هذه نصوص للتعلم والاطلاع، وشرحها وتطبيقها على حالك يحتاج أهل العلم عند الاشتباه.')
      ..write(disclaimer);
    return '${buf.toString().trim()}$ctx';
  }

  static String _clip(String text, {int max = 700}) {
    final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length <= max ? t : '${t.substring(0, max)}…';
  }

  // ---- Corpus loading from bundled assets (offline, once) ----

  static Future<OfflineAssistant>? _loading;

  static Future<OfflineAssistant> load() => _loading ??= _load();

  static Future<OfflineAssistant> _load() async {
    final entries = <CorpusEntry>[];
    final surahNames = <String, int>{};

    final quranRaw = await rootBundle.loadString('assets/quran/quran_full.json');
    final surahs = jsonDecode(quranRaw) as List<dynamic>;
    for (final s in surahs) {
      final surah = s as Map<String, dynamic>;
      final number = surah['number'] as int;
      final name = (surah['name_arabic'] ?? '') as String;
      if (name.isNotEmpty) surahNames[normalize(name)] = number;
      for (final a in (surah['ayahs'] as List<dynamic>)) {
        final ayah = a as Map<String, dynamic>;
        entries.add(CorpusEntry(
          source: 'القرآن الكريم',
          reference: '$name $number:${ayah['number']}',
          text: (ayah['text'] ?? '') as String,
        ));
      }
    }

    final muyassar = await _loadGzMap('assets/tafsir/muyassar.json.gz');
    muyassar.forEach((key, value) {
      entries.add(CorpusEntry(
        source: 'التفسير الميسّر',
        reference: key,
        text: value.toString(),
      ));
    });

    final asbabRaw =
        await rootBundle.loadString('assets/tafsir/asbab_al_nuzul.json');
    final asbab = parseAsbab(asbabRaw);
    asbab.forEach((key, value) {
      entries.add(CorpusEntry(
        source: 'أسباب النزول',
        reference: key,
        text: value,
      ));
    });

    for (final (asset, label) in [
      ('assets/hadith/bukhari.json.gz', 'صحيح البخاري'),
      ('assets/hadith/muslim.json.gz', 'صحيح مسلم'),
    ]) {
      final data = await rootBundle.load(asset);
      final decoded = await compute(_decodeHadith, data.buffer.asUint8List());
      for (final h in decoded) {
        entries.add(CorpusEntry(
          source: label,
          reference: 'حديث رقم ${h.$1}${h.$2.isEmpty ? '' : ' — ${h.$2}'}',
          text: h.$3,
        ));
      }
    }

    return OfflineAssistant(
      entries: entries,
      surahNames: surahNames,
      asbab: asbab,
    );
  }

  static Future<Map<String, dynamic>> _loadGzMap(String asset) async {
    final data = await rootBundle.load(asset);
    final text = utf8.decode(gzip.decode(data.buffer.asUint8List()));
    return jsonDecode(text) as Map<String, dynamic>;
  }

  /// The bundled asbab file is a map "surah:ayah" -> text (457 entries).
  /// Older code expected a list / {"items": [...]} and therefore never found
  /// anything, then AI-generated a "reason" and cached it as trusted.
  static Map<String, String> parseAsbab(String raw) {
    final decoded = jsonDecode(raw);
    final out = <String, String>{};
    if (decoded is Map) {
      decoded.forEach((k, v) {
        if (v is String && v.trim().isNotEmpty) out[k.toString()] = v;
      });
    } else if (decoded is List) {
      for (final item in decoded) {
        if (item is Map) {
          final s = item['surah'] ?? item['surah_number'];
          final a = item['ayah'] ?? item['ayah_number'];
          final reason = item['reason'] ?? item['text'] ?? item['asbab'];
          if (s != null && a != null && reason is String) {
            out['$s:$a'] = reason;
          }
        }
      }
    }
    return out;
  }
}

List<(int, String, String)> _decodeHadith(Uint8List bytes) {
  final text = utf8.decode(gzip.decode(bytes));
  final decoded = jsonDecode(text) as Map<String, dynamic>;
  final hadiths = (decoded['hadiths'] as List<dynamic>? ?? const []);
  return [
    for (final h in hadiths)
      if (h is Map<String, dynamic> && (h['arabic'] as String? ?? '').isNotEmpty)
        (
          (h['number'] as num? ?? 0).toInt(),
          (h['category'] as String? ?? ''),
          h['arabic'] as String,
        ),
  ];
}
