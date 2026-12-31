import '../recitation_diff_service.dart';

/// حالة كلمة متوقعة أثناء التسميع اللحظي.
///
/// الحالات المؤقتة (provisional) هي قلب تقليل الإنذارات الكاذبة:
/// الصحيح يُؤكَّد فورًا فيُكشف للقارئ بلا تأخير، أما الخطأ/النقص
/// فيبقى مؤقتًا (كهرماني، بلا تنبيه) حتى تؤكده كلمتان مرساة
/// صحيحتان بعده، أو يُلغى إن صحّح القارئ نفسه. الغموض لا ينبّه أبدًا.
enum AlignmentWordState {
  pending,
  correct,
  wrong,
  missing,
  hint,
  provisionalCorrect,
  provisionalWrong,
  provisionalMissing,
}

/// نوع حدث محاذاة واحد، تستخدمه الواجهة للتنبيه اللطيف عند الخطأ.
enum AlignmentEventType {
  correct,
  wrong,
  missing,
  extra,
  repeated,

  /// إلغاء خطأ مؤقت بعد تصحيح ذاتي: الواجهة تمسح العلامة الكهرمانية.
  retracted,

  /// استعاذة/بسملة في البداية أو «صدق الله العظيم» في النهاية:
  /// تُبتلع صامتة بلا عقوبة ولا تنبيه.
  ignored,
}

class AlignmentEvent {
  final AlignmentEventType type;

  /// موضع الكلمة المتوقعة، أو null للكلمات الزائدة/المكررة.
  final int? index;
  final String recited;

  /// مؤكد أم مؤقت. التنبيه للخطأ/النقص المؤكد فقط؛ الزائدة صامتة
  /// دائمًا (تخفض الدقة ولا تُزعج القارئ أثناء القراءة).
  final bool confirmed;

  const AlignmentEvent(
    this.type, {
    this.index,
    this.recited = '',
    this.confirmed = true,
  });

  bool get isMistake =>
      confirmed &&
      (type == AlignmentEventType.wrong || type == AlignmentEventType.missing);
}

class _PendingMistake {
  final int index;
  final bool isMissing;
  final String recited;
  const _PendingMistake(this.index, this.isMissing, this.recited);
}

/// محرك محاذاة تدريجي محلي بالكامل: يقارن كلمات التفريغ الصوتي
/// بالنص المتوقع كلمةً كلمة أثناء القراءة، دون إرسال النص المتوقع
/// إلى أي نموذج (شرط صدق القياس).
///
/// يصنّف: صحيح (فوري) / خاطئ أو ناقص (مؤقت حتى مرساتين) / زائد
/// (صامت) / مكرر (إعادة مشروعة بلا عقوبة، البحث حتى أول الآية) /
/// مدمج (الحمدلله = كلمتان) / مقسوم (ما لك = كلمة) / متجاهَل
/// (استعاذة وبسملة افتتاحية، صدق الله العظيم ختامية).
class RecitationAlignmentEngine {
  final List<String> expectedWords;
  final List<String> _normalized;

  /// بدايات الآيات داخل [expectedWords] لبحث الإعادة حتى أول الآية
  /// الحالية لا أربع كلمات فقط. فارغة = البحث حتى أول النص.
  final Set<int> ayahStarts;

  /// الوضع المتسامح يقبل فروق التفريغ الصوتي (كلفة موزونة بأزواج
  /// الخلط وحروف المد) كصحيحة حتى لا تكثر الإنذارات الكاذبة؛
  /// الصارم يطابق بعد التطبيع العربي وقاموس الرسم العثماني فقط.
  final bool tolerant;

  final List<AlignmentWordState> states;
  final Map<int, String> wrongRecited = {};
  final List<({int atCursor, String word})> extraWords = [];

  int cursor = 0;
  int repeatedCount = 0;
  int hintsUsed = 0;

  /// أخطاء مؤقتة بانتظار مرساتين، وعدد المراسي الصحيحة المتتالية
  /// منذ آخر خطأ مؤقت.
  final List<_PendingMistake> _pending = [];
  int _anchorsSinceMistake = 0;

  /// وضع الإعادة: المؤشر داخل المقطع المُعاد، أو null.
  int? _repeatCursor;

  /// كلمة مؤجلة قد تكون نصف كلمة مقسومة (ما + لك = مالك).
  String? _deferred;

  /// تقدم الاستعاذة/البسملة الافتتاحية المتجاهَلة.
  int _istiadhaAt = 0;
  int _basmalaAt = 0;
  bool _started = false;

  /// تقدم «صدق الله العظيم» بعد الإكمال.
  int _closingAt = 0;

  /// كلمة الذيل غير المستقر تطابق المتوقعة الحالية: تُعرض خضراء
  /// شفافة كمعاينة دون استهلاكها حتى تستقر في التفريغ.
  int? provisionalCorrectIndex;

  int _fedStableCount = 0;
  int _lastTranscriptLength = 0;

  static const List<String> _istiadha = [
    'اعوذ',
    'بالله',
    'من',
    'الشيطان',
    'الرجيم',
  ];
  static const List<String> _basmala = ['بسم', 'الله', 'الرحمن', 'الرحيم'];
  static const List<String> _closing = ['صدق', 'الله', 'العظيم'];

  RecitationAlignmentEngine(
    this.expectedWords, {
    this.tolerant = true,
    this.ayahStarts = const {},
  })  : _normalized =
            expectedWords.map(RecitationDiffService.normalizeArabic).toList(),
        states = List.filled(expectedWords.length, AlignmentWordState.pending);

  bool get isComplete => cursor >= expectedWords.length;

  /// موضع المعاينة: الكلمة المتوقعة التالية، تُظلَّل في وضعي
  /// الإخفاء والإظهار معًا.
  int get previewCursor => cursor;

  bool get hasProvisionalMistakes => _pending.isNotEmpty;

  int countOf(AlignmentWordState s) => states.where((e) => e == s).length;
  int get correctCount =>
      countOf(AlignmentWordState.correct) +
      countOf(AlignmentWordState.provisionalCorrect);
  int get wrongCount => countOf(AlignmentWordState.wrong);
  int get missingCount => countOf(AlignmentWordState.missing);
  int get extraCount => extraWords.length;

  /// دقة صادقة: الكلمات الزائدة تخفضها، والمكررة والمتجاهَلة لا
  /// تخفضها، والمؤقتة لا تُحسب حتى تُؤكَّد أو تُلغى.
  double get accuracy {
    final denom = correctCount + wrongCount + missingCount + extraCount;
    if (denom == 0) return 100;
    return correctCount / denom * 100;
  }

  bool _matches(int index, String word) {
    if (index < 0 || index >= expectedWords.length) return false;
    return RecitationDiffService.wordsMatch(
      expectedWords[index],
      word,
      tolerant: tolerant,
    );
  }

  /// مطابقة أشد لبحث القفز/الإعادة والتصحيح الذاتي.
  bool _matchesStrictish(int index, String word) {
    if (index < 0 || index >= expectedWords.length) return false;
    if (!tolerant) return _matches(index, word);
    return RecitationDiffService.wordsMatchStrictish(
      expectedWords[index],
      word,
    );
  }

  /// تغذية كلمة مفرّغة واحدة. الصحيح يُؤكَّد فورًا؛ الخطأ مؤقت.
  List<AlignmentEvent> feedWord(String word) {
    final norm = RecitationDiffService.normalizeArabic(word);
    if (norm.isEmpty) return const [];

    // كلمة مؤجلة كانت قد تكون نصف مقسومة: حسمها مع هذه.
    final deferred = _deferred;
    if (deferred != null) {
      _deferred = null;
      if (!isComplete &&
          RecitationDiffService.wordsMatch(
            expectedWords[cursor],
            '$deferred$word',
            tolerant: tolerant,
          )) {
        return _confirmCorrect(cursor, '$deferred $word');
      }
      // لم تكن مقسومة: عالج المؤجلة أولًا ثم هذه.
      final events = _process(deferred, allowDefer: false);
      events.addAll(feedWord(word));
      return events;
    }
    return _process(word, allowDefer: true);
  }

  /// إيقاف مؤقت: لا يُحسم شيء ولا تُولَّد كلمات ناقصة من الصمت؛
  /// الأخطاء المؤقتة تبقى مؤقتة حتى الاستئناف أو الإنهاء.
  void onPause() {}

  /// حسم كل المعلّق (نهاية الجلسة): المؤجلة تُعالج والمؤقت يُؤكَّد.
  List<AlignmentEvent> flush() {
    final events = <AlignmentEvent>[];
    final deferred = _deferred;
    if (deferred != null) {
      _deferred = null;
      events.addAll(_process(deferred, allowDefer: false));
    }
    events.addAll(_confirmPending());
    return events;
  }

  /// تغذية نص جزئي متدفق: [words] هو التفريغ الكامل حتى الآن،
  /// ولا تُغذّى إلا الكلمات المستقرة (كلها عدا آخر [unstableTail])
  /// حتى لا يومض التظليل مع تنقيح النموذج لذيل النص. بفضل الطبقة
  /// المؤقتة يكفي ذيل غير مستقر من كلمة واحدة.
  List<AlignmentEvent> feedPartialTranscript(
    List<String> words, {
    int unstableTail = 1,
    bool isFinal = false,
  }) {
    _lastTranscriptLength = words.length;
    final stableTarget = isFinal
        ? words.length
        : (words.length - unstableTail).clamp(0, words.length);
    final events = <AlignmentEvent>[];
    while (_fedStableCount < stableTarget) {
      events.addAll(feedWord(words[_fedStableCount]));
      _fedStableCount++;
    }
    if (isFinal) {
      provisionalCorrectIndex = null;
      events.addAll(flush());
    } else if (words.length > stableTarget &&
        !isComplete &&
        _matches(cursor, words[stableTarget])) {
      provisionalCorrectIndex = cursor;
    } else {
      provisionalCorrectIndex = null;
    }
    return events;
  }

  List<AlignmentEvent> _confirmPending() {
    if (_pending.isEmpty) return const [];
    final events = <AlignmentEvent>[];
    for (final p in _pending) {
      if (p.isMissing) {
        states[p.index] = AlignmentWordState.missing;
        events.add(
          AlignmentEvent(
            AlignmentEventType.missing,
            index: p.index,
            recited: p.recited,
          ),
        );
      } else {
        states[p.index] = AlignmentWordState.wrong;
        wrongRecited[p.index] = p.recited;
        events.add(
          AlignmentEvent(
            AlignmentEventType.wrong,
            index: p.index,
            recited: p.recited,
          ),
        );
      }
    }
    _pending.clear();
    _anchorsSinceMistake = 0;
    return events;
  }

  /// مرساة صحيحة: بعد مرساتين متتاليتين تُؤكَّد الأخطاء المؤقتة.
  List<AlignmentEvent> _anchor() {
    if (_pending.isEmpty) return const [];
    _anchorsSinceMistake++;
    if (_anchorsSinceMistake >= 2) return _confirmPending();
    return const [];
  }

  List<AlignmentEvent> _confirmCorrect(int index, String recited) {
    states[index] = AlignmentWordState.correct;
    wrongRecited.remove(index);
    if (cursor == index) cursor++;
    _started = true;
    return [
      AlignmentEvent(
        AlignmentEventType.correct,
        index: index,
        recited: recited,
      ),
      ..._anchor(),
    ];
  }

  bool _isOpeningExtra(String word) {
    if (_started) return false;
    // مطابقة المتوقعة الحالية لها الأولوية (الفاتحة تبدأ بالبسملة).
    if (!isComplete && _matches(cursor, word)) return false;
    if (_istiadhaAt < _istiadha.length &&
        RecitationDiffService.wordsMatchStrictish(
          _istiadha[_istiadhaAt],
          word,
        )) {
      _istiadhaAt++;
      return true;
    }
    if (_basmalaAt < _basmala.length &&
        RecitationDiffService.wordsMatchStrictish(_basmala[_basmalaAt], word)) {
      _basmalaAt++;
      return true;
    }
    return false;
  }

  int get _repeatSearchFloor {
    var floor = 0;
    for (final start in ayahStarts) {
      if (start < cursor && start > floor) floor = start;
    }
    return floor;
  }

  List<AlignmentEvent> _process(String word, {required bool allowDefer}) {
    // وضع الإعادة الجاري: كلمات المقطع المُعاد بلا عقوبة حتى يلحق
    // بالمؤشر، وأي انحراف يخرج من الوضع ويُعالج طبيعيًا.
    final repeatCursor = _repeatCursor;
    if (repeatCursor != null) {
      if (repeatCursor < cursor && _matches(repeatCursor, word)) {
        repeatedCount++;
        _repeatCursor = repeatCursor + 1 >= cursor ? null : repeatCursor + 1;
        return [AlignmentEvent(AlignmentEventType.repeated, recited: word)];
      }
      _repeatCursor = null;
    }

    if (isComplete) {
      // «صدق الله العظيم» بعد الإكمال متجاهَلة، وغيرها زائدة صامتة.
      if (_closingAt < _closing.length &&
          RecitationDiffService.wordsMatchStrictish(
            _closing[_closingAt],
            word,
          )) {
        _closingAt++;
        return [AlignmentEvent(AlignmentEventType.ignored, recited: word)];
      }
      extraWords.add((atCursor: cursor, word: word));
      return [
        AlignmentEvent(
          AlignmentEventType.extra,
          recited: word,
          confirmed: false,
        ),
      ];
    }

    if (_isOpeningExtra(word)) {
      return [AlignmentEvent(AlignmentEventType.ignored, recited: word)];
    }

    // مدمجة: كلمة مفرّغة واحدة = كلمتان متوقعتان (الحمدلله).
    if (cursor + 1 < expectedWords.length &&
        RecitationDiffService.wordsMatch(
          '${expectedWords[cursor]}${expectedWords[cursor + 1]}',
          word,
          tolerant: tolerant,
        ) &&
        !_matches(cursor, word)) {
      final first = cursor;
      states[first] = AlignmentWordState.correct;
      states[first + 1] = AlignmentWordState.correct;
      cursor += 2;
      _started = true;
      return [
        AlignmentEvent(AlignmentEventType.correct, index: first, recited: word),
        AlignmentEvent(
          AlignmentEventType.correct,
          index: first + 1,
          recited: word,
        ),
        ..._anchor(),
        ..._anchor(),
      ];
    }

    // صحيح في الموضع الحالي: تأكيد فوري بلا انتظار نظرة أمامية.
    if (_matches(cursor, word)) {
      return _confirmCorrect(cursor, word);
    }

    // تصحيح ذاتي: الكلمة هي نفسها موضع خطأ/نقص مؤقت سابق
    // (قال ملك ثم رب، أو قفز رب ثم قالها). يُلغى المؤقت، وإن كان
    // خطأً صارت الكلمة الخاطئة زائدة صامتة (جدا رب = زائدة + صحيح).
    for (final p in List.of(_pending)) {
      if (_matchesStrictish(p.index, word)) {
        if (p.isMissing) {
          // كلمة ناقصة وصلت بعد كلمة الهبوط: هذا تبديل ترتيب لا
          // تصحيح، فيُؤكَّد النقص وتُبتلع الكلمة حتى لا يتسلسل الخطأ.
          _pending.remove(p);
          states[p.index] = AlignmentWordState.missing;
          return [
            AlignmentEvent(
              AlignmentEventType.missing,
              index: p.index,
              recited: word,
            ),
            AlignmentEvent(AlignmentEventType.repeated, recited: word),
          ];
        }
        _pending.remove(p);
        // كلمة جزئية ثم اكتملت (الحم ثم الحمد) تردد لا زائدة.
        final recitedNorm = RecitationDiffService.normalizeArabic(p.recited);
        final isPartialAttempt = recitedNorm.isNotEmpty &&
            (_normalized[p.index].startsWith(recitedNorm) ||
                recitedNorm.startsWith(_normalized[p.index]));
        if (!p.isMissing && p.recited.isNotEmpty && !isPartialAttempt) {
          extraWords.add((atCursor: p.index, word: p.recited));
        }
        states[p.index] = AlignmentWordState.correct;
        wrongRecited.remove(p.index);
        _started = true;
        return [
          AlignmentEvent(AlignmentEventType.retracted, index: p.index),
          AlignmentEvent(
            AlignmentEventType.correct,
            index: p.index,
            recited: word,
          ),
          ..._anchor(),
        ];
      }
    }

    // مقسومة محتملة: الكلمة بداية المتوقعة (ما من مالك). تُؤجَّل
    // لكلمة واحدة بدل الحكم عليها خطأً؛ الغموض لا ينبّه.
    final norm = RecitationDiffService.normalizeArabic(word);
    if (allowDefer &&
        norm.length >= 2 &&
        _normalized[cursor].length > norm.length &&
        _normalized[cursor].startsWith(norm)) {
      _deferred = word;
      return const [];
    }

    // قفز: الكلمة تطابق موضعًا أماميًا بمطابقة أشد => ما بينهما
    // ناقص مؤقتًا، وكلمة الهبوط مرساة أولى. القريب (حتى 3) يُقبل
    // مباشرة؛ الأبعد (قفز آية) يُقبل فقط إن كان الموضع وحيدًا في
    // النافذة حتى لا تُفسَّر كلمة شائعة قفزًا.
    final jumpMatches = <int>[
      for (var ahead = 1;
          ahead <= 12 && cursor + ahead < expectedWords.length;
          ahead++)
        if (_matchesStrictish(cursor + ahead, word)) ahead,
    ];
    final jumpAhead = jumpMatches.isEmpty
        ? null
        : (jumpMatches.first <= 3
            ? jumpMatches.first
            : (jumpMatches.length == 1 ? jumpMatches.first : null));
    if (jumpAhead != null) {
      final ahead = jumpAhead;
      {
        final events = <AlignmentEvent>[];
        for (var k = 0; k < ahead; k++) {
          states[cursor + k] = AlignmentWordState.provisionalMissing;
          _pending.add(_PendingMistake(cursor + k, true, ''));
          events.add(
            AlignmentEvent(
              AlignmentEventType.missing,
              index: cursor + k,
              confirmed: false,
            ),
          );
        }
        _anchorsSinceMistake = 0;
        final landing = cursor + ahead;
        cursor = landing;
        events.addAll(_confirmCorrect(landing, word));
        return events;
      }
    }

    // إعادة مشروعة: الكلمة من المقطع الحالي حتى أول الآية
    // (تردد أو إعادة آية)، بمطابقة أشد وبلا عقوبة.
    final floor = _repeatSearchFloor;
    for (var back = cursor - 1; back >= floor; back--) {
      if ((states[back] == AlignmentWordState.correct ||
              states[back] == AlignmentWordState.hint) &&
          _matchesStrictish(back, word)) {
        repeatedCount++;
        _repeatCursor = back + 1 >= cursor ? null : back + 1;
        return [AlignmentEvent(AlignmentEventType.repeated, recited: word)];
      }
    }

    // خاطئة بدل المتوقعة الحالية — مؤقتًا حتى مرساتين أو تصحيح ذاتي.
    states[cursor] = AlignmentWordState.provisionalWrong;
    _pending.add(_PendingMistake(cursor, false, word));
    _anchorsSinceMistake = 0;
    _started = true;
    final idx = cursor++;
    return [
      AlignmentEvent(
        AlignmentEventType.wrong,
        index: idx,
        recited: word,
        confirmed: false,
      ),
    ];
  }

  /// كشف تلميح: يُحسب مساعدة لا خطأ، ويتقدم المؤشر إن كان عندها.
  void markHint(int index) {
    if (index < 0 || index >= states.length) return;
    _pending.removeWhere((p) => p.index == index);
    if (states[index] == AlignmentWordState.pending ||
        states[index] == AlignmentWordState.provisionalWrong ||
        states[index] == AlignmentWordState.provisionalMissing) {
      states[index] = AlignmentWordState.hint;
      hintsUsed++;
    }
    if (index == cursor) cursor++;
  }

  /// إعادة من موضع (إعادة الآية الحالية): مسح الحالات من الموضع.
  ///
  /// عدّاد الكلمات المستقرة المغذاة يُضبط على طول آخر تفريغ معروف
  /// حتى لا تُعاد تغذية كلمات الجلسة السابقة في المحرك المُصفَّر؛
  /// ما يأتي بعد الإعادة فقط هو ما يُعالج.
  void resetTo(int index) {
    final target = index.clamp(0, expectedWords.length);
    for (var i = target; i < states.length; i++) {
      states[i] = AlignmentWordState.pending;
      wrongRecited.remove(i);
    }
    extraWords.removeWhere((e) => e.atCursor >= target);
    _pending.removeWhere((p) => p.index >= target);
    cursor = target;
    _deferred = null;
    _repeatCursor = null;
    provisionalCorrectIndex = null;
    _anchorsSinceMistake = 0;
    _closingAt = 0;
    _fedStableCount = _lastTranscriptLength;
    if (target == 0) {
      _started = false;
      _istiadhaAt = 0;
      _basmalaAt = 0;
    }
  }
}
