import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mushaf_text/mushaf_text.dart';

import '../../core/constants/app_colors.dart';
import '../../core/storage/local_storage.dart';

/// تقييم مراجعة مقطع الحفظ وفق أسلوب التكرار المتباعد (SM-2)
enum HifzRating {
  mastered,
  good,
  needsReview,
}

/// نموذج مقطع حفظ قرآني مع بيانات التكرار المتباعد
class HifzEntry {
  static const List<int> intervals = [1, 3, 7, 14, 30];

  final String id;
  final int surahNumber;
  final String surahName;
  final int fromAyah;
  final int toAyah;
  final int intervalDays;
  final String nextReviewIso;
  final int reviewCount;
  final int masteryLevel;

  const HifzEntry({
    required this.id,
    required this.surahNumber,
    required this.surahName,
    required this.fromAyah,
    required this.toAyah,
    required this.intervalDays,
    required this.nextReviewIso,
    required this.reviewCount,
    required this.masteryLevel,
  });

  DateTime get nextReviewDate =>
      DateTime.tryParse(nextReviewIso) ?? DateTime.now();

  /// هل المقطع مستحق للمراجعة اليوم أو متأخر عن موعده
  bool get isDueToday {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return !nextReviewDate.isAfter(todayEnd);
  }

  /// عدد الأيام المتبقية حتى المراجعة القادمة (0 = اليوم، سالب = متأخر)
  int get daysUntilReview {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final reviewDay = DateTime(
      nextReviewDate.year,
      nextReviewDate.month,
      nextReviewDate.day,
    );
    return reviewDay.difference(today).inDays;
  }

  HifzEntry applyRating(HifzRating rating) {
    final currentIdx = intervals.indexOf(intervalDays);
    final safeIdx = currentIdx < 0 ? 0 : currentIdx;

    late final int nextInterval;
    late final int nextMastery;

    switch (rating) {
      case HifzRating.mastered:
        final nextIdx =
            (safeIdx + 1).clamp(0, intervals.length - 1);
        nextInterval = intervals[nextIdx];
        nextMastery = (masteryLevel + 20).clamp(0, 100);
        break;
      case HifzRating.good:
        // إذا كان في اليوم الأول ينتقل إلى 3 أيام، وإلا يحافظ على الفاصل الحالي
        nextInterval = intervalDays <= 1 ? intervals[1] : intervalDays;
        nextMastery = (masteryLevel + 10).clamp(0, 100);
        break;
      case HifzRating.needsReview:
        nextInterval = intervals.first;
        nextMastery = (masteryLevel - 15).clamp(0, 100);
        break;
    }

    final now = DateTime.now();
    final nextDate = DateTime(now.year, now.month, now.day)
        .add(Duration(days: nextInterval));

    return HifzEntry(
      id: id,
      surahNumber: surahNumber,
      surahName: surahName,
      fromAyah: fromAyah,
      toAyah: toAyah,
      intervalDays: nextInterval,
      nextReviewIso: nextDate.toIso8601String(),
      reviewCount: reviewCount + 1,
      masteryLevel: nextMastery,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'surahNumber': surahNumber,
        'surahName': surahName,
        'fromAyah': fromAyah,
        'toAyah': toAyah,
        'intervalDays': intervalDays,
        'nextReviewIso': nextReviewIso,
        'reviewCount': reviewCount,
        'masteryLevel': masteryLevel,
      };

  factory HifzEntry.fromJson(Map<String, dynamic> json) {
    return HifzEntry(
      id: json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      surahNumber: (json['surahNumber'] as num?)?.toInt() ?? 1,
      surahName: json['surahName']?.toString() ?? 'الفاتحة',
      fromAyah: (json['fromAyah'] as num?)?.toInt() ?? 1,
      toAyah: (json['toAyah'] as num?)?.toInt() ?? 1,
      intervalDays: (json['intervalDays'] as num?)?.toInt() ?? 1,
      nextReviewIso:
          json['nextReviewIso']?.toString() ?? DateTime.now().toIso8601String(),
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      masteryLevel: ((json['masteryLevel'] as num?)?.toInt() ?? 0).clamp(0, 100),
    );
  }
}

/// شاشة المُحفّظ الذكي بالتكرار المتباعد
class HifzCoachScreen extends StatefulWidget {
  const HifzCoachScreen({super.key});

  @override
  State<HifzCoachScreen> createState() => _HifzCoachScreenState();
}

class _HifzCoachScreenState extends State<HifzCoachScreen> {
  static const String _storageKey = 'hifz_coach_entries';

  final LocalStorage _storage = LocalStorage();
  List<HifzEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  void _loadEntries() {
    final raw = _storage.getString(_storageKey);
    if (raw.isEmpty) {
      setState(() => _entries = []);
      return;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final loaded = decoded
            .whereType<Map<String, dynamic>>()
            .map(HifzEntry.fromJson)
            .toList();
        loaded.sort((a, b) => a.nextReviewDate.compareTo(b.nextReviewDate));
        setState(() => _entries = loaded);
      }
    } catch (_) {
      setState(() => _entries = []);
    }
  }

  Future<void> _saveEntries() async {
    final encoded = jsonEncode(_entries.map((e) => e.toJson()).toList());
    await _storage.saveString(_storageKey, encoded);
  }

  Future<void> _rateEntry(HifzEntry entry, HifzRating rating) async {
    final updated = entry.applyRating(rating);
    setState(() {
      final idx = _entries.indexWhere((e) => e.id == entry.id);
      if (idx >= 0) {
        _entries[idx] = updated;
        _entries.sort((a, b) => a.nextReviewDate.compareTo(b.nextReviewDate));
      }
    });
    await _saveEntries();

    if (!mounted) return;
    final String msg;
    switch (rating) {
      case HifzRating.mastered:
        msg = 'ممتاز! المراجعة القادمة بعد ${updated.intervalDays} أيام';
        break;
      case HifzRating.good:
        msg = 'أحسنت! المراجعة القادمة بعد ${updated.intervalDays} أيام';
        break;
      case HifzRating.needsReview:
        msg = 'تمت جدولة المراجعة غداً لتثبيت الحفظ';
        break;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(fontFamily: 'Amiri', fontSize: 15),
        ),
        backgroundColor: AppColors.navyLight,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _deleteEntry(HifzEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.Dark.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.3)),
          ),
          title: const Text(
            'حذف مقطع الحفظ',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.goldLight,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'هل تريد حذف سورة ${entry.surahName} (الآيات ${entry.fromAyah} - ${entry.toAyah}) من قائمة الحفظ؟',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.Dark.textPrimary,
              fontSize: 16,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  color: AppColors.Dark.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.Dark.error,
                foregroundColor: AppColors.white,
              ),
              child: const Text(
                'حذف',
                style: TextStyle(fontFamily: 'Amiri'),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _entries.removeWhere((e) => e.id == entry.id);
    });
    await _saveEntries();
  }

  Future<void> _showAddEntryDialog() async {
    Surah selectedSurah = Quran.surahs.first;
    final fromController = TextEditingController(text: '1');
    final toController =
        TextEditingController(text: selectedSurah.ayahCount.toString());
    String? errorText;

    final newEntry = await showDialog<HifzEntry>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: AppColors.Dark.surfaceCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: AppColors.gold.withValues(alpha: 0.35),
                  ),
                ),
                title: const Row(
                  children: [
                    Icon(Icons.auto_stories, color: AppColors.gold, size: 22),
                    SizedBox(width: 8),
                    Text(
                      'إضافة مقطع جديد للحفظ',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.goldLight,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'اختر السورة',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          color: AppColors.Dark.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.navy,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.35),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<Surah>(
                            value: selectedSurah,
                            isExpanded: true,
                            dropdownColor: AppColors.navyLight,
                            iconEnabledColor: AppColors.gold,
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              color: AppColors.white,
                              fontSize: 16,
                            ),
                            items: Quran.surahs.map((surah) {
                              return DropdownMenuItem<Surah>(
                                value: surah,
                                child: Text(
                                  '${surah.number}. سورة ${surah.nameArabic} (${surah.ayahCount} آية)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (surah) {
                              if (surah == null) return;
                              setDialogState(() {
                                selectedSurah = surah;
                                fromController.text = '1';
                                toController.text =
                                    surah.ayahCount.clamp(1, 10).toString();
                                errorText = null;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _AyahNumberField(
                              label: 'من آية',
                              controller: fromController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AyahNumberField(
                              label: 'إلى آية',
                              controller: toController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'عدد آيات سورة ${selectedSurah.nameArabic}: ${selectedSurah.ayahCount}',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          color: AppColors.Dark.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                      if (errorText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          errorText!,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            color: AppColors.Dark.error,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: Text(
                      'إلغاء',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.Dark.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      final from = int.tryParse(fromController.text.trim());
                      final to = int.tryParse(toController.text.trim());
                      if (from == null ||
                          to == null ||
                          from < 1 ||
                          to > selectedSurah.ayahCount ||
                          from > to) {
                        setDialogState(() {
                          errorText =
                              'أدخل أرقام آيات صحيحة بين 1 و ${selectedSurah.ayahCount}';
                        });
                        return;
                      }

                      final now = DateTime.now();
                      final entry = HifzEntry(
                        id: now.microsecondsSinceEpoch.toString(),
                        surahNumber: selectedSurah.number,
                        surahName: selectedSurah.nameArabic,
                        fromAyah: from,
                        toAyah: to,
                        intervalDays: HifzEntry.intervals.first,
                        nextReviewIso:
                            DateTime(now.year, now.month, now.day)
                                .toIso8601String(),
                        reviewCount: 0,
                        masteryLevel: 0,
                      );
                      Navigator.of(ctx).pop(entry);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.navy,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'حفظ المقطع',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    fromController.dispose();
    toController.dispose();

    if (newEntry != null) {
      setState(() {
        _entries.add(newEntry);
        _entries.sort((a, b) => a.nextReviewDate.compareTo(b.nextReviewDate));
      });
      await _saveEntries();
    }
  }

  List<HifzEntry> get _dueEntries =>
      _entries.where((e) => e.isDueToday).toList();

  double get _averageMastery {
    if (_entries.isEmpty) return 0;
    final sum = _entries.fold<int>(0, (acc, e) => acc + e.masteryLevel);
    return sum / _entries.length;
  }

  String _formatReviewBadge(HifzEntry entry) {
    final days = entry.daysUntilReview;
    if (days < 0) return 'متأخر ${days.abs()} يوم';
    if (days == 0) return 'مراجعة اليوم';
    if (days == 1) return 'غداً';
    if (days == 2) return 'بعد يومين';
    if (days <= 10) return 'بعد $days أيام';
    final d = entry.nextReviewDate;
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  Color _badgeColor(HifzEntry entry) {
    final days = entry.daysUntilReview;
    if (days <= 0) return AppColors.gold;
    if (days <= 3) return AppColors.Dark.info;
    return AppColors.Dark.secondaryLight;
  }

  @override
  Widget build(BuildContext context) {
    final dueList = _dueEntries;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.Dark.background,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          foregroundColor: AppColors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'المُحفّظ الذكي',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.goldLight,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'اختبار التسميع',
              icon: const Icon(Icons.mic_rounded, color: AppColors.gold),
              onPressed: () => context.push('/quran-recitation'),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _showAddEntryDialog,
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.navy,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'إضافة مقطع جديد للحفظ',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _buildStatsHeader(dueList.length),
            const SizedBox(height: 24),
            _buildSectionTitle(
              icon: Icons.today_rounded,
              title: 'مراجعة اليوم',
              count: dueList.length,
            ),
            const SizedBox(height: 12),
            if (dueList.isEmpty)
              _buildDueEmptyCard()
            else
              ...dueList.map(_buildDueCard),
            const SizedBox(height: 24),
            _buildSectionTitle(
              icon: Icons.menu_book_rounded,
              title: 'جميع المحفوظات',
              count: _entries.length,
            ),
            const SizedBox(height: 12),
            if (_entries.isEmpty)
              _buildAllEmptyCard()
            else
              ..._entries.map(_buildAllEntryCard),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsHeader(int dueCount) {
    final avgMastery = _averageMastery.round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navy, AppColors.navyLight],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: AppColors.Dark.shadow,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.psychology_rounded, color: AppColors.gold, size: 22),
              SizedBox(width: 8),
              Text(
                'نظام التكرار المتباعد للحفظ',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.goldLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'المحفوظات',
                  value: '${_entries.length}',
                  icon: Icons.bookmark_added_rounded,
                  accent: AppColors.goldLight,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'مراجعة اليوم',
                  value: '$dueCount',
                  icon: Icons.notifications_active_rounded,
                  accent: dueCount > 0
                      ? AppColors.Dark.warning
                      : AppColors.Dark.secondaryLight,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'متوسط الإتقان',
                  value: '$avgMastery%',
                  icon: Icons.workspace_premium_rounded,
                  accent: AppColors.Dark.secondaryLight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle({
    required IconData icon,
    required String title,
    required int count,
  }) {
    return Row(
      children: [
        Icon(icon, color: AppColors.gold, size: 22),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Amiri',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.white,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.goldMuted,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
          ),
          child: Text(
            '$count',
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.goldLight,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDueEmptyCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.Dark.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.Dark.secondaryMuted,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.Dark.secondaryLight,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              _entries.isEmpty
                  ? 'ابدأ بإضافة أول مقطع قرآني لحفظه ومراجعته بانتظام.'
                  : 'أحسنت! أتممت جميع مراجعات اليوم المستحقة.',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 16,
                color: AppColors.Dark.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDueCard(HifzEntry entry) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.Dark.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'سورة ${entry.surahName}',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.goldLight,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'الآيات ${entry.fromAyah} - ${entry.toAyah}',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'الإتقان: ${entry.masteryLevel}%',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 13,
                  color: AppColors.Dark.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'الفاصل الحالي: ${entry.intervalDays} يوم',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 13,
                  color: AppColors.Dark.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: entry.masteryLevel / 100,
              minHeight: 6,
              backgroundColor: AppColors.navy,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _RatingButton(
                  label: 'متقن',
                  color: AppColors.Dark.secondary,
                  onPressed: () => _rateEntry(entry, HifzRating.mastered),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RatingButton(
                  label: 'جيد',
                  color: AppColors.gold,
                  textColor: AppColors.navy,
                  onPressed: () => _rateEntry(entry, HifzRating.good),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _RatingButton(
                  label: 'يحتاج مراجعة',
                  color: AppColors.Dark.accentRose,
                  onPressed: () => _rateEntry(entry, HifzRating.needsReview),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/quran-recitation'),
              icon: const Icon(Icons.mic_rounded, size: 18),
              label: const Text(
                'اختبر التسميع الصوتي',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.goldLight,
                side: BorderSide(color: AppColors.gold.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllEmptyCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.Dark.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.auto_stories_outlined,
            size: 42,
            color: AppColors.gold.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 10),
          Text(
            'لا توجد مقاطع محفوظة بعد',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppColors.Dark.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'اضغط على زر "إضافة مقطع جديد للحفظ" للبدء',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 14,
              color: AppColors.Dark.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllEntryCard(HifzEntry entry) {
    final badgeColor = _badgeColor(entry);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.Dark.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.gold.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              '${entry.surahNumber}',
              style: const TextStyle(
                fontFamily: 'Amiri',
                color: AppColors.goldLight,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'سورة ${entry.surahName} • الآيات ${entry.fromAyah}-${entry.toAyah}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.Dark.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        _formatReviewBadge(entry),
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 12,
                          color: badgeColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'إتقان ${entry.masteryLevel}% • ${entry.reviewCount} مراجعة',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        color: AppColors.Dark.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'حذف',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.Dark.error,
              size: 22,
            ),
            onPressed: () => _deleteEntry(entry),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.Dark.background.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        children: [
          Icon(icon, color: accent, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: accent,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 12,
              color: AppColors.Dark.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RatingButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onPressed;

  const _RatingButton({
    required this.label,
    required this.color,
    this.textColor = AppColors.white,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: textColor,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        elevation: 0,
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 14,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _AyahNumberField extends StatelessWidget {
  final String label;
  final TextEditingController controller;

  const _AyahNumberField({
    required this.label,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: const TextStyle(
        fontFamily: 'Amiri',
        color: AppColors.white,
        fontSize: 16,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontFamily: 'Amiri',
          color: AppColors.Dark.textSecondary,
        ),
        filled: true,
        fillColor: AppColors.navy,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.gold),
        ),
      ),
    );
  }
}
