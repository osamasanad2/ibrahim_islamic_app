enum RecitationWordStatus { correct, wrong, missing, extra }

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

/// تطبيع ومطابقة كلمات التسميع.
///
/// المشكلة الأساسية: النص المتوقع بالرسم العثماني (الصَّلَوٰة،
/// ٱلسَّمَٰوَٰت، مَٰلِك) بينما التفريغ الصوتي يكتب بالإملاء الحديث
/// (الصلاة، السماوات، مالك) وبأخطاء تفريغ متوقعة (السراط بدل
/// الصراط، المغظوب بدل المغضوب). المطابقة الحرفية تعاقب القارئ
/// الصحيح، لذا طبقات:
/// 1. [normalizeArabic]: حذف التشكيل وتوحيد الهمزات/التاء/المقصورة
///    وقاموس رسم عثماني ← إملائي.
/// 2. [wordVariants]: الألف الخنجرية (ٰ) محذوفة ومحوّلة إلى ا معًا
///    (الرحمٰن ← الرحمن والرحمان) حتى يطابق أيّ إملاء يخرجه النموذج.
/// 3. [lenientKey]: نهاية ة/ت/ه، إدغام ال الشمسية، طيّ الحرف المضاعف.
/// 4. [weightedCost]: كلفة تحرير موزونة بأزواج الخلط الصوتي الشائعة
///    في التفريغ وحروف المد، بميزانية حسب طول الكلمة وحارس للحرف الأول.
class RecitationDiffService {
  // التشكيل وعلامات الوقف القرآنية والتطويل. الألف الخنجرية ٰ
  // (U+0670) تُعالج وحدها في wordVariants قبل الحذف.
  static final RegExp _diacriticsRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640\u08D3-\u08FF]',
  );
  static const String _daggerAlif = '\u0670';

  static final RegExp _nonArabicLetterRegex = RegExp(
    r'[^\u0621-\u063A\u0641-\u064A\s]',
  );
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// رسم عثماني ← إملائي، بمفاتيح بعد التطبيع الأساسي (ة←ه إلخ).
  /// كلمات لا يصلحها حذف الألف الخنجرية وحده.
  static const Map<String, String> _uthmaniDictionary = {
    'الصلوه': 'الصلاه', // الصَّلَوٰة
    'صلوه': 'صلاه',
    'الزكوه': 'الزكاه', // الزَّكَوٰة
    'زكوه': 'زكاه',
    'الحيوه': 'الحياه', // الْحَيَوٰة
    'حيوه': 'حياه',
    'الربوا': 'الربا', // الرِّبَوٰا
    'ربوا': 'ربا',
    'السموت': 'السماوات', // السَّمَٰوَٰت عند حذف الخنجريتين
    'سموت': 'سماوات',
    'السموات': 'السماوات',
    'سموات': 'سماوات',
    'ابراهم': 'ابراهيم', // إِبْرَٰهِيم
    'اسمعيل': 'اسماعيل',
    'اسحق': 'اسحاق',
    'سليمن': 'سليمان',
    'هرون': 'هارون',
    'داود': 'داوود',
    'قران': 'قران',
    'هاذا': 'هذا',
    'هاذه': 'هذه',
    'ذالك': 'ذلك',
    'اولايك': 'اوليك',
    'لاكن': 'لكن',
    'الرحمان': 'الرحمن',
    'رحمان': 'رحمن',
    'الاه': 'الله',
    'اللاه': 'الله',
    'مشكوه': 'مشكاه', // الْمِشْكَوٰة
    'النجوه': 'النجاه',
    'الغدوه': 'الغداه',
    'منوه': 'مناه', // مَنَوٰة
    'الللات': 'اللات',
    'العزى': 'العزي',
  };

  /// بدائل إملائية مشروعة للكلمة نفسها (لا تُحسم باتجاه واحد):
  /// مَٰلِك قد يخرجها النموذج ملك أو مالك، وكلاهما قراءة الكلمة.
  static const Map<String, Set<String>> _spellingVariants = {
    'ملك': {'ملك', 'مالك'},
    'مالك': {'مالك', 'ملك'},
  };

  static String _normalizeWord(String raw, {bool daggerAsAlif = false}) {
    var text = raw
        // حروف فارسية/أردية قد يخرجها النموذج مكان العربية.
        .replaceAll('پ', 'ب')
        .replaceAll('چ', 'ج')
        .replaceAll('گ', 'ك')
        .replaceAll('ڤ', 'ف')
        .replaceAll('ڧ', 'ق')
        .replaceAll('ڭ', 'ك')
        .replaceAll('ک', 'ك') // كاف فارسية
        .replaceAll('ی', 'ي') // ياء فارسية
        .replaceAll('ے', 'ي')
        .replaceAll('ھ', 'ه')
        .replaceAll('ہ', 'ه')
        // ZWNJ/ZWJ لا معنى صوتيًا لهما ويكسران المطابقة.
        .replaceAll('\u200C', '')
        .replaceAll('\u200D', '')
        .replaceAll('\uFEFF', '');
    text = daggerAsAlif
        ? text.replaceAll(_daggerAlif, 'ا')
        : text.replaceAll(_daggerAlif, '');
    text = text.replaceAll(_diacriticsRegex, '');
    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        // الهمزة المفردة ء: النموذج يكتبها ويحذفها بلا ثبات
        // (السماء/السما، شيء/شي) فتُحذف من الطرفين.
        .replaceAll('ء', '');
    text = text.replaceAll(_nonArabicLetterRegex, ' ');
    text = text.replaceAll(_multiSpaceRegex, ' ').trim();
    if (text.isEmpty) return text;
    // قاموس العثماني لكل كلمة على حدة.
    return text.split(' ').map((w) => _uthmaniDictionary[w] ?? w).join(' ');
  }

  /// تطبيع عربي: حذف التشكيل، توحيد الألف والهمزة والتاء المربوطة
  /// والألف المقصورة، ورسم عثماني ← إملائي. الألف الخنجرية محذوفة
  /// هنا؛ صيغتها كألف في [wordVariants].
  static String normalizeArabic(String input) => _normalizeWord(input);

  /// كل الصيغ الإملائية المقبولة لكلمة واحدة بعد التطبيع:
  /// الخنجرية محذوفة ومحوّلة، بدائل القاموس، والمفتاح المتسامح.
  static Set<String> wordVariants(String word, {bool spelling = true}) {
    final variants = <String>{};
    for (final daggerAsAlif in [false, true]) {
      final norm = _normalizeWord(word, daggerAsAlif: daggerAsAlif);
      if (norm.isEmpty) continue;
      variants.add(norm);
      variants.add(lenientKey(norm));
      if (spelling) {
        final spelled = _spellingVariants[norm];
        if (spelled != null) variants.addAll(spelled);
      }
    }
    return variants;
  }

  static const String _sunLetters = 'تثدذرزسشصضطظلن';

  /// مفتاح متسامح يطوي فروقًا لا تغيّر الكلمة المنطوقة:
  /// - نهاية ة/ت/ه واحدة (رحمة/رحمت/رحمه، وقد صارت ة←ه في التطبيع).
  /// - ال الشمسية: الشمس تُنطق اشّمس وقد يكتبها النموذج اشمس،
  ///   فيُحذف «ال» قبل حرف شمسي، وتُحذف ألف الوصل المكتوبة وحدها.
  /// - طيّ الحرف المضاعف (العالمينن/العالمين، محمدّ/محمد) عدا الله
  ///   ولله حتى لا تنهار كلمات مختلفة إليهما.
  static String lenientKey(String normalizedWord) {
    var w = normalizedWord;
    // الله قبل حذف ال الشمسية: ال+ل هنا ليست أداة تعريف قابلة للحذف.
    if (w == 'الله' || w == 'لله' || w == 'بالله' || w == 'والله') return w;
    if (w.length > 2 && w.endsWith('ت')) {
      w = '${w.substring(0, w.length - 1)}ه';
    }
    if (w.length > 3 && w.startsWith('ال') && _sunLetters.contains(w[2])) {
      w = w.substring(2);
    }
    // صيغة الإدغام المكتوبة (اشمس بدل الشمس) تُقارن في wordsMatch
    // مقابل متوقع يبدأ بال شمسية فقط، لا هنا: حذف ألف اسمع يحوّلها
    // إلى مع وهي كلمة أخرى تمامًا.
    final buf = StringBuffer();
    String? prev;
    for (final ch in w.split('')) {
      if (ch != prev) buf.write(ch);
      prev = ch;
    }
    return buf.toString();
  }

  /// أزواج خلط صوتي شائعة في التفريغ العربي: استبدالها أرخص من
  /// استبدال حرف بعيد، لأنها غالبًا خطأ نموذج لا خطأ قارئ.
  static const List<(String, String)> _confusionPairs = [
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
    ('ة', 'ه'),
  ];

  static bool _isConfusion(String a, String b) {
    for (final (x, y) in _confusionPairs) {
      if ((a == x && b == y) || (a == y && b == x)) return true;
    }
    return false;
  }

  static const String _maddLetters = 'اوي';

  /// كلفة تحرير موزونة بين كلمتين مطبّعتين: خلط صوتي 0.4،
  /// إدخال/حذف حرف مد 0.3، غير ذلك 1.
  static double weightedCost(String a, String b) {
    if (a == b) return 0;
    final dp = List.generate(
      a.length + 1,
      (i) => List<double>.generate(b.length + 1, (j) {
        if (i == 0) {
          return b
              .substring(0, j)
              .split('')
              .fold(0.0, (s, c) => s + (_maddLetters.contains(c) ? 0.3 : 1));
        }
        if (j == 0) {
          return a
              .substring(0, i)
              .split('')
              .fold(0.0, (s, c) => s + (_maddLetters.contains(c) ? 0.3 : 1));
        }
        return 0;
      }),
    );
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final ca = a[i - 1];
        final cb = b[j - 1];
        final sub = dp[i - 1][j - 1] +
            (ca == cb ? 0 : (_isConfusion(ca, cb) ? 0.4 : 1.0));
        final del = dp[i - 1][j] + (_maddLetters.contains(ca) ? 0.3 : 1.0);
        final ins = dp[i][j - 1] + (_maddLetters.contains(cb) ? 0.3 : 1.0);
        var best = sub;
        if (del < best) best = del;
        if (ins < best) best = ins;
        dp[i][j] = best;
      }
    }
    return dp[a.length][b.length];
  }

  /// ميزانية الكلفة حسب الطول: الكلمات القصيرة لا تحتمل تقريبًا
  /// (قل/كل كلمتان مختلفتان)، والطويلة تحتمل خلطًا أو خلطين.
  static double _costBudget(int maxLen) {
    if (maxLen <= 3) return 0;
    if (maxLen <= 5) return 0.45;
    if (maxLen <= 7) return 0.85;
    return 1.25;
  }

  /// صيغ بسقوط بادئة عطف/جر قد يلصقها النموذج أو يحذفها:
  /// ورب/رب، فقل/قل، بالله/الله، لله/الله، الرحمن/رحمن.
  static Set<String> _prefixDropVariants(String normalized) {
    final out = <String>{normalized};
    var w = normalized;
    // طبقتان على الأكثر: والرحمن ← الرحمن ← رحمن.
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

  /// هل الكلمة المفرّغة هي المتوقعة؟
  ///
  /// [tolerant] (الافتراضي في التسميع): بدائل إملائية + مفتاح
  /// متسامح + سقوط بادئة + كلفة موزونة ضمن الميزانية، مع حارس
  /// حرف أول: أول حرف يجب أن يطابق أو يخلط صوتيًا مع أول المتوقعة
  /// (بعد سقوط البادئات) حتى لا تُقبل كلمة بعيدة لمجرد تشابه ذيلها.
  /// الصارم: تطبيع وقاموس عثماني فقط.
  static bool wordsMatch(
    String expected,
    String recited, {
    bool tolerant = true,
  }) {
    final expNorm = normalizeArabic(expected);
    final recNorm = normalizeArabic(recited);
    if (expNorm.isEmpty || recNorm.isEmpty) return false;
    if (expNorm == recNorm) return true;
    // الصارم: تطبيع وقاموس عثماني فقط، بلا مفتاح متسامح ولا بدائل.
    if (!tolerant) return false;
    final expVariants = wordVariants(expected);
    final recVariants = wordVariants(recited);
    if (expVariants.intersection(recVariants).isNotEmpty) return true;

    // ال شمسية مدغمة مكتوبة كما تُنطق: الشمس ← اشمس.
    if (expNorm.length > 3 &&
        expNorm.startsWith('ال') &&
        _sunLetters.contains(expNorm[2]) &&
        recNorm.length > 2 &&
        recNorm.startsWith('ا') &&
        recNorm[1] == expNorm[2] &&
        lenientKey(expNorm.substring(2)) == lenientKey(recNorm.substring(1))) {
      return true;
    }

    for (final e in _prefixDropVariants(expNorm)) {
      for (final r in _prefixDropVariants(recNorm)) {
        if (e == r || lenientKey(e) == lenientKey(r)) return true;
        // حارس الحرف الأول.
        if (e[0] != r[0] && !_isConfusion(e[0], r[0])) continue;
        final maxLen = e.length > r.length ? e.length : r.length;
        if (weightedCost(e, r) <= _costBudget(maxLen)) return true;
      }
    }
    return false;
  }

  /// مطابقة أشد لبحث القفز/الإعادة: بدائل إملائية ومفتاح متسامح
  /// فقط، بلا كلفة موزونة ولا سقوط بادئة، حتى لا يُفسَّر خطأ حقيقي
  /// على أنه قفز أو إعادة مشروعة.
  static bool wordsMatchStrictish(String expected, String recited) {
    final expNorm = normalizeArabic(expected);
    final recNorm = normalizeArabic(recited);
    if (expNorm.isEmpty || recNorm.isEmpty) return false;
    if (expNorm == recNorm) return true;
    // بلا بدائل إملائية: ملك الخاطئة بدل رب لا يجوز أن تُفسَّر قفزًا
    // إلى مالك بعد آيتين؛ بديل ملك/مالك يعمل عند الموضع الحالي فقط.
    return wordVariants(expected, spelling: false)
        .intersection(wordVariants(recited, spelling: false))
        .isNotEmpty;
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
  /// Anchors use the tolerant matcher so uthmani spelling and common
  /// ASR confusions do not count as mistakes in the final summary.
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

    bool anchor(int i, int j) =>
        wordsMatch(expected[i].original, recited[j].original);

    // Build LCS DP table
    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        if (anchor(i, j)) {
          dp[i][j] = dp[i + 1][j + 1] + 1;
        } else {
          dp[i][j] = dp[i + 1][j] >= dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1];
        }
      }
    }

    final anchors = <(int, int)>[];
    var i = 0;
    var j = 0;
    while (i < n && j < m) {
      if (anchor(i, j)) {
        anchors.add((i, j));
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }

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
        words.add(
          RecitationDiffWord(
            expected: expected[expStart + k].original,
            recited: recited[recStart + k].original,
            status: RecitationWordStatus.wrong,
          ),
        );
        wrongCount++;
      }

      for (var k = paired; k < expLen; k++) {
        words.add(
          RecitationDiffWord(
            expected: expected[expStart + k].original,
            recited: '',
            status: RecitationWordStatus.missing,
          ),
        );
        missingCount++;
      }

      for (var k = paired; k < recLen; k++) {
        words.add(
          RecitationDiffWord(
            expected: '',
            recited: recited[recStart + k].original,
            status: RecitationWordStatus.extra,
          ),
        );
        extraCount++;
      }
    }

    var prevExp = 0;
    var prevRec = 0;
    for (final (ei, rj) in anchors) {
      processGap(prevExp, ei, prevRec, rj);
      words.add(
        RecitationDiffWord(
          expected: expected[ei].original,
          recited: recited[rj].original,
          status: RecitationWordStatus.correct,
        ),
      );
      correctCount++;
      prevExp = ei + 1;
      prevRec = rj + 1;
    }
    processGap(prevExp, n, prevRec, m);

    // دقة صادقة: الكلمات الزائدة تخفضها كما تخفضها الخاطئة والناقصة.
    final accuracy = (correctCount / (n + extraCount) * 100.0).clamp(
      0.0,
      100.0,
    );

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
