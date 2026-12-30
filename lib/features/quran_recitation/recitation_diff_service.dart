enum RecitationWordStatus {
  correct,
  wrong,
  missing,
  extra,
}

class RecitationDiffWord {
  final String expected;
  final String recited;
  final RecitationWordStatus status;

  const RecitationDiffWord({
    required this.expected,
    required this.recited,
    required this.status,
  });
}

class RecitationDiffResult {
  final List<RecitationDiffWord> words;
  final double accuracy;
  final int correctCount;
  final int wrongCount;
  final int missingCount;
  final int extraCount;
  final int totalExpected;

  const RecitationDiffResult({
    required this.words,
    required this.accuracy,
    required this.correctCount,
    required this.wrongCount,
    required this.missingCount,
    required this.extraCount,
    required this.totalExpected,
  });

  int get mistakeCount => wrongCount + missingCount + extraCount;
}

class _Token {
  final String original;
  final String normalized;

  const _Token(this.original, this.normalized);
}

class RecitationDiffService {
  // Arabic tashkeel, harakat, tatweel, and Quranic annotation marks.
  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08D3-\u08FF]',
  );

  // Keep only Arabic letters and whitespace after normalization.
  static final RegExp _nonArabicLetterRegex =
      RegExp(r'[^\u0621-\u063A\u0641-\u064A\s]');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// Normalizes Arabic text by removing diacritics/tashkeel and unifying
  /// alef variants, taa marbuta, and alef maksura.
  static String normalizeArabic(String input) {
    var text = input.replaceAll(_diacriticsRegex, '');

    // Normalize Alef variants (أ إ آ ٱ) -> ا
    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا');

    // Normalize Taa Marbuta (ة) -> ه
    text = text.replaceAll('ة', 'ه');

    // Normalize Alef Maksura (ى) -> ي
    text = text.replaceAll('ى', 'ي');

    // Normalize Hamza on Waw/Yaa
    text = text.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');

    // Remove punctuation, verse numbers, and Quranic ornaments
    text = text.replaceAll(_nonArabicLetterRegex, ' ');
    text = text.replaceAll(_multiSpaceRegex, ' ').trim();
    return text;
  }

  static List<_Token> _tokenize(String text) {
    final rawWords = text.trim().split(_multiSpaceRegex);
    final tokens = <_Token>[];
    for (final raw in rawWords) {
      if (raw.isEmpty) continue;
      final norm = normalizeArabic(raw);
      if (norm.isEmpty) continue;
      tokens.add(_Token(raw, norm));
    }
    return tokens;
  }

  /// Returns displayable Quran words (filtering out standalone stop marks).
  static List<String> extractWords(String text) {
    return _tokenize(text).map((t) => t.original).toList();
  }

  /// Word-by-word LCS diff comparing expected Quran text with recited text.
  static RecitationDiffResult compare(String expectedText, String recitedText) {
    final expected = _tokenize(expectedText);
    final recited = _tokenize(recitedText);

    final n = expected.length;
    final m = recited.length;

    if (n == 0) {
      return const RecitationDiffResult(
        words: [],
        accuracy: 0,
        correctCount: 0,
        wrongCount: 0,
        missingCount: 0,
        extraCount: 0,
        totalExpected: 0,
      );
    }

    // Build LCS DP table
    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        if (expected[i].normalized == recited[j].normalized) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
        }
      }
    }

    // Extract LCS anchor pairs (i, j)
    final anchors = <(int, int)>[];
    var i = 0;
    var j = 0;
    while (i < n && j < m) {
      if (expected[i].normalized == recited[j].normalized) {
        anchors.add((i, j));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }

    // Build diff result by aligning gaps between anchors
    final words = <RecitationDiffWord>[];
    var correctCount = 0;
    var wrongCount = 0;
    var missingCount = 0;
    var extraCount = 0;

    void processGap(int expStart, int expEnd, int recStart, int recEnd) {
      final expLen = expEnd - expStart;
      final recLen = recEnd - recStart;
      final paired = expLen < recLen ? expLen : recLen;

      for (var k = 0; k < paired; k++) {
        words.add(RecitationDiffWord(
          expected: expected[expStart + k].original,
          recited: recited[recStart + k].original,
          status: RecitationWordStatus.wrong,
        ));
        wrongCount++;
      }

      for (var k = paired; k < expLen; k++) {
        words.add(RecitationDiffWord(
          expected: expected[expStart + k].original,
          recited: '',
          status: RecitationWordStatus.missing,
        ));
        missingCount++;
      }

      for (var k = paired; k < recLen; k++) {
        words.add(RecitationDiffWord(
          expected: '',
          recited: recited[recStart + k].original,
          status: RecitationWordStatus.extra,
        ));
        extraCount++;
      }
    }

    var prevExp = 0;
    var prevRec = 0;
    for (final (ei, rj) in anchors) {
      processGap(prevExp, ei, prevRec, rj);
      words.add(RecitationDiffWord(
        expected: expected[ei].original,
        recited: recited[rj].original,
        status: RecitationWordStatus.correct,
      ));
      correctCount++;
      prevExp = ei + 1;
      prevRec = rj + 1;
    }
    processGap(prevExp, n, prevRec, m);

    // دقة صادقة: الكلمات الزائدة تخفضها كما تخفضها الخاطئة والناقصة.
    final accuracy =
        (correctCount / (n + extraCount) * 100.0).clamp(0.0, 100.0);

    return RecitationDiffResult(
      words: words,
      accuracy: accuracy,
      correctCount: correctCount,
      wrongCount: wrongCount,
      missingCount: missingCount,
      extraCount: extraCount,
      totalExpected: n,
    );
  }
}
