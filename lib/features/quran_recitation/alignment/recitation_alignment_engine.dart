import '../recitation_diff_service.dart';

/// حالة كلمة متوقعة أثناء التسميع اللحظي.
///
/// الحالات المؤقتة (provisional) هي قلب تقليل الإنذارات الكاذبة:
/// الصحيح يُؤكَّد فورًا فيُكشف للقارئ بلا تأخير، أما الخطأ/النقص
/// فيبقى مؤقتًا (كهرماني، بلا تنبيه) حتى تؤكده ثلاث كلمات صحيحة
/// تالية له في التسلسل، أو يُلغى إن صحّح القارئ نفسه. الغموض
/// والإعادة والإيقاف المؤقت لا تنبّه أبدًا، والمعلّق عند إنهاء
/// الجلسة بلا ثلاث كلمات مؤكدة يُلغى ولا يُحسب خطأً: قد يكون
/// القارئ توقف قبل تصحيح نفسه أو أسقط النموذج كلمة من الذيل.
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

  /// عدد الكلمات الصحيحة التالية في التسلسل منذ هذا الخطأ المؤقت.
  /// لكل خطأ عدّاده: لا يؤكَّد إلا بثلاث كلمات تالية له هو، فلا
  /// تؤكّد كلماتٌ سابقة لخطأ ثانٍ الخطأَ الثاني مبكرًا.
  int anchors = 0;

  _PendingMistake(this.index, this.isMissing, this.recited);

  _PendingMistake copy() =>
      _PendingMistake(index, isMissing, recited)..anchors = anchors;
}

/// لقطة حالة قبل تغذية كلمة مستقرة من التفريغ المتدفق، لاسترجاعها
/// إن نقّح النموذج كلمة سبق تثبيتها (ملك ← رب): بلا استرجاع يبقى
/// الخطأ المؤقت من الصيغة القديمة ويؤكَّد بمراسي ما بعدها رغم أن
/// التفريغ النهائي صحيح، وهو إنذار كاذب صرف.
class _Snapshot {
  final List<AlignmentWordState> states;
  final Map<int, String> wrongRecited;
  final List<({int atCursor, String word})> extraWords;
  final int cursor;
  final int repeatedCount;
  final int hintsUsed;
  final List<_PendingMistake> pending;
  final int? repeatCursor;
  final String? deferred;
  final int istiadhaAt;
  final int basmalaAt;
  final bool started;
  final int closingAt;

  const _Snapshot({
    required this.states,
    required this.wrongRecited,
    required this.extraWords,
    required this.cursor,
    required this.repeatedCount,
    required this.hintsUsed,
    required this.pending,
    required this.repeatCursor,
    required this.deferred,
    required this.istiadhaAt,
    required this.basmalaAt,
    required this.started,
    required this.closingAt,
  });
}

/// محرك محاذاة تدريجي محلي بالكامل: يقارن كلمات التفريغ الصوتي
/// بالنص المتوقع كلمةً كلمة أثناء القراءة، دون إرسال النص المتوقع
/// إلى أي نموذج (شرط صدق القياس).
///
/// يصنّف: صحيح (فوري) / خاطئ أو ناقص (مؤقت حتى ثلاث كلمات
/// صحيحة تالية) / زائد (صامت) / مكرر (إعادة مشروعة بلا عقوبة،
/// البحث حتى أول الآية السابقة) / مدمج (الحمدلله = كلمتان) /
/// مقسوم (ما لك = كلمة) / متجاهَل (استعاذة وبسملة افتتاحية،
/// صدق الله العظيم ختامية). الافتراضي متسامح صوتيًا؛ الصارم
/// خيار صريح من القارئ فقط.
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

  /// كلمات صحيحة تالية لازمة لتأكيد خطأ/نقص مؤقت والتنبيه له.
  /// ثلاث لا اثنتان: كلمتان تاليتان قد تأتيان قبل أن ينتبه القارئ
  /// ويصحّح نفسه، وتنقيح النموذج لذيل التفريغ يمتد غالبًا كلمتين.
  static const int confirmationAnchors = 3;

  /// أخطاء مؤقتة بانتظار ثلاث كلمات صحيحة تالية لكل منها.
  final List<_PendingMistake> _pending = [];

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

  /// الكلمات المستقرة المغذاة من التفريغ المتدفق ولقطة قبل كل
  /// منها، لكشف تنقيح النموذج لكلمة مثبّتة والاسترجاع إليها.
  /// اللقطة null بعد resetTo: لا استرجاع عبر إعادة يدوية.
  List<String> _fedWords = [];
  List<_Snapshot?> _snapshots = [];
  List<String> _lastTranscriptWords = [];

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
    return _matchText(expectedWords[index], word);
  }

  /// أزواج خلط صوتي إضافية فوق ما في خدمة الفرق، من أخطاء تفريغ
  /// عربية شائعة: ش/س، خ/ح، ث/ت، ذ/ظ، ط/د، ن/م (إخفاء وإقلاب)،
  /// وج/ك أو ج/ق (جيم مصرية يكتبها النموذج گ فتُطبَّع كافًا).
  static const List<(String, String)> _extraConfusions = [
    ('ش', 'س'),
    ('خ', 'ح'),
    ('ث', 'ت'),
    ('ذ', 'ظ'),
    ('ط', 'د'),
    ('ن', 'م'),
    ('ج', 'ك'),
    ('ج', 'ق'),
  ];

  static bool _isConfusionPair(String a, String b) {
    // أزواج خدمة الفرق تظهر عبر كلفتها الموزونة؛ هنا الإضافية فقط
    // لحارس الحرف الأول وفرق الحرف الواحد في الكلمات القصيرة.
    const base = [
      ('ذ', 'ز'),
      ('ث', 'س'),
      ('ص', 'س'),
      ('ض', 'ظ'),
      ('ط', 'ت'),
      ('ق', 'ك'),
      ('ح', 'ه'),
      ('غ', 'خ'),
      ('س', 'ز'),
      ('ت', 'د'),
      ('ض', 'د'),
      ('ظ', 'ز'),
      ('ع', 'ا'),
    ];
    for (final (x, y) in [...base, ..._extraConfusions]) {
      if ((a == x && b == y) || (a == y && b == x)) return true;
    }
    return false;
  }

  static Set<String> _prefixDrops(String normalized) {
    final out = <String>{normalized};
    var w = normalized;
    for (var layer = 0; layer < 2; layer++) {
      String? dropped;
      if (w.length > 3 && w.startsWith('ال')) {
        dropped = w.substring(2);
      } else if (w.length > 2 && 'وفبل'.contains(w[0])) {
        dropped = w.substring(1);
      }
      if (dropped == null || dropped.length < 2) break;
      out.add(dropped);
      w = dropped;
    }
    return out;
  }

  /// كلفة حذف/إدخال حرف في موضعه: المد رخيص، والهاء الختامية
  /// رخيصة (في/فيه، عليه/علي)، والنون قبل حروف الإدغام والإقلاب
  /// رخيصة (أن لا ← ألا، من ربهم ← مربهم)، والمضاعف رخيص.
  static double _dropCost(String word, int i) {
    final ch = word[i];
    if ('اوي'.contains(ch)) return 0.3;
    if (ch == 'ه' && i == word.length - 1) return 0.3;
    if (ch == 'ن' && i + 1 < word.length && 'يرملونب'.contains(word[i + 1])) {
      return 0.3;
    }
    // المضاعف الثاني فقط رخيص: حذف الحرفين معًا (لله من
    // الحمدلله) حذف كلمة لا حرف مكرر.
    if (i > 0 && word[i - 1] == ch) return 0.2;
    return 1;
  }

  static double _phoneticCost(String a, String b) {
    final dp = List.generate(
      a.length + 1,
      (_) => List<double>.filled(b.length + 1, 0),
    );
    for (var i = 1; i <= a.length; i++) {
      dp[i][0] = dp[i - 1][0] + _dropCost(a, i - 1);
    }
    for (var j = 1; j <= b.length; j++) {
      dp[0][j] = dp[0][j - 1] + _dropCost(b, j - 1);
    }
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final ca = a[i - 1];
        final cb = b[j - 1];
        final sub = dp[i - 1][j - 1] +
            (ca == cb ? 0 : (_isConfusionPair(ca, cb) ? 0.4 : 1.0));
        final del = dp[i - 1][j] + _dropCost(a, i - 1);
        final ins = dp[i][j - 1] + _dropCost(b, j - 1);
        var best = sub;
        if (del < best) best = del;
        if (ins < best) best = ins;
        dp[i][j] = best;
      }
    }
    return dp[a.length][b.length];
  }

  /// هيكل الكلمة بلا مد ولا هاء ختامية، لحارس الكلمات القصيرة:
  /// قل/قول وفي/فيه هيكل واحد، أما قل/كل فهيكلان مختلفان.
  static String _skeleton(String w) {
    var s = w;
    if (s.length > 1 && s.endsWith('ه')) s = s.substring(0, s.length - 1);
    return s.split('').where((c) => !'اوي'.contains(c)).join();
  }

  /// فرق حرف واحد مخلوط صوتيًا لا في أول الكلمة (هذا/هزا،
  /// لم/لن): أول الكلمة هو هويتها في القصيرة (قل/كل مرفوضة).
  static bool _singleConfusionDiff(String a, String b) {
    if (a.length != b.length) return false;
    var diffAt = -1;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        if (diffAt >= 0) return false;
        diffAt = i;
      }
    }
    return diffAt > 0 && _isConfusionPair(a[diffAt], b[diffAt]);
  }

  /// مطابقة متسامحة موسّعة فوق خدمة الفرق (التي لا تُعدَّل هنا):
  /// ميزانية كلفة أوسع، وكلمات قصيرة بلا ميزانية أصلًا في الخدمة
  /// (قل/قول، الذين/الزين، المستقيم/المستقين) تُقبل بحارس هيكل
  /// وحرف أول حتى لا تنهار كلمات مختلفة حقيقية (الرحمن/الرحيم
  /// كلفتها 2 فتُرفض). الصارم يبقى تطبيعًا وقاموس عثماني فقط.
  bool _matchText(String expected, String recited) {
    if (RecitationDiffService.wordsMatch(
      expected,
      recited,
      tolerant: tolerant,
    )) {
      return true;
    }
    if (!tolerant) return false;
    final expNorm = RecitationDiffService.normalizeArabic(expected);
    final recNorm = RecitationDiffService.normalizeArabic(recited);
    if (expNorm.isEmpty || recNorm.isEmpty) return false;
    for (final e in _prefixDrops(expNorm)) {
      for (final r in _prefixDrops(recNorm)) {
        if (e == r) return true;
        // فرق طول ثلاثي فأكثر كلمة أخرى أو مدمجة، لا خلط تفريغ.
        if ((e.length - r.length).abs() >= 3) continue;
        if (e[0] != r[0] && !_isConfusionPair(e[0], r[0])) continue;
        final maxLen = e.length > r.length ? e.length : r.length;
        final budget = maxLen <= 3
            ? 0.45
            : maxLen <= 5
                ? 0.85
                : maxLen <= 7
                    ? 1.25
                    : 1.65;
        if (_phoneticCost(e, r) > budget) continue;
        // القصيرة: هيكل واحد أو خلط حرف واحد غير أولي فقط.
        if (maxLen <= 3 &&
            _skeleton(e) != _skeleton(r) &&
            !_singleConfusionDiff(e, r)) {
          continue;
        }
        return true;
      }
    }
    return false;
  }

  /// طيّ حروف الخلط الصوتي إلى ممثل واحد، لمقارنة بداية كلمة
  /// جزئية بالمتوقعة فقط (السرا بداية الصراط). الطيّ الواسع هنا
  /// آمن لأنه يؤجل الحكم كلمة واحدة ولا يؤكد صحة.
  static String _folded(String w) {
    const fold = {
      'ص': 'س',
      'ث': 'س',
      'ش': 'س',
      'ض': 'ز',
      'ظ': 'ز',
      'ذ': 'ز',
      'ط': 'ت',
      'د': 'ت',
      'ق': 'ك',
      'ج': 'ك',
      'خ': 'ح',
      'غ': 'ح',
      'ه': 'ح',
      'ن': 'م',
    };
    return w.split('').map((c) => fold[c] ?? c).join();
  }

  /// مطابقة أشد لبحث القفز البعيد فقط.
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
      if (!isComplete && _matchText(expectedWords[cursor], '$deferred$word')) {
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

  /// نهاية الجلسة: المؤجلة تُعالج، والمعلّق الذي لم تؤكده ثلاث
  /// كلمات تالية يُلغى ولا يُحسب خطأً ولا يُنبَّه له. الإيقاف أو
  /// الإنهاء في منتصف تصحيح ذاتي أو بعد إسقاط النموذج كلمة ذيل
  /// لا يجوز أن يحوّل المؤقت الكهرماني إلى خطأ مؤكد.
  List<AlignmentEvent> flush() {
    final events = <AlignmentEvent>[];
    final deferred = _deferred;
    if (deferred != null) {
      _deferred = null;
      events.addAll(_process(deferred, allowDefer: false));
    }
    events.addAll(_retractPending());
    return events;
  }

  /// إلغاء كل المؤقت: تعود كلماته معلّقة بلا علامة، وتمسح
  /// الواجهة الكهرماني بحدث retracted.
  List<AlignmentEvent> _retractPending() {
    if (_pending.isEmpty) return const [];
    final events = <AlignmentEvent>[];
    for (final p in _pending) {
      if (states[p.index] == AlignmentWordState.provisionalWrong ||
          states[p.index] == AlignmentWordState.provisionalMissing) {
        states[p.index] = AlignmentWordState.pending;
      }
      events.add(AlignmentEvent(AlignmentEventType.retracted, index: p.index));
    }
    _pending.clear();
    return events;
  }

  _Snapshot _takeSnapshot() => _Snapshot(
        states: List.of(states),
        wrongRecited: Map.of(wrongRecited),
        extraWords: List.of(extraWords),
        cursor: cursor,
        repeatedCount: repeatedCount,
        hintsUsed: hintsUsed,
        pending: _pending.map((p) => p.copy()).toList(),
        repeatCursor: _repeatCursor,
        deferred: _deferred,
        istiadhaAt: _istiadhaAt,
        basmalaAt: _basmalaAt,
        started: _started,
        closingAt: _closingAt,
      );

  /// استرجاع حالة ما قبل الكلمة المغذاة رقم [at] بعد تنقيح
  /// النموذج لها، مع أحداث تُزامن الواجهة: ما عاد معلّقًا يُلغى
  /// كهرمانيه/أحمره، وما عاد صحيحًا يُكشف.
  List<AlignmentEvent> _rollbackTo(int at) {
    final snap = _snapshots[at]!;
    final oldStates = List.of(states);
    states.setAll(0, snap.states);
    wrongRecited
      ..clear()
      ..addAll(snap.wrongRecited);
    extraWords
      ..clear()
      ..addAll(snap.extraWords);
    cursor = snap.cursor;
    repeatedCount = snap.repeatedCount;
    hintsUsed = snap.hintsUsed;
    _pending
      ..clear()
      ..addAll(snap.pending.map((p) => p.copy()));
    _repeatCursor = snap.repeatCursor;
    _deferred = snap.deferred;
    _istiadhaAt = snap.istiadhaAt;
    _basmalaAt = snap.basmalaAt;
    _started = snap.started;
    _closingAt = snap.closingAt;
    provisionalCorrectIndex = null;
    _fedWords = _fedWords.sublist(0, at);
    _snapshots = _snapshots.sublist(0, at);
    _fedStableCount = at;

    final events = <AlignmentEvent>[];
    for (var i = 0; i < states.length; i++) {
      if (oldStates[i] == states[i]) continue;
      switch (states[i]) {
        case AlignmentWordState.correct:
        case AlignmentWordState.hint:
          events.add(AlignmentEvent(AlignmentEventType.correct, index: i));
        case AlignmentWordState.wrong:
          events.add(
            AlignmentEvent(
              AlignmentEventType.wrong,
              index: i,
              recited: wrongRecited[i] ?? '',
            ),
          );
        case AlignmentWordState.missing:
          events.add(AlignmentEvent(AlignmentEventType.missing, index: i));
        case AlignmentWordState.provisionalWrong:
          events.add(
            AlignmentEvent(
              AlignmentEventType.wrong,
              index: i,
              confirmed: false,
            ),
          );
        case AlignmentWordState.provisionalMissing:
          events.add(
            AlignmentEvent(
              AlignmentEventType.missing,
              index: i,
              confirmed: false,
            ),
          );
        case AlignmentWordState.pending:
        case AlignmentWordState.provisionalCorrect:
          events.add(
            AlignmentEvent(AlignmentEventType.retracted, index: i),
          );
      }
    }
    return events;
  }

  /// تغذية نص جزئي متدفق: [words] هو التفريغ الكامل حتى الآن،
  /// ولا تُغذّى إلا الكلمات المستقرة (كلها عدا آخر [unstableTail])
  /// حتى لا يومض التظليل مع تنقيح النموذج لذيل النص. الذيل
  /// الافتراضي كلمتان لا واحدة: النموذج ينقّح غالبًا آخر كلمتين،
  /// وتثبيت كلمة ثم تنقيحها كان يترك خطأً مؤقتًا يؤكَّد بمراسي
  /// ما بعدها. وإن نقّح كلمة مثبّتة رغم ذلك استُرجعت حالتها
  /// وأُعيدت تغذية الصيغة الجديدة، فلا يُعاقَب القارئ على
  /// صيغة حذفها النموذج نفسه.
  List<AlignmentEvent> feedPartialTranscript(
    List<String> words, {
    int unstableTail = 2,
    bool isFinal = false,
  }) {
    _lastTranscriptLength = words.length;
    _lastTranscriptWords = List.of(words);
    final stableTarget = isFinal
        ? words.length
        : (words.length - unstableTail).clamp(0, words.length);
    final events = <AlignmentEvent>[];

    // كشف تنقيح كلمة سبق تثبيتها والاسترجاع إلى ما قبلها.
    final common =
        words.length < _fedStableCount ? words.length : _fedStableCount;
    int? divergence;
    for (var i = 0; i < common; i++) {
      if (RecitationDiffService.normalizeArabic(words[i]) !=
          RecitationDiffService.normalizeArabic(_fedWords[i])) {
        if (i < _snapshots.length && _snapshots[i] != null) {
          divergence = i;
          break;
        }
        // تنقيح قبل إعادة يدوية لا لقطة له: يُقبل صامتًا حتى لا
        // يحجب كشف تنقيح لاحق قابل للاسترجاع.
        _fedWords[i] = words[i];
      }
    }
    if (divergence == null && isFinal && words.length < _fedStableCount) {
      // التفريغ النهائي أقصر مما ثُبّت: كلمات الذيل حُذفت.
      divergence = words.length;
    }
    if (divergence != null &&
        divergence < _snapshots.length &&
        _snapshots[divergence] != null) {
      events.addAll(_rollbackTo(divergence));
    }

    while (_fedStableCount < stableTarget) {
      // محاذاة قوائم الاسترجاع مع عدّاد التغذية بعد resetTo.
      while (_fedWords.length < _fedStableCount) {
        _fedWords.add('');
        _snapshots.add(null);
      }
      if (_fedWords.length == _fedStableCount) {
        _fedWords.add(words[_fedStableCount]);
        _snapshots.add(_takeSnapshot());
      } else {
        _fedWords[_fedStableCount] = words[_fedStableCount];
        _snapshots[_fedStableCount] = _takeSnapshot();
      }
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

  List<AlignmentEvent> _confirmMistakes(List<_PendingMistake> ready) {
    if (ready.isEmpty) return const [];
    final events = <AlignmentEvent>[];
    for (final p in ready) {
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
    _pending.removeWhere(ready.contains);
    return events;
  }

  /// كلمة صحيحة تالية في التسلسل: تُحسب مرساة واحدة لكل خطأ
  /// مؤقت قائم، ولا يؤكَّد خطأ إلا بثلاث مراسي تالية له. كلمة
  /// مدمجة واحدة مرساة واحدة لا اثنتان، فالتأكيد بعدد الكلمات
  /// المنطوقة التالية لا بعدد المتوقعة المستهلكة.
  List<AlignmentEvent> _anchor() {
    if (_pending.isEmpty) return const [];
    for (final p in _pending) {
      p.anchors++;
    }
    final ready =
        _pending.where((p) => p.anchors >= confirmationAnchors).toList();
    return _confirmMistakes(ready);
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
    // مطابقة متسامحة: أعوذ قد تُفرَّغ اعوز، والشيطان اشيطان؛
    // الصارمة هنا كانت تجعل الاستعاذة خطأً في أول كلمة متوقعة.
    if (_istiadhaAt < _istiadha.length &&
        _matchText(_istiadha[_istiadhaAt], word)) {
      _istiadhaAt++;
      return true;
    }
    if (_basmalaAt < _basmala.length &&
        _matchText(_basmala[_basmalaAt], word)) {
      _basmalaAt++;
      return true;
    }
    return false;
  }

  /// أرضية بحث الإعادة: أول الآية السابقة لا الحالية، فإعادة
  /// الآية السابقة كاملة تردد مشروع شائع، وحصر البحث في الحالية
  /// كان يحوّل كلماتها إلى أخطاء متسلسلة عند المؤشر.
  int get _repeatSearchFloor {
    final starts = ayahStarts.where((s) => s < cursor).toList()..sort();
    if (starts.length >= 2) return starts[starts.length - 2];
    return 0;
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
          _matchText(_closing[_closingAt], word)) {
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

    // مدمجة: كلمة مفرّغة واحدة = كلمتان متوقعتان (الحمدلله،
    // ياأيها، وبإدغام مربهم = من ربهم وألا = أن لا).
    if (cursor + 1 < expectedWords.length &&
        _matchText(
            '${expectedWords[cursor]}${expectedWords[cursor + 1]}', word) &&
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
        // كلمة منطوقة واحدة = مرساة واحدة، لا تأكيد مضاعف.
        ..._anchor(),
      ];
    }

    // صحيح في الموضع الحالي: تأكيد فوري بلا انتظار نظرة أمامية.
    if (_matches(cursor, word)) {
      return _confirmCorrect(cursor, word);
    }

    // تصحيح ذاتي: الكلمة هي نفسها موضع خطأ/نقص مؤقت سابق
    // (قال ملك ثم رب، أو قفز رب ثم قالها). يُلغى المؤقت بلا تنبيه،
    // وإن كان خطأً صارت الكلمة الخاطئة زائدة صامتة (جدا رب =
    // زائدة + صحيح). المطابقة متسامحة لا صارمة: التصحيح نفسه قد
    // يُفرَّغ بخلط صوتي (السراط تصحيحًا للصراط) فلا يجوز أن يفشل
    // التصحيح لسبب التفريغ ذاته. وكلمة النقص الواصلة متأخرة
    // (تبديل ترتيب، أو كلمة هبوط هلوسها النموذج مبكرًا ثم قال
    // القارئ التسلسل صحيحًا) تلغي النقص: قيلت الكلمتان، والغموض
    // لا ينبّه. كلمة التصحيح ليست مرساة لخطأ مؤقت آخر، فهي ليست
    // كلمة تالية في التسلسل.
    for (final p in List.of(_pending)) {
      if (_matches(p.index, word)) {
        _pending.remove(p);
        if (!p.isMissing) {
          // كلمة جزئية ثم اكتملت (الحم ثم الحمد) تردد لا زائدة.
          final recitedNorm = RecitationDiffService.normalizeArabic(p.recited);
          final isPartialAttempt = recitedNorm.isNotEmpty &&
              (_normalized[p.index].startsWith(recitedNorm) ||
                  recitedNorm.startsWith(_normalized[p.index]));
          if (p.recited.isNotEmpty && !isPartialAttempt) {
            extraWords.add((atCursor: p.index, word: p.recited));
          }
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
        ];
      }
    }

    // مقسومة/جزئية محتملة: الكلمة بداية المتوقعة (ما من مالك،
    // الحم من الحمد، السرا من الصراط بعد طيّ الخلط الصوتي).
    // تُؤجَّل لكلمة واحدة بدل الحكم عليها خطأً؛ الغموض لا ينبّه،
    // فإن جاءت الكلمة كاملة بعدها صحّحت المؤجلة نفسها أعلاه.
    final norm = RecitationDiffService.normalizeArabic(word);
    if (allowDefer &&
        norm.length >= 2 &&
        _normalized[cursor].length > norm.length &&
        _folded(_normalized[cursor]).startsWith(_folded(norm))) {
      _deferred = word;
      return const [];
    }

    // تصحيح متأخر لخطأ/نقص تأكد فعلًا ثم عاد القارئ فقال الكلمة:
    // تُصحَّح العلامة في الملخص ولا يتسلسل خطأ جديد عند المؤشر.
    // التنبيه السابق لا يُسترجع، لكن «مُعلَّم خاطئًا وهو صحيح»
    // لا يبقى في النتيجة.
    for (var back = cursor - 1; back >= 0 && back >= cursor - 8; back--) {
      if ((states[back] == AlignmentWordState.wrong ||
              states[back] == AlignmentWordState.missing) &&
          _matches(back, word)) {
        states[back] = AlignmentWordState.correct;
        wrongRecited.remove(back);
        return [
          AlignmentEvent(AlignmentEventType.retracted, index: back),
          AlignmentEvent(
            AlignmentEventType.correct,
            index: back,
            recited: word,
          ),
        ];
      }
    }

    // مرشحا تفسير متنافسان: قفز أمامي أو إعادة خلفية. القفز
    // القريب (حتى 3) بمطابقة متسامحة فكلمة الهبوط قد تُفرَّغ
    // بخلط صوتي (العالمن) والصارمة كانت تحوّلها خطأً متسلسلًا؛
    // الأبعد (قفز آية) بمطابقة أشد وموضع وحيد فقط حتى لا تُفسَّر
    // كلمة شائعة قفزًا بعيدًا. عند تعدد المواضع الأمامية يُختار
    // الأقرب: الأبعد كان يجعل كلمات قيلت فعلًا ناقصة، ووصول
    // الناقصة متأخرة يلغي نقصها إن كان التفسير خاطئًا.
    final jumpMatches = <int>[
      for (var ahead = 1;
          ahead <= 12 && cursor + ahead < expectedWords.length;
          ahead++)
        if (_matchesStrictish(cursor + ahead, word) ||
            (ahead <= 3 && _matches(cursor + ahead, word)))
          ahead,
    ];
    final jumpAhead = jumpMatches.isEmpty
        ? null
        : (jumpMatches.first <= 3
            ? jumpMatches.first
            : (jumpMatches.length == 1 ? jumpMatches.first : null));

    // إعادة مشروعة: الكلمة من الآية الحالية أو السابقة (تردد أو
    // إعادة آية)، بمطابقة متسامحة فالإعادة نفسها قد تُفرَّغ بخلط
    // صوتي، وبلا عقوبة ولا مرساة لتأكيد خطأ مؤقت.
    int? repeatBack;
    final floor = _repeatSearchFloor;
    for (var back = cursor - 1; back >= floor; back--) {
      if ((states[back] == AlignmentWordState.correct ||
              states[back] == AlignmentWordState.hint) &&
          _matches(back, word)) {
        repeatBack = back;
        break;
      }
    }

    // غموض إعادة/قفز: كلمة تطابق الخلف والأمام معًا. إن كان
    // القفز سيجعل كلمتين فأكثر ناقصة فالإعادة أرجح وأسلم؛ قفز
    // كلمة واحدة يبقى مؤقتًا قابلًا للإلغاء بوصولها متأخرة.
    if (repeatBack != null && (jumpAhead == null || jumpAhead >= 2)) {
      repeatedCount++;
      _repeatCursor = repeatBack + 1 >= cursor ? null : repeatBack + 1;
      return [AlignmentEvent(AlignmentEventType.repeated, recited: word)];
    }

    if (jumpAhead != null) {
      final ahead = jumpAhead;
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
      final landing = cursor + ahead;
      cursor = landing;
      // كلمة الهبوط أولى الكلمات التالية المؤكدة للنقص.
      events.addAll(_confirmCorrect(landing, word));
      return events;
    }

    if (repeatBack != null) {
      repeatedCount++;
      _repeatCursor = repeatBack + 1 >= cursor ? null : repeatBack + 1;
      return [AlignmentEvent(AlignmentEventType.repeated, recited: word)];
    }

    // خاطئة بدل المتوقعة الحالية — مؤقتًا حتى ثلاث كلمات صحيحة
    // تالية أو تصحيح ذاتي. قد تكون زائدة مهلوسة: إن جاءت المتوقعة
    // بعدها أُلغي هذا المؤقت وصارت زائدة صامتة.
    states[cursor] = AlignmentWordState.provisionalWrong;
    _pending.add(_PendingMistake(cursor, false, word));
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
    _closingAt = 0;
    _fedStableCount = _lastTranscriptLength;
    // لا استرجاع عبر إعادة يدوية: كلمات التفريغ السابق معروفة
    // المواضع لكن بلا لقطات، وما يأتي بعدها يأخذ لقطاته.
    _fedWords = List.of(_lastTranscriptWords);
    _snapshots =
        List<_Snapshot?>.filled(_fedWords.length, null, growable: true);
    if (target == 0) {
      _started = false;
      _istiadhaAt = 0;
      _basmalaAt = 0;
    }
  }
}
