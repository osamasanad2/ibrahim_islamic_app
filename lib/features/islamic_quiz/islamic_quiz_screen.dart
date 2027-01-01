import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/storage/local_storage.dart';
import 'scholar_quiz_bank.dart';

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

  factory _QuizQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = (json['options'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    return _QuizQuestion(
      categoryId: (json['category'] ?? '').toString(),
      question: (json['q'] ?? '').toString(),
      options: rawOptions,
      correctIndex: (json['correct'] as num?)?.toInt() ?? 0,
      explanation: (json['explanation'] ?? '').toString(),
    );
  }
}

/// تقدم المستخدم المحفوظ للمستويات والنقاط
class _QuizProgress {
  final int totalPoints;
  final int quizzesCompleted;
  final int bestScore;

  /// مفتاح: `categoryId:levelIndex` (1-indexed) -> عدد النجوم (1..3)
  final Map<String, int> levelStars;

  /// مفتاح: `categoryId` -> أعلى مستوى مفتوح (يبدأ من 1)
  final Map<String, int> unlockedLevel;

  const _QuizProgress({
    this.totalPoints = 0,
    this.quizzesCompleted = 0,
    this.bestScore = 0,
    this.levelStars = const {},
    this.unlockedLevel = const {},
  });

  factory _QuizProgress.fromJson(Map<String, dynamic> json) {
    final stars = <String, int>{};
    final rawStars = json['levelStars'];
    if (rawStars is Map) {
      for (final entry in rawStars.entries) {
        stars[entry.key.toString()] = (entry.value as num?)?.toInt() ?? 0;
      }
    }

    final unlocked = <String, int>{};
    final rawUnlocked = json['unlockedLevel'];
    if (rawUnlocked is Map) {
      for (final entry in rawUnlocked.entries) {
        unlocked[entry.key.toString()] = (entry.value as num?)?.toInt() ?? 1;
      }
    }

    return _QuizProgress(
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
      quizzesCompleted: (json['quizzesCompleted'] as num?)?.toInt() ?? 0,
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      levelStars: stars,
      unlockedLevel: unlocked,
    );
  }

  Map<String, dynamic> toJson() => {
        'totalPoints': totalPoints,
        'quizzesCompleted': quizzesCompleted,
        'bestScore': bestScore,
        'levelStars': levelStars,
        'unlockedLevel': unlockedLevel,
      };

  int maxUnlockedFor(String categoryId) =>
      math.max(1, unlockedLevel[categoryId] ?? 1);

  int starsFor(String categoryId, int levelNumber) =>
      levelStars['$categoryId:$levelNumber'] ?? 0;

  int completedLevelsCount(String categoryId) {
    int count = 0;
    final prefix = '$categoryId:';
    for (final entry in levelStars.entries) {
      if (entry.key.startsWith(prefix) && entry.value > 0) {
        count++;
      }
    }
    return count;
  }

  int totalStarsFor(String categoryId) {
    int sum = 0;
    final prefix = '$categoryId:';
    for (final entry in levelStars.entries) {
      if (entry.key.startsWith(prefix)) {
        sum += entry.value;
      }
    }
    return sum;
  }

  String get rankBadge {
    if (totalPoints >= 3000) return 'عالم متقن';
    if (totalPoints >= 1500) return 'باحث متميز';
    if (totalPoints >= 600) return 'طالب علم';
    if (totalPoints >= 200) return 'مجتهد';
    return 'مبتدئ';
  }

  IconData get rankIcon {
    if (totalPoints >= 3000) return Icons.workspace_premium_rounded;
    if (totalPoints >= 1500) return Icons.auto_awesome_rounded;
    if (totalPoints >= 600) return Icons.school_rounded;
    if (totalPoints >= 200) return Icons.menu_book_rounded;
    return Icons.eco_rounded;
  }

  int get nextRankPoints {
    if (totalPoints >= 3000) return 3000;
    if (totalPoints >= 1500) return 3000;
    if (totalPoints >= 600) return 1500;
    if (totalPoints >= 200) return 600;
    return 200;
  }

  double get rankProgress {
    if (totalPoints >= 3000) return 1.0;
    if (totalPoints >= 1500) return (totalPoints - 1500) / 1500;
    if (totalPoints >= 600) return (totalPoints - 600) / 900;
    if (totalPoints >= 200) return (totalPoints - 200) / 400;
    return totalPoints / 200;
  }
}

/// خطأ محفوظ في مسودة الأخطاء لمراجعته وإعادة الاختبار عليه
class _QuizMistake {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String wrongAnswer;
  final String correctAnswer;
  final String explanation;
  final String category;

  const _QuizMistake({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.wrongAnswer,
    required this.correctAnswer,
    required this.explanation,
    required this.category,
  });

  factory _QuizMistake.fromJson(Map<String, dynamic> json) {
    final rawOptions = (json['options'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    return _QuizMistake(
      question: (json['question'] ?? '').toString(),
      options: rawOptions,
      correctIndex: (json['correctIndex'] as num?)?.toInt() ?? 0,
      wrongAnswer: (json['wrongAnswer'] ?? '').toString(),
      correctAnswer: (json['correctAnswer'] ?? '').toString(),
      explanation: (json['explanation'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'question': question,
        'options': options,
        'correctIndex': correctIndex,
        'wrongAnswer': wrongAnswer,
        'correctAnswer': correctAnswer,
        'explanation': explanation,
        'category': category,
      };

  _QuizQuestion toQuizQuestion() => _QuizQuestion(
        categoryId: category,
        question: question,
        options: options,
        correctIndex: correctIndex,
        explanation: explanation,
      );
}

enum _QuizStep { categories, levels, playing, mistakes }

/// شاشة المسابقات الإسلامية التفاعلية (1,050+ سؤال بنظام المستويات والأقسام)
class IslamicQuizScreen extends StatefulWidget {
  const IslamicQuizScreen({super.key});

  @override
  State<IslamicQuizScreen> createState() => _IslamicQuizScreenState();
}

class _IslamicQuizScreenState extends State<IslamicQuizScreen> {
  static const String _storageKey = 'islamic_quiz_levels_v2';
  static const String _mistakesStorageKey = 'quiz_mistakes_notebook';
  static const int _questionsPerLevel = 10;

  /// ذاكرة مؤقتة لبنك الأسئلة بعد فك الضغط
  static List<_QuizQuestion>? _cachedBank;

  final LocalStorage _storage = LocalStorage();

  bool _isLoading = true;
  String? _loadError;
  List<_QuizQuestion> _bank = const [];
  final Map<String, List<_QuizQuestion>> _byCategory = {};
  List<_QuizMistake> _mistakes = const [];

  _QuizProgress _progress = const _QuizProgress();

  // حالة التنقل بين الخطوات
  _QuizStep _step = _QuizStep.categories;
  _QuizCategory? _selectedCategory;
  int _activeLevelNumber = 1; // 1-indexed (0 = تحدي شامل، -1 = اختبار الأخطاء)

  // حالة جلسة اللعب الحالية
  List<_QuizQuestion> _sessionQuestions = const [];
  int _currentIndex = 0;
  int? _selectedOption;
  int _correctCount = 0;
  int _earnedPoints = 0;
  int _earnedStars = 0;
  bool _showResult = false;

  static const List<_QuizCategory> _categories = [
    _QuizCategory(
      id: 'scholars_hard',
      title: 'تحدي العلماء (صعب)',
      subtitle: 'أسئلة علمية دقيقة في علوم القرآن والحديث والفقه والسيرة والتاريخ',
      icon: Icons.psychology_alt_rounded,
      accent: Color(0xFFB91C1C),
    ),
    _QuizCategory(
      id: 'quran',
      title: 'القرآن الكريم',
      subtitle: 'السور والآيات وترتيب المصحف',
      icon: Icons.menu_book_rounded,
      accent: Color(0xFF1B8A5A),
    ),
    _QuizCategory(
      id: 'names_aqeedah',
      title: 'أسماء الله والعقيدة',
      subtitle: 'الأسماء الحسنى وأركان الإيمان',
      icon: Icons.auto_awesome_rounded,
      accent: Color(0xFFC8922A),
    ),
    _QuizCategory(
      id: 'hadith_fiqh',
      title: 'الحديث والفقه',
      subtitle: 'الأربعين النووية وفقه العبادات',
      icon: Icons.mosque_rounded,
      accent: Color(0xFF4F46E5),
    ),
    _QuizCategory(
      id: 'seerah_companions',
      title: 'السيرة والصحابة',
      subtitle: 'الغزوات وسير الصحابة والأعلام',
      icon: Icons.groups_rounded,
      accent: Color(0xFF0E7490),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadProgress();
    _loadMistakes();
    _loadQuestionBank();
  }

  void _loadProgress() {
    final raw = _storage.getString(_storageKey);
    if (raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _progress = _QuizProgress.fromJson(decoded);
      }
    } catch (_) {
      // تجاهل البيانات غير الصالحة
    }
  }

  Future<void> _saveProgress(_QuizProgress next) async {
    setState(() => _progress = next);
    await _storage.saveString(_storageKey, jsonEncode(next.toJson()));
  }

  void _loadMistakes() {
    final raw = _storage.getString(_mistakesStorageKey);
    if (raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _mistakes = decoded
            .whereType<Map<String, dynamic>>()
            .map(_QuizMistake.fromJson)
            .where((m) => m.question.isNotEmpty)
            .toList();
      }
    } catch (_) {
      // تجاهل البيانات غير الصالحة
    }
  }

  Future<void> _saveMistakes(List<_QuizMistake> next) async {
    setState(() => _mistakes = next);
    await _storage.saveString(
      _mistakesStorageKey,
      jsonEncode(next.map((m) => m.toJson()).toList()),
    );
  }

  String _categoryTitleFor(String categoryId) {
    for (final cat in _categories) {
      if (cat.id == categoryId) return cat.title;
    }
    return _selectedCategory?.title ?? 'عام';
  }

  Future<void> _recordMistake(_QuizQuestion question, int wrongIndex) async {
    if (wrongIndex < 0 || wrongIndex >= question.options.length) return;
    if (question.correctIndex < 0 ||
        question.correctIndex >= question.options.length) {
      return;
    }
    final normalizedQ = question.question.trim();
    final mistake = _QuizMistake(
      question: normalizedQ,
      options: List<String>.from(question.options),
      correctIndex: question.correctIndex,
      wrongAnswer: question.options[wrongIndex],
      correctAnswer: question.options[question.correctIndex],
      explanation: question.explanation,
      category: _categoryTitleFor(question.categoryId),
    );
    final updated = List<_QuizMistake>.from(_mistakes)
      ..removeWhere((m) => m.question.trim() == normalizedQ)
      ..insert(0, mistake);
    await _saveMistakes(updated);
  }

  Future<void> _removeMistake(String questionText) async {
    final normalized = questionText.trim();
    final updated = List<_QuizMistake>.from(_mistakes)
      ..removeWhere((m) => m.question.trim() == normalized);
    await _saveMistakes(updated);
  }

  Future<void> _loadQuestionBank() async {
    try {
      List<_QuizQuestion> loaded;
      if (_cachedBank != null && _cachedBank!.isNotEmpty) {
        loaded = _cachedBank!;
      } else {
        final byteData =
            await rootBundle.load('assets/quiz/islamic_quiz_bank.json.gz');
        final compressed = byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
        final jsonStr = utf8.decode(gzip.decode(compressed));
        final decoded = jsonDecode(jsonStr) as List<dynamic>;
        final assetQuestions = decoded
            .whereType<Map<String, dynamic>>()
            .map(_QuizQuestion.fromJson)
            .where((q) => q.options.length == 4 && q.question.isNotEmpty)
            .toList();
        final scholarQuestions = scholarHardQuizBank
            .map(
              (s) => _QuizQuestion(
                categoryId: 'scholars_hard',
                question: s.question,
                options: s.options,
                correctIndex: s.correctIndex,
                explanation: '${s.topic}: ${s.explanation}',
              ),
            )
            .toList();
        loaded = [...scholarQuestions, ...assetQuestions];
        _cachedBank = loaded;
      }

      final grouped = <String, List<_QuizQuestion>>{};
      for (final q in loaded) {
        grouped.putIfAbsent(q.categoryId, () => []).add(q);
      }

      if (!mounted) return;
      setState(() {
        _bank = loaded;
        _byCategory
          ..clear()
          ..addAll(grouped);
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'تعذر تحميل بنك الأسئلة. حاول مرة أخرى.';
      });
    }
  }

  int _levelCountFor(String categoryId) {
    final total = _byCategory[categoryId]?.length ?? 0;
    if (total == 0) return 0;
    return (total / _questionsPerLevel).ceil();
  }

  List<_QuizQuestion> _questionsForLevel(String categoryId, int levelNumber) {
    final list = _byCategory[categoryId] ?? const [];
    final start = (levelNumber - 1) * _questionsPerLevel;
    if (start >= list.length) return const [];
    final end = math.min(start + _questionsPerLevel, list.length);
    return list.sublist(start, end);
  }

  void _openCategoryLevels(_QuizCategory category) {
    setState(() {
      _selectedCategory = category;
      _step = _QuizStep.levels;
      _showResult = false;
    });
  }

  void _startLevel(_QuizCategory category, int levelNumber) {
    final questions = _questionsForLevel(category.id, levelNumber);
    if (questions.isEmpty) return;
    setState(() {
      _selectedCategory = category;
      _activeLevelNumber = levelNumber;
      _sessionQuestions = questions;
      _currentIndex = 0;
      _selectedOption = null;
      _correctCount = 0;
      _earnedPoints = 0;
      _earnedStars = 0;
      _showResult = false;
      _step = _QuizStep.playing;
    });
  }

  void _startMixedChallenge() {
    if (_bank.isEmpty) return;
    final mixed = List<_QuizQuestion>.from(_bank)..shuffle(math.Random());
    setState(() {
      _selectedCategory = const _QuizCategory(
        id: 'mixed',
        title: 'تحدي شامل',
        subtitle: '10 أسئلة عشوائية من جميع الأقسام',
        icon: Icons.bolt_rounded,
        accent: Color(0xFFD97706),
      );
      _activeLevelNumber = 0;
      _sessionQuestions = mixed.take(_questionsPerLevel).toList();
      _currentIndex = 0;
      _selectedOption = null;
      _correctCount = 0;
      _earnedPoints = 0;
      _earnedStars = 0;
      _showResult = false;
      _step = _QuizStep.playing;
    });
  }

  void _openMistakesNotebook() {
    setState(() {
      _step = _QuizStep.mistakes;
      _showResult = false;
    });
  }

  void _startMistakesQuiz() {
    final quizQuestions = _mistakes
        .where((m) => m.options.length == 4)
        .map((m) => m.toQuizQuestion())
        .toList();
    if (quizQuestions.isEmpty) return;
    quizQuestions.shuffle(math.Random());
    setState(() {
      _selectedCategory = const _QuizCategory(
        id: 'mistakes_review',
        title: 'اختبار مسودة الأخطاء',
        subtitle: 'أعد اختبار الأسئلة التي أخطأت فيها سابقاً',
        icon: Icons.edit_note_rounded,
        accent: Color(0xFFDC2626),
      );
      _activeLevelNumber = -1;
      _sessionQuestions = quizQuestions;
      _currentIndex = 0;
      _selectedOption = null;
      _correctCount = 0;
      _earnedPoints = 0;
      _earnedStars = 0;
      _showResult = false;
      _step = _QuizStep.playing;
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
    if (!isCorrect) {
      _recordMistake(question, index);
    }
  }

  int _starsFromPercentage(int percentage) {
    if (percentage >= 90) return 3;
    if (percentage >= 75) return 2;
    if (percentage >= 60) return 1;
    return 0;
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < _sessionQuestions.length) {
      setState(() {
        _currentIndex += 1;
        _selectedOption = null;
      });
      return;
    }

    final total = _sessionQuestions.length;
    final percentage =
        total == 0 ? 0 : ((_correctCount / total) * 100).round();
    final stars = _starsFromPercentage(percentage);
    final bonus = _correctCount == total ? 30 : 0;
    final finalEarned = _earnedPoints + bonus;

    final updatedStars = Map<String, int>.from(_progress.levelStars);
    final updatedUnlocked = Map<String, int>.from(_progress.unlockedLevel);

    final cat = _selectedCategory;
    if (cat != null && _activeLevelNumber > 0) {
      final key = '${cat.id}:$_activeLevelNumber';
      final prevStars = updatedStars[key] ?? 0;
      if (stars > prevStars) {
        updatedStars[key] = stars;
      }
      if (percentage >= 60) {
        final totalLevels = _levelCountFor(cat.id);
        final nextLevel = math.min(_activeLevelNumber + 1, totalLevels);
        final prevUnlocked = updatedUnlocked[cat.id] ?? 1;
        if (nextLevel > prevUnlocked) {
          updatedUnlocked[cat.id] = nextLevel;
        }
      }
    }

    final nextProgress = _QuizProgress(
      totalPoints: _progress.totalPoints + finalEarned,
      quizzesCompleted: _progress.quizzesCompleted + 1,
      bestScore: math.max(_progress.bestScore, percentage),
      levelStars: updatedStars,
      unlockedLevel: updatedUnlocked,
    );

    setState(() {
      _earnedPoints = finalEarned;
      _earnedStars = stars;
      _showResult = true;
    });
    await _saveProgress(nextProgress);
  }

  void _handleBack() {
    if (_step == _QuizStep.playing) {
      if (_activeLevelNumber == -1) {
        setState(() {
          _step = _QuizStep.mistakes;
          _selectedCategory = null;
          _showResult = false;
        });
      } else if (_activeLevelNumber == 0) {
        setState(() {
          _step = _QuizStep.categories;
          _selectedCategory = null;
          _showResult = false;
        });
      } else {
        setState(() {
          _step = _QuizStep.levels;
          _showResult = false;
        });
      }
    } else if (_step == _QuizStep.levels || _step == _QuizStep.mistakes) {
      setState(() {
        _step = _QuizStep.categories;
        _selectedCategory = null;
      });
    }
  }

  String _appBarTitle() {
    switch (_step) {
      case _QuizStep.categories:
        return 'مسابقات إسلامية';
      case _QuizStep.levels:
        return _selectedCategory?.title ?? 'المستويات';
      case _QuizStep.mistakes:
        return 'مسودة الأخطاء (${_mistakes.length})';
      case _QuizStep.playing:
        if (_activeLevelNumber == -1) {
          return 'اختبار مسودة الأخطاء';
        }
        if (_activeLevelNumber == 0) {
          return 'تحدي شامل';
        }
        return '${_selectedCategory?.title ?? ''} • المستوى $_activeLevelNumber';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_appBarTitle()),
          centerTitle: true,
          leading: _step != _QuizStep.categories
              ? IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _handleBack,
                )
              : null,
        ),
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
                  ? _buildErrorView(theme, colorScheme)
                  : _buildStepBody(theme, colorScheme),
        ),
      ),
    );
  }

  Widget _buildErrorView(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 52, color: colorScheme.error),
            const SizedBox(height: 12),
            Text(
              _loadError ?? '',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _loadError = null;
                });
                _loadQuestionBank();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody(ThemeData theme, ColorScheme colorScheme) {
    switch (_step) {
      case _QuizStep.categories:
        return _buildCategoriesStep(theme, colorScheme);
      case _QuizStep.levels:
        return _buildLevelsStep(theme, colorScheme);
      case _QuizStep.mistakes:
        return _buildMistakesStep(theme, colorScheme);
      case _QuizStep.playing:
        return _showResult
            ? _buildResultView(theme, colorScheme)
            : _buildQuizView(theme, colorScheme);
    }
  }

  // ── Step 1: الأقسام ──────────────────────────────────────────
  Widget _buildCategoriesStep(ThemeData theme, ColorScheme colorScheme) {
    final isDark = theme.brightness == Brightness.dark;
    final totalQuestions = _bank.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // بطاقة المستوى والنقاط وعدد الأسئلة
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
                      _progress.rankIcon,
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
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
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
                                'الرتبة: ${_progress.rankBadge}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '$totalQuestions سؤال موثّق',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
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
                    value: '${_progress.totalPoints}',
                    icon: Icons.stars_rounded,
                  ),
                  const SizedBox(width: 10),
                  _StatPill(
                    label: 'أفضل نتيجة',
                    value: '${_progress.bestScore}%',
                    icon: Icons.emoji_events_rounded,
                  ),
                  const SizedBox(width: 10),
                  _StatPill(
                    label: 'الجولات',
                    value: '${_progress.quizzesCompleted}',
                    icon: Icons.check_circle_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress.rankProgress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _progress.totalPoints >= 3000
                    ? 'ما شاء الله! وصلت إلى أعلى رتبة (عالم متقن)'
                    : 'الهدف القادم: ${_progress.nextRankPoints} نقطة',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // زر التحدي الشامل
        FilledButton.tonalIcon(
          onPressed: _startMixedChallenge,
          icon: const Icon(Icons.bolt_rounded),
          label: const Text('تحدي شامل — 10 أسئلة عشوائية من كل الأقسام'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // زر مسودة الأخطاء
        OutlinedButton.icon(
          onPressed: _openMistakesNotebook,
          icon: Icon(
            Icons.edit_note_rounded,
            color: _mistakes.isNotEmpty
                ? colorScheme.error
                : colorScheme.primary,
          ),
          label: Text(
            'مسودة الأخطاء (${_mistakes.length})',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _mistakes.isNotEmpty
                  ? colorScheme.error
                  : colorScheme.onSurface,
            ),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            side: BorderSide(
              color: _mistakes.isNotEmpty
                  ? colorScheme.error.withValues(alpha: 0.6)
                  : colorScheme.outlineVariant,
            ),
            backgroundColor: _mistakes.isNotEmpty
                ? colorScheme.error.withValues(alpha: 0.08)
                : colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        const SizedBox(height: 20),

        Text(
          'الأقسام والمستويات',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        // بطاقات الأقسام
        ..._categories.map((cat) {
          final qCount = _byCategory[cat.id]?.length ?? 0;
          final totalLevels = _levelCountFor(cat.id);
          final completedLevels = _progress.completedLevelsCount(cat.id);
          final earnedStars = _progress.totalStarsFor(cat.id);
          final maxStars = totalLevels * 3;
          final ratio =
              totalLevels == 0 ? 0.0 : completedLevels / totalLevels;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () => _openCategoryLevels(cat),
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
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cat.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(cat.icon, color: cat.accent, size: 26),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cat.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                cat.subtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_left_rounded,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$qCount سؤال • $totalLevels مستوى',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: cat.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$completedLevels/$totalLevels مكتمل',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 2),
                            Text(
                              '$earnedStars/$maxStars',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: cat.accent.withValues(alpha: 0.12),
                        valueColor: AlwaysStoppedAnimation<Color>(cat.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  // ── مسودة الأخطاء ────────────────────────────────────────────
  Widget _buildMistakesStep(ThemeData theme, ColorScheme colorScheme) {
    if (_mistakes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  size: 52,
                  color: Color(0xFF16A34A),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'مسودة الأخطاء فارغة!',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'أي سؤال تخطئ فيه أثناء المسابقات سيُحفظ هنا تلقائياً لمراجعته وإعادة الاختبار عليه حتى تتقنه.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    const correctGreen = Color(0xFF16A34A);

    return Column(
      children: [
        // شريط علوي لإعادة اختبار الأخطاء
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: colorScheme.error.withValues(alpha: 0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    color: colorScheme.error,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'لديك ${_mistakes.length} سؤال للمراجعة والإتقان',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _startMistakesQuiz,
                icon: const Icon(Icons.replay_circle_filled_rounded),
                label: const Text('أعد اختبار أخطائي'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),

        // قائمة الأخطاء المحفوظة
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            itemCount: _mistakes.length,
            itemBuilder: (context, index) {
              final mistake = _mistakes[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // القسم + زر الإتقان والحذف
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer
                                .withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            mistake.category,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: () => _removeMistake(mistake.question),
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('تم الإتقان / حذف'),
                          style: TextButton.styleFrom(
                            foregroundColor: correctGreen,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // نص السؤال
                    Text(
                      mistake.question,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // إجابة المستخدم الخاطئة بالأحمر
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorScheme.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.cancel_rounded,
                            color: colorScheme.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'إجابتك: ${mistake.wrongAnswer}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // الإجابة الصحيحة + الشرح بالأخضر
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: correctGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: correctGreen.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                color: correctGreen,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'الصحيح: ${mistake.correctAnswer}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: correctGreen,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (mistake.explanation.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              mistake.explanation,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurface
                                    .withValues(alpha: 0.85),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── Step 2: مستويات القسم ────────────────────────────────────
  Widget _buildLevelsStep(ThemeData theme, ColorScheme colorScheme) {
    final cat = _selectedCategory!;
    final totalLevels = _levelCountFor(cat.id);
    final maxUnlocked = _progress.maxUnlockedFor(cat.id);
    final completed = _progress.completedLevelsCount(cat.id);

    return Column(
      children: [
        // شريط ملخص القسم
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cat.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cat.accent.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(cat.icon, color: cat.accent, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$completed من $totalLevels مستوى مكتمل',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'حقق 60% فأكثر في كل مستوى لفتح المستوى التالي',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // شبكة المستويات
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: totalLevels,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.95,
            ),
            itemBuilder: (context, index) {
              final levelNum = index + 1;
              final isUnlocked = levelNum <= maxUnlocked;
              final stars = _progress.starsFor(cat.id, levelNum);

              return InkWell(
                onTap: isUnlocked
                    ? () => _startLevel(cat, levelNum)
                    : () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'أكمل المستوى ${levelNum - 1} بنسبة 60% على الأقل لفتح هذا المستوى',
                            ),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? colorScheme.surfaceContainerLow
                        : colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isUnlocked
                          ? (stars > 0
                              ? cat.accent
                              : cat.accent.withValues(alpha: 0.35))
                          : colorScheme.outlineVariant.withValues(alpha: 0.4),
                      width: stars > 0 ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!isUnlocked)
                        Icon(
                          Icons.lock_rounded,
                          size: 24,
                          color: colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.6),
                        )
                      else
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: cat.accent.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$levelNum',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: cat.accent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        'المستوى $levelNum',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isUnlocked
                              ? colorScheme.onSurface
                              : colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (starIdx) {
                          final filled = starIdx < stars;
                          return Icon(
                            filled
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            size: 16,
                            color: filled
                                ? const Color(0xFFF59E0B)
                                : colorScheme.onSurfaceVariant
                                    .withValues(alpha: 0.35),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ── Step 3: اللعب ────────────────────────────────────────────
  Widget _buildQuizView(ThemeData theme, ColorScheme colorScheme) {
    final question = _sessionQuestions[_currentIndex];
    final total = _sessionQuestions.length;
    final progress = (_currentIndex + 1) / total;
    final accent = _selectedCategory?.accent ?? colorScheme.primary;
    final answered = _selectedOption != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
              minHeight: 7,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 16),

          Expanded(
            child: ListView(
              children: [
                // بطاقة السؤال
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    question.question,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      height: 1.6,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // الخيارات
                ...List.generate(question.options.length, (i) {
                  final isSelected = _selectedOption == i;
                  final isCorrect = i == question.correctIndex;

                  Color borderColor =
                      colorScheme.outlineVariant.withValues(alpha: 0.6);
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
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor, width: 1.5),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                question.options[i],
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: isSelected ||
                                          (answered && isCorrect)
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            if (trailingIcon != null) ...[
                              const SizedBox(width: 8),
                              Icon(trailingIcon, color: iconColor, size: 22),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),

                // الشرح الفوري
                if (answered) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lightbulb_rounded,
                          color: colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            question.explanation,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (answered) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _nextQuestion,
              icon: Icon(
                _currentIndex + 1 < total
                    ? Icons.arrow_back_rounded
                    : Icons.emoji_events_rounded,
              ),
              label: Text(
                _currentIndex + 1 < total ? 'السؤال التالي' : 'عرض النتيجة',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── شاشة نتيجة المستوى ───────────────────────────────────────
  Widget _buildResultView(ThemeData theme, ColorScheme colorScheme) {
    final total = _sessionQuestions.length;
    final percentage =
        total == 0 ? 0 : ((_correctCount / total) * 100).round();
    final passed = percentage >= 60;
    final cat = _selectedCategory;
    final totalLevels =
        (cat != null && _activeLevelNumber > 0) ? _levelCountFor(cat.id) : 0;
    final hasNextLevel =
        passed && _activeLevelNumber > 0 && _activeLevelNumber < totalLevels;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: (passed ? const Color(0xFF16A34A) : colorScheme.error)
                    .withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                passed
                    ? Icons.emoji_events_rounded
                    : Icons.refresh_rounded,
                size: 56,
                color: passed ? const Color(0xFF16A34A) : colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              passed ? 'أحسنت! اجتزت المستوى بنجاح' : 'حاول مرة أخرى',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),

            // النجوم المكتسبة
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                final filled = i < _earnedStars;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    filled ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 40,
                    color: filled
                        ? const Color(0xFFF59E0B)
                        : colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _ResultStat(
                    label: 'الإجابات الصحيحة',
                    value: '$_correctCount / $total',
                  ),
                  _ResultStat(
                    label: 'النسبة',
                    value: '$percentage%',
                  ),
                  _ResultStat(
                    label: 'النقاط',
                    value: '+$_earnedPoints',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            if (hasNextLevel && cat != null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _startLevel(cat, _activeLevelNumber + 1),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: Text('المستوى التالي (${_activeLevelNumber + 1})'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () {
                  if (_activeLevelNumber == -1) {
                    _startMistakesQuiz();
                  } else if (_activeLevelNumber == 0) {
                    _startMixedChallenge();
                  } else if (cat != null) {
                    _startLevel(cat, _activeLevelNumber);
                  }
                },
                icon: const Icon(Icons.replay_rounded),
                label: const Text('إعادة المحاولة'),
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
                onPressed: _handleBack,
                icon: const Icon(Icons.grid_view_rounded),
                label: Text(
                  _activeLevelNumber == -1
                      ? 'العودة لمسودة الأخطاء'
                      : _activeLevelNumber == 0
                          ? 'العودة للأقسام'
                          : 'العودة لقائمة المستويات',
                ),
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
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  final String label;
  final String value;

  const _ResultStat({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
