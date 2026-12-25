import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/storage/local_storage.dart';

/// فئة مسابقة إسلامية
class _QuizCategory {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;

  const _QuizCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });
}

/// سؤال اختيار من متعدد مع شرح مختصر
class _QuizQuestion {
  final String categoryId;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  const _QuizQuestion({
    required this.categoryId,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

/// إحصائيات المستخدم في المسابقات الإسلامية
class _QuizStats {
  final int totalPoints;
  final int bestScore;
  final int quizzesCompleted;
  final Map<String, int> categoryBest;

  const _QuizStats({
    this.totalPoints = 0,
    this.bestScore = 0,
    this.quizzesCompleted = 0,
    this.categoryBest = const {},
  });

  factory _QuizStats.fromJson(Map<String, dynamic> json) {
    final rawMap = json['categoryBest'];
    final parsedMap = <String, int>{};
    if (rawMap is Map) {
      for (final entry in rawMap.entries) {
        parsedMap[entry.key.toString()] = (entry.value as num?)?.toInt() ?? 0;
      }
    }
    return _QuizStats(
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      quizzesCompleted: (json['quizzesCompleted'] as num?)?.toInt() ?? 0,
      categoryBest: parsedMap,
    );
  }

  Map<String, dynamic> toJson() => {
        'totalPoints': totalPoints,
        'bestScore': bestScore,
        'quizzesCompleted': quizzesCompleted,
        'categoryBest': categoryBest,
      };

  String get levelBadge {
    if (totalPoints >= 500) return 'متقن';
    if (totalPoints >= 250) return 'باحث';
    if (totalPoints >= 100) return 'طالب علم';
    return 'مبتدئ';
  }

  IconData get levelIcon {
    if (totalPoints >= 500) return Icons.workspace_premium_rounded;
    if (totalPoints >= 250) return Icons.auto_awesome_rounded;
    if (totalPoints >= 100) return Icons.school_rounded;
    return Icons.eco_rounded;
  }

  int get nextLevelPoints {
    if (totalPoints >= 500) return 500;
    if (totalPoints >= 250) return 500;
    if (totalPoints >= 100) return 250;
    return 100;
  }

  double get levelProgress {
    if (totalPoints >= 500) return 1.0;
    if (totalPoints >= 250) return (totalPoints - 250) / 250;
    if (totalPoints >= 100) return (totalPoints - 100) / 150;
    return totalPoints / 100;
  }
}

/// شاشة المسابقات الإسلامية التفاعلية (اختبر معلوماتك)
class IslamicQuizScreen extends StatefulWidget {
  const IslamicQuizScreen({super.key});

  @override
  State<IslamicQuizScreen> createState() => _IslamicQuizScreenState();
}

class _IslamicQuizScreenState extends State<IslamicQuizScreen> {
  static const String _storageKey = 'islamic_quiz_stats';
  final LocalStorage _storage = LocalStorage();

  _QuizStats _stats = const _QuizStats();

  // حالة الجلسة الحالية
  _QuizCategory? _activeCategory;
  List<_QuizQuestion> _sessionQuestions = const [];
  int _currentIndex = 0;
  int? _selectedOption;
  int _correctCount = 0;
  int _earnedPoints = 0;
  bool _showResult = false;

  static const List<_QuizCategory> _categories = [
    _QuizCategory(
      id: 'quran',
      title: 'القرآن الكريم',
      subtitle: 'سور وآيات وعلوم القرآن',
      icon: Icons.menu_book_rounded,
      accent: Color(0xFF1B8A5A),
    ),
    _QuizCategory(
      id: 'seerah',
      title: 'السيرة النبوية',
      subtitle: 'محطات من حياة النبي ﷺ',
      icon: Icons.auto_stories_rounded,
      accent: Color(0xFFC8922A),
    ),
    _QuizCategory(
      id: 'companions',
      title: 'الصحابة',
      subtitle: 'سير ومناقب الصحابة الكرام',
      icon: Icons.groups_rounded,
      accent: Color(0xFF0E7490),
    ),
    _QuizCategory(
      id: 'fiqh',
      title: 'الفقه والعبادات',
      subtitle: 'أحكام الصلاة والزكاة والصيام',
      icon: Icons.mosque_rounded,
      accent: Color(0xFF4F46E5),
    ),
  ];

  static const List<_QuizQuestion> _allQuestions = [
    // ── القرآن الكريم (7 أسئلة) ───────────────────────────────
    _QuizQuestion(
      categoryId: 'quran',
      question: 'ما هي السورة التي تُعرف بـ «قلب القرآن»؟',
      options: ['سورة يس', 'سورة الرحمن', 'سورة الملك', 'سورة الكهف'],
      correctIndex: 0,
      explanation: 'تُعرف سورة يس بين العلماء بلقب «قلب القرآن» لما فيها من تقرير أصول العقيدة والبعث والتوحيد.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'ما هي السورة الوحيدة في القرآن الكريم التي لا تبدأ بالبسملة؟',
      options: ['سورة الأنفال', 'سورة التوبة', 'سورة النمل', 'سورة الحج'],
      correctIndex: 1,
      explanation: 'سورة التوبة (براءة) لا تبدأ بالبسملة، بينما وردت البسملة مرتين في سورة النمل.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'ما هي أطول آية في القرآن الكريم؟',
      options: [
        'آية الكرسي',
        'آية الدَّين في سورة البقرة',
        'آية المواريث في سورة النساء',
        'آخر آية في سورة الفتح',
      ],
      correctIndex: 1,
      explanation: 'آية الدَّين هي الآية رقم 282 من سورة البقرة، وهي أطول آية في كتاب الله عز وجل.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'كم عدد سور القرآن الكريم؟',
      options: ['110 سور', '112 سورة', '114 سورة', '116 سورة'],
      correctIndex: 2,
      explanation: 'يتكون القرآن الكريم من 114 سورة، تبدأ بسورة الفاتحة وتنتهي بسورة الناس.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'ما هي السورة التي تعدل ثلث القرآن في الأجر؟',
      options: ['سورة الفاتحة', 'سورة الإخلاص', 'سورة الكوثر', 'سورة الفلق'],
      correctIndex: 1,
      explanation: 'ثبت في الصحيحين عن النبي ﷺ أن «قُلْ هُوَ اللَّهُ أَحَدٌ» تعدل ثلث القرآن.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'في أي سورة وردت «آية الكرسي»؟',
      options: ['سورة آل عمران', 'سورة البقرة', 'سورة النساء', 'سورة المائدة'],
      correctIndex: 1,
      explanation: 'آية الكرسي هي الآية رقم 255 من سورة البقرة، وهي أعظم آية في كتاب الله.',
    ),
    _QuizQuestion(
      categoryId: 'quran',
      question: 'ما أول ما نزل من القرآن الكريم على النبي ﷺ؟',
      options: [
        'سورة الفاتحة',
        'أوائل سورة العلق',
        'أوائل سورة المدثر',
        'أوائل سورة المزمل',
      ],
      correctIndex: 1,
      explanation: 'أول ما نزل من الوحي هو صدر سورة العلق: «اقْرَأْ بِاسْمِ رَبِّكَ الَّذِي خَلَقَ» في غار حراء.',
    ),

    // ── السيرة النبوية (7 أسئلة) ──────────────────────────────
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'في أي عام وُلد النبي محمد ﷺ؟',
      options: ['عام الحزن', 'عام الفيل', 'عام الوفود', 'عام الفتح'],
      correctIndex: 1,
      explanation: 'وُلد النبي ﷺ في عام الفيل في شهر ربيع الأول بمكة المكرمة.',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'ما اسم الغار الذي كان يتعبد فيه النبي ﷺ قبل البعثة؟',
      options: ['غار ثور', 'غار حراء', 'غار أحد', 'غار بدر'],
      correctIndex: 1,
      explanation: 'كان النبي ﷺ يتحنث في غار حراء بجبل النور، وفيه نزل عليه جبريل بالوحي أول مرة.',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'في أي سنة هجرية وقعت غزوة بدر الكبرى؟',
      options: ['السنة الأولى', 'السنة الثانية', 'السنة الثالثة', 'السنة الخامسة'],
      correctIndex: 1,
      explanation: 'وقعت غزوة بدر الكبرى في السابع عشر من رمضان في السنة الثانية للهجرة.',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'ما أول مسجد بُني في الإسلام؟',
      options: [
        'المسجد النبوي',
        'مسجد قباء',
        'مسجد القبلتين',
        'مسجد الغمامة',
      ],
      correctIndex: 1,
      explanation: 'مسجد قباء هو أول مسجد أُسس على التقوى في الإسلام، بناه النبي ﷺ عند قدومه للمدينة.',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'من الذي رافق النبي ﷺ في رحلة الهجرة إلى المدينة؟',
      options: [
        'عمر بن الخطاب رضي الله عنه',
        'أبو بكر الصديق رضي الله عنه',
        'عثمان بن عفان رضي الله عنه',
        'علي بن أبي طالب رضي الله عنه',
      ],
      correctIndex: 1,
      explanation: 'رافقه أبو بكر الصديق رضي الله عنه، وهو المذكور في قوله تعالى: «ثَانِيَ اثْنَيْنِ إِذْ هُمَا فِي الْغَارِ».',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'في أي سنة هجرية كان فتح مكة المكرمة؟',
      options: ['السنة السادسة', 'السنة السابعة', 'السنة الثامنة', 'السنة التاسعة'],
      correctIndex: 2,
      explanation: 'فتح النبي ﷺ مكة في شهر رمضان من السنة الثامنة للهجرة وعفا عن أهلها.',
    ),
    _QuizQuestion(
      categoryId: 'seerah',
      question: 'من هي مرضعة النبي ﷺ من بني سعد؟',
      options: [
        'ثويبة الأسلمية',
        'حليمة السعدية',
        'أم أيمن',
        'الشفاء بنت عوف',
      ],
      correctIndex: 1,
      explanation: 'حليمة السعدية هي مرضعة النبي ﷺ التي نشأ في بادية بني سعد عندها.',
    ),

    // ── الصحابة (7 أسئلة) ────────────────────────────────────
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو الصحابي الملقب بـ «الفاروق»؟',
      options: [
        'أبو بكر الصديق',
        'عمر بن الخطاب',
        'عثمان بن عفان',
        'سعد بن أبي وقاص',
      ],
      correctIndex: 1,
      explanation: 'لُقِّب عمر بن الخطاب رضي الله عنه بالفاروق لأن الله فرّق به بين الحق والباطل.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو الصحابي الذي لُقِّب بـ «ذي النورين»؟',
      options: [
        'علي بن أبي طالب',
        'عثمان بن عفان',
        'الزبير بن العوام',
        'طلحة بن عبيد الله',
      ],
      correctIndex: 1,
      explanation: 'لُقِّب عثمان بن عفان رضي الله عنه بذي النورين لزواجه من ابنتي النبي ﷺ: رقية ثم أم كلثوم.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو أول مؤذن في الإسلام؟',
      options: [
        'عبد الله بن أم مكتوم',
        'بلال بن رباح',
        'أبو محذورة',
        'سعد القرظ',
      ],
      correctIndex: 1,
      explanation: 'بلال بن رباح رضي الله عنه هو أول مؤذن في الإسلام وأحد السابقين الأولين.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو الصحابي الملقب بـ «سيف الله المسلول»؟',
      options: [
        'حمزة بن عبد المطلب',
        'خالد بن الوليد',
        'عمرو بن العاص',
        'أبو عبيدة بن الجراح',
      ],
      correctIndex: 1,
      explanation: 'سمّى النبي ﷺ خالد بن الوليد رضي الله عنه «سيف الله المسلول» بعد بطولته في غزوة مؤتة.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو الصحابي الذي أشار على النبي ﷺ بحفر الخندق؟',
      options: [
        'سلمان الفارسي',
        'حذيفة بن اليمان',
        'أبو ذر الغفاري',
        'معاذ بن جبل',
      ],
      correctIndex: 0,
      explanation: 'أشار سلمان الفارسي رضي الله عنه بحفر الخندق في غزوة الأحزاب، وكانت خطة جديدة على العرب.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو الصحابي الملقب بـ «أمين هذه الأمة»؟',
      options: [
        'عبد الرحمن بن عوف',
        'أبو عبيدة بن الجراح',
        'سعيد بن زيد',
        'عبد الله بن مسعود',
      ],
      correctIndex: 1,
      explanation: 'قال النبي ﷺ: «لكل أمة أمين، وأمين هذه الأمة أبو عبيدة بن الجراح» رضي الله عنه.',
    ),
    _QuizQuestion(
      categoryId: 'companions',
      question: 'من هو أكثر الصحابة رواية للحديث النبوي الشريف؟',
      options: [
        'عبد الله بن عمر',
        'أنس بن مالك',
        'أبو هريرة',
        'جابر بن عبد الله',
      ],
      correctIndex: 2,
      explanation: 'أبو هريرة عبد الرحمن بن صخر الدوسي رضي الله عنه أكثر الصحابة رواية للحديث، لملازمته النبي ﷺ.',
    ),

    // ── الفقه والعبادات (7 أسئلة) ─────────────────────────────
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'كم عدد أركان الإسلام؟',
      options: ['أربعة أركان', 'خمسة أركان', 'ستة أركان', 'سبعة أركان'],
      correctIndex: 1,
      explanation: 'أركان الإسلام خمسة: الشهادتان، وإقام الصلاة، وإيتاء الزكاة، وصوم رمضان، وحج البيت لمن استطاع.',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'ما هو عدد ركعات الصلوات المفروضة في اليوم والليلة؟',
      options: ['15 ركعة', '17 ركعة', '19 ركعة', '20 ركعة'],
      correctIndex: 1,
      explanation: 'مجموع الركعات المفروضة 17 ركعة: الفجر 2، الظهر 4، العصر 4، المغرب 3، العشاء 4.',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'ما هي نسبة زكاة المال (النقود والذهب والفضة) إذا بلغت النصاب وحال عليها الحول؟',
      options: ['1%', '2.5%', '5%', '10%'],
      correctIndex: 1,
      explanation: 'القدر الواجب في زكاة النقود وعروض التجارة والذهب والفضة هو ربع العُشر، أي 2.5%.',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'ما حكم قراءة سورة الفاتحة في كل ركعة من الصلاة؟',
      options: [
        'سنة مؤكدة',
        'ركن من أركان الصلاة',
        'مستحب في الركعة الأولى فقط',
        'مباح',
      ],
      correctIndex: 1,
      explanation: 'قراءة الفاتحة ركن من أركان الصلاة عند جمهور العلماء لقوله ﷺ: «لا صلاة لمن لم يقرأ بفاتحة الكتاب».',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'متى يُسنّ صيام «الأيام البيض» من كل شهر هجري؟',
      options: [
        'أيام 1 و 2 و 3',
        'أيام 13 و 14 و 15',
        'أيام 27 و 28 و 29',
        'أيام 10 و 11 و 12',
      ],
      correctIndex: 1,
      explanation: 'الأيام البيض هي الثالث عشر والرابع عشر والخامس عشر من كل شهر قمري، وصيامها كصيام الدهر.',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'ما هو أعظم أركان الحج الذي قال فيه النبي ﷺ: «الحج عرفة»؟',
      options: [
        'طواف الإفاضة',
        'السعي بين الصفا والمروة',
        'الوقوف بعرفة',
        'رمي الجمرات',
      ],
      correctIndex: 2,
      explanation: 'الوقوف بعرفة يوم التاسع من ذي الحجة هو أعظم أركان الحج ولا يصح الحج بدونه.',
    ),
    _QuizQuestion(
      categoryId: 'fiqh',
      question: 'كم عدد فروض الوضوء المذكورة في آية المائدة؟',
      options: ['ثلاثة فروض', 'أربعة فروض', 'خمسة فروض', 'سبعة فروض'],
      correctIndex: 1,
      explanation: 'الفروض الأربعة في الآية هي: غسل الوجه، وغسل اليدين إلى المرفقين، ومسح الرأس، وغسل الرجلين إلى الكعبين.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  void _loadStats() {
    final raw = _storage.getString(_storageKey);
    if (raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        setState(() {
          _stats = _QuizStats.fromJson(decoded);
        });
      }
    } catch (_) {
      // تجاهل البيانات غير الصالحة
    }
  }

  Future<void> _saveStats(_QuizStats nextStats) async {
    setState(() => _stats = nextStats);
    await _storage.saveString(_storageKey, jsonEncode(nextStats.toJson()));
  }

  void _startCategory(_QuizCategory category) {
    final questions = _allQuestions
        .where((q) => q.categoryId == category.id)
        .toList()
      ..shuffle(math.Random());
    setState(() {
      _activeCategory = category;
      _sessionQuestions = questions;
      _currentIndex = 0;
      _selectedOption = null;
      _correctCount = 0;
      _earnedPoints = 0;
      _showResult = false;
    });
  }

  void _startMixedChallenge() {
    final mixed = List<_QuizQuestion>.from(_allQuestions)
      ..shuffle(math.Random());
    setState(() {
      _activeCategory = const _QuizCategory(
        id: 'mixed',
        title: 'تحدي شامل',
        subtitle: 'أسئلة متنوعة من جميع الأقسام',
        icon: Icons.bolt_rounded,
        accent: Color(0xFFD97706),
      );
      _sessionQuestions = mixed.take(8).toList();
      _currentIndex = 0;
      _selectedOption = null;
      _correctCount = 0;
      _earnedPoints = 0;
      _showResult = false;
    });
  }

  void _selectOption(int index) {
    if (_selectedOption != null) return;
    final question = _sessionQuestions[_currentIndex];
    final isCorrect = index == question.correctIndex;
    setState(() {
      _selectedOption = index;
      if (isCorrect) {
        _correctCount += 1;
        _earnedPoints += 20;
      }
    });
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < _sessionQuestions.length) {
      setState(() {
        _currentIndex += 1;
        _selectedOption = null;
      });
      return;
    }

    // إنهاء الجولة وحفظ النتيجة
    final total = _sessionQuestions.length;
    final bonus = _correctCount == total ? 30 : 0;
    final finalEarned = _earnedPoints + bonus;
    final percentage =
        total == 0 ? 0 : ((_correctCount / total) * 100).round();

    final catId = _activeCategory?.id ?? 'mixed';
    final updatedCatBest = Map<String, int>.from(_stats.categoryBest);
    final prevCatBest = updatedCatBest[catId] ?? 0;
    if (percentage > prevCatBest) {
      updatedCatBest[catId] = percentage;
    }

    final nextStats = _QuizStats(
      totalPoints: _stats.totalPoints + finalEarned,
      bestScore: math.max(_stats.bestScore, percentage),
      quizzesCompleted: _stats.quizzesCompleted + 1,
      categoryBest: updatedCatBest,
    );

    setState(() {
      _earnedPoints = finalEarned;
      _showResult = true;
    });
    await _saveStats(nextStats);
  }

  void _exitSession() {
    setState(() {
      _activeCategory = null;
      _sessionQuestions = const [];
      _currentIndex = 0;
      _selectedOption = null;
      _showResult = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _activeCategory == null
                ? 'مسابقات إسلامية'
                : _activeCategory!.title,
          ),
          centerTitle: true,
          leading: _activeCategory != null
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _exitSession,
                )
              : null,
        ),
        body: SafeArea(
          child: _activeCategory == null
              ? _buildHomeView(theme, colorScheme)
              : _showResult
                  ? _buildResultView(theme, colorScheme)
                  : _buildQuizView(theme, colorScheme),
        ),
      ),
    );
  }

  Widget _buildHomeView(ThemeData theme, ColorScheme colorScheme) {
    final isDark = theme.brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // بطاقة المستوى والنقاط
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [
                      colorScheme.primary.withValues(alpha: 0.35),
                      colorScheme.surfaceContainerHighest,
                    ]
                  : [
                      colorScheme.primary,
                      colorScheme.primary.withValues(alpha: 0.8),
                    ],
            ),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _stats.levelIcon,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'اختبر معلوماتك الإسلامية',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'المستوى: ${_stats.levelBadge}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _StatPill(
                    label: 'النقاط',
                    value: '${_stats.totalPoints}',
                    icon: Icons.stars_rounded,
                  ),
                  const SizedBox(width: 10),
                  _StatPill(
                    label: 'أفضل نتيجة',
                    value: '${_stats.bestScore}%',
                    icon: Icons.emoji_events_rounded,
                  ),
                  const SizedBox(width: 10),
                  _StatPill(
                    label: 'الجولات',
                    value: '${_stats.quizzesCompleted}',
                    icon: Icons.check_circle_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _stats.levelProgress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _stats.totalPoints >= 500
                    ? 'ما شاء الله! وصلت إلى أعلى مستوى (متقن)'
                    : 'الهدف القادم: ${_stats.nextLevelPoints} نقطة',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // زر التحدي الشامل
        FilledButton.tonalIcon(
          onPressed: _startMixedChallenge,
          icon: const Icon(Icons.bolt_rounded),
          label: const Text('تحدي شامل — 8 أسئلة متنوعة'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'اختر القسم',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        // شبكة الأقسام الأربعة
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _categories.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, index) {
            final cat = _categories[index];
            final count =
                _allQuestions.where((q) => q.categoryId == cat.id).length;
            final best = _stats.categoryBest[cat.id];

            return InkWell(
              onTap: () => _startCategory(cat),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: cat.accent.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cat.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(cat.icon, color: cat.accent, size: 24),
                        ),
                        if (best != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: cat.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$best%',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cat.accent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      cat.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      cat.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.quiz_outlined,
                          size: 14,
                          color: cat.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$count أسئلة',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cat.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildQuizView(ThemeData theme, ColorScheme colorScheme) {
    final question = _sessionQuestions[_currentIndex];
    final total = _sessionQuestions.length;
    final progress = (_currentIndex + 1) / total;
    final accent = _activeCategory?.accent ?? colorScheme.primary;
    final answered = _selectedOption != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // شريط التقدم
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'السؤال ${_currentIndex + 1} من $total',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '+$_earnedPoints نقطة',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
        ),
        const SizedBox(height: 20),

        // بطاقة السؤال
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: accent.withValues(alpha: 0.25),
            ),
          ),
          child: Text(
            question.question,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 18),

        // الخيارات
        ...List.generate(question.options.length, (i) {
          final isSelected = _selectedOption == i;
          final isCorrect = i == question.correctIndex;

          Color borderColor = colorScheme.outlineVariant;
          Color bgColor = colorScheme.surface;
          IconData? trailingIcon;
          Color? iconColor;

          if (answered) {
            if (isCorrect) {
              borderColor = const Color(0xFF16A34A);
              bgColor = const Color(0xFF16A34A).withValues(alpha: 0.12);
              trailingIcon = Icons.check_circle_rounded;
              iconColor = const Color(0xFF16A34A);
            } else if (isSelected) {
              borderColor = colorScheme.error;
              bgColor = colorScheme.error.withValues(alpha: 0.12);
              trailingIcon = Icons.cancel_rounded;
              iconColor = colorScheme.error;
            }
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: answered ? null : () => _selectOption(i),
              borderRadius: BorderRadius.circular(16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor, width: 1.4),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: accent.withValues(alpha: 0.14),
                      child: Text(
                        ['أ', 'ب', 'ج', 'د'][i],
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        question.options[i],
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (trailingIcon != null)
                      Icon(trailingIcon, color: iconColor, size: 22),
                  ],
                ),
              ),
            ),
          );
        }),

        // الشرح المختصر بعد الإجابة
        if (answered) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.secondary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: colorScheme.secondary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedOption == question.correctIndex
                            ? 'إجابة صحيحة! أحسنت'
                            : 'فائدة علمية',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        question.explanation,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _nextQuestion,
            icon: Icon(
              _currentIndex + 1 < total
                  ? Icons.arrow_forward_rounded
                  : Icons.emoji_events_rounded,
            ),
            label: Text(
              _currentIndex + 1 < total ? 'السؤال التالي' : 'عرض النتيجة',
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultView(ThemeData theme, ColorScheme colorScheme) {
    final total = _sessionQuestions.length;
    final percentage =
        total == 0 ? 0 : ((_correctCount / total) * 100).round();
    final isPerfect = _correctCount == total && total > 0;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPerfect
                    ? Icons.workspace_premium_rounded
                    : Icons.emoji_events_rounded,
                size: 56,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              isPerfect
                  ? 'ما شاء الله! درجة كاملة'
                  : percentage >= 70
                      ? 'أداء رائع ومميز!'
                      : 'بداية طيبة، استمر في التعلم!',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'أجبت بشكل صحيح على $_correctCount من $total أسئلة ($percentage%)',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _ResultMetric(
                    label: 'نقاط الجولة',
                    value: '+$_earnedPoints',
                  ),
                  _ResultMetric(
                    label: 'إجمالي النقاط',
                    value: '${_stats.totalPoints}',
                  ),
                  _ResultMetric(
                    label: 'مستواك الحالي',
                    value: _stats.levelBadge,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  if (_activeCategory?.id == 'mixed') {
                    _startMixedChallenge();
                  } else if (_activeCategory != null) {
                    _startCategory(_activeCategory!);
                  }
                },
                icon: const Icon(Icons.replay_rounded),
                label: const Text('إعادة اللعب'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _exitSession,
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('العودة إلى الأقسام'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _StatPill({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  final String label;
  final String value;

  const _ResultMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
