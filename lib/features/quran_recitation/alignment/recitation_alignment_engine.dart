import '../recitation_diff_service.dart';

/// حالة كلمة متوقعة أثناء التسميع اللحظي.
enum AlignmentWordState { pending, correct, wrong, missing, hint }

/// نوع حدث محاذاة واحد، تستخدمه الواجهة للتنبيه اللطيف عند الخطأ.
enum AlignmentEventType { correct, wrong, missing, extra, repeated }

class AlignmentEvent {
  final AlignmentEventType type;

  /// موضع الكلمة المتوقعة، أو null للكلمات الزائدة/المكررة.
  final int? index;
  final String recited;

  const AlignmentEvent(this.type, {this.index, this.recited = ''});

  bool get isMistake =>
      type == AlignmentEventType.wrong ||
      type == AlignmentEventType.missing ||
      type == AlignmentEventType.extra;
}

/// محرك محاذاة تدريجي محلي بالكامل: يقارن كلمات التفريغ الصوتي
/// بالنص المتوقع كلمةً كلمة أثناء القراءة، دون إرسال النص المتوقع
/// إلى أي نموذج (شرط صدق القياس).
///
/// يصنّف: صحيح / خاطئ / ناقص (قفز) / زائد / مكرر (إعادة مشروعة
/// لا تُعاقب كزائدة). يستخدم نظرة أمامية لكلمة واحدة للتمييز بين
/// «كلمة زائدة» و«كلمة خاطئة بدل المتوقعة».
class RecitationAlignmentEngine {
  final List<String> expectedWords;
  final List<String> _normalized;

  /// الوضع المتسامح يقبل فروق التفريغ الصوتي الطفيفة (حرف واحد)
  /// كصحيحة حتى لا تكثر الإنذارات الكاذبة؛ الصارم يطابق حرفيًا
  /// بعد التطبيع العربي.
  final bool tolerant;

  final List<AlignmentWordState> states;
  final Map<int, String> wrongRecited = {};
  final List<({int atCursor, String word})> extraWords = [];

  int cursor = 0;
  int repeatedCount = 0;
  int hintsUsed = 0;

  final List<String> _queue = [];
  int _fedStableCount = 0;

  RecitationAlignmentEngine(this.expectedWords, {this.tolerant = true})
      : _normalized =
            expectedWords.map(RecitationDiffService.normalizeArabic).toList(),
        states = List.filled(
          expectedWords.length,
          AlignmentWordState.pending,
        );

  bool get isComplete => cursor >= expectedWords.length;

  int countOf(AlignmentWordState s) => states.where((e) => e == s).length;
  int get correctCount => countOf(AlignmentWordState.correct);
  int get wrongCount => countOf(AlignmentWordState.wrong);
  int get missingCount => countOf(AlignmentWordState.missing);
  int get extraCount => extraWords.length;

  /// دقة صادقة: الكلمات الزائدة تخفضها، والمكررة لا تخفضها.
  double get accuracy {
    final denom = correctCount + wrongCount + missingCount + extraCount;
    if (denom == 0) return 100;
    return correctCount / denom * 100;
  }

  bool _matches(int index, String normalizedWord) {
    if (index < 0 || index >= _normalized.length) return false;
    final expected = _normalized[index];
    if (expected == normalizedWord) return true;
    if (!tolerant) return false;
    final minLen = expected.length < normalizedWord.length
        ? expected.length
        : normalizedWord.length;
    if (minLen < 4) return false;
    return _levenshtein(expected, normalizedWord) <= 1;
  }

  static int _levenshtein(String a, String b) {
    final dp = List.generate(
      a.length + 1,
      (i) => List<int>.generate(
          b.length + 1, (j) => i == 0 ? j : (j == 0 ? i : 0)),
    );
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var best = dp[i - 1][j] + 1;
        if (dp[i][j - 1] + 1 < best) best = dp[i][j - 1] + 1;
        if (dp[i - 1][j - 1] + cost < best) best = dp[i - 1][j - 1] + cost;
        dp[i][j] = best;
      }
    }
    return dp[a.length][b.length];
  }

  /// تغذية كلمة مفرّغة واحدة. تُحسم الكلمة عند وصول التي بعدها
  /// (نظرة أمامية)، أو عند [flush].
  List<AlignmentEvent> feedWord(String word) {
    final norm = RecitationDiffService.normalizeArabic(word);
    if (norm.isEmpty) return const [];
    _queue.add(word);
    final events = <AlignmentEvent>[];
    while (_queue.length >= 2) {
      events.addAll(_process(_queue.removeAt(0), _queue.first));
    }
    return events;
  }

  /// حسم كل الكلمات المعلّقة (نهاية الجلسة أو إيقاف مؤقت طويل).
  List<AlignmentEvent> flush() {
    final events = <AlignmentEvent>[];
    while (_queue.isNotEmpty) {
      events.addAll(_process(_queue.removeAt(0), null));
    }
    return events;
  }

  /// تغذية نص جزئي متدفق: [words] هو التفريغ الكامل حتى الآن،
  /// ولا تُغذّى إلا الكلمات المستقرة (كلها عدا آخر [unstableTail])
  /// حتى لا يومض التظليل مع تنقيح النموذج لذيل النص.
  List<AlignmentEvent> feedPartialTranscript(
    List<String> words, {
    int unstableTail = 2,
    bool isFinal = false,
  }) {
    final stableTarget = isFinal
        ? words.length
        : (words.length - unstableTail).clamp(0, words.length);
    final events = <AlignmentEvent>[];
    while (_fedStableCount < stableTarget) {
      events.addAll(feedWord(words[_fedStableCount]));
      _fedStableCount++;
    }
    if (isFinal) events.addAll(flush());
    return events;
  }

  List<AlignmentEvent> _process(String word, String? nextWord) {
    final norm = RecitationDiffService.normalizeArabic(word);
    final nextNorm = nextWord == null
        ? null
        : RecitationDiffService.normalizeArabic(nextWord);

    if (isComplete) {
      extraWords.add((atCursor: cursor, word: word));
      return [AlignmentEvent(AlignmentEventType.extra, recited: word)];
    }

    // صحيح في الموضع الحالي.
    if (_matches(cursor, norm)) {
      states[cursor] = AlignmentWordState.correct;
      final idx = cursor++;
      return [
        AlignmentEvent(AlignmentEventType.correct, index: idx, recited: word)
      ];
    }

    // قفز: الكلمة تطابق موضعًا أماميًا قريبًا => ما بينهما ناقص.
    for (var ahead = 1;
        ahead <= 3 && cursor + ahead < _normalized.length;
        ahead++) {
      if (_matches(cursor + ahead, norm)) {
        final events = <AlignmentEvent>[];
        for (var k = 0; k < ahead; k++) {
          states[cursor + k] = AlignmentWordState.missing;
          events.add(
            AlignmentEvent(AlignmentEventType.missing, index: cursor + k),
          );
        }
        states[cursor + ahead] = AlignmentWordState.correct;
        events.add(AlignmentEvent(
          AlignmentEventType.correct,
          index: cursor + ahead,
          recited: word,
        ));
        cursor += ahead + 1;
        return events;
      }
    }

    // إعادة مشروعة: الكلمة من كلمات صحيحة سابقة قريبة (إعادة آية).
    for (var back = 1; back <= 4 && cursor - back >= 0; back++) {
      if (_matches(cursor - back, norm) &&
          states[cursor - back] == AlignmentWordState.correct) {
        repeatedCount++;
        return [AlignmentEvent(AlignmentEventType.repeated, recited: word)];
      }
    }

    // زائدة: الكلمة التالية هي المتوقعة الحالية، فهذه دخيلة.
    if (nextNorm != null && _matches(cursor, nextNorm)) {
      extraWords.add((atCursor: cursor, word: word));
      return [AlignmentEvent(AlignmentEventType.extra, recited: word)];
    }

    // خاطئة بدل المتوقعة الحالية.
    states[cursor] = AlignmentWordState.wrong;
    wrongRecited[cursor] = word;
    final idx = cursor++;
    return [
      AlignmentEvent(AlignmentEventType.wrong, index: idx, recited: word)
    ];
  }

  /// كشف تلميح: يُحسب مساعدة لا خطأ، ويتقدم المؤشر إن كان عندها.
  void markHint(int index) {
    if (index < 0 || index >= states.length) return;
    if (states[index] == AlignmentWordState.pending) {
      states[index] = AlignmentWordState.hint;
      hintsUsed++;
    }
    if (index == cursor) cursor++;
  }

  /// إعادة من موضع (إعادة الآية الحالية): مسح الحالات من الموضع.
  void resetTo(int index) {
    final target = index.clamp(0, expectedWords.length);
    for (var i = target; i < states.length; i++) {
      states[i] = AlignmentWordState.pending;
      wrongRecited.remove(i);
    }
    extraWords.removeWhere((e) => e.atCursor >= target);
    cursor = target;
    _queue.clear();
  }
}
