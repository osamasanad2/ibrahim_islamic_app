import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/storage/local_storage.dart';

/// ملخص الإنجاز الروحي المقروء من التخزين المحلي
class _WeeklyReportData {
  final int todayPrayers;
  final int quranPage;
  final int khatmahPage;
  final int completedKhatmahs;
  final int hifzEntriesCount;
  final int journalNotesCount;
  final int quizPoints;
  final int quizzesCompleted;

  const _WeeklyReportData({
    this.todayPrayers = 0,
    this.quranPage = 1,
    this.khatmahPage = 0,
    this.completedKhatmahs = 0,
    this.hifzEntriesCount = 0,
    this.journalNotesCount = 0,
    this.quizPoints = 0,
    this.quizzesCompleted = 0,
  });

  double get khatmahPercent => (khatmahPage / 604).clamp(0.0, 1.0);

  int get overallScore {
    final prayerPart = (todayPrayers / 5 * 25).round();
    final quranPart = ((quranPage > 1 ? 15 : 0) + (khatmahPercent * 20)).round();
    final hifzPart = (hifzEntriesCount > 0 ? 15 : 0);
    final journalPart = (journalNotesCount > 0 ? 10 : 0);
    final quizPart = (quizPoints >= 100 ? 15 : (quizPoints / 100 * 15).round());
    return (prayerPart + quranPart + hifzPart + journalPart + quizPart)
        .clamp(0, 100);
  }

  String get motivationalTitle {
    if (overallScore >= 80) return 'همّة عالية ومباركة';
    if (overallScore >= 50) return 'استمرار جميل نحو الأفضل';
    if (overallScore >= 20) return 'خطوات طيبة على طريق الخير';
    return 'بداية أسبوع مليء بالبركة';
  }
}

class _CardStylePreset {
  final String name;
  final List<Color> gradient;
  final Color accent;

  const _CardStylePreset({
    required this.name,
    required this.gradient,
    required this.accent,
  });
}

/// شاشة بطاقة الإنجاز الأسبوعية (Weekly Spiritual Report)
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  final LocalStorage _storage = LocalStorage();
  final GlobalKey _cardKey = GlobalKey();

  _WeeklyReportData _data = const _WeeklyReportData();
  int _selectedPreset = 0;
  bool _isSharing = false;

  static const List<_CardStylePreset> _presets = [
    _CardStylePreset(
      name: 'زمردي',
      gradient: [Color(0xFF0D4F3C), Color(0xFF147A5E), Color(0xFF0A3A2D)],
      accent: Color(0xFFE6C27A),
    ),
    _CardStylePreset(
      name: 'ليلي',
      gradient: [Color(0xFF131B2E), Color(0xFF1E2D4F), Color(0xFF0F172A)],
      accent: Color(0xFF60A5FA),
    ),
    _CardStylePreset(
      name: 'ذهبي',
      gradient: [Color(0xFF4A3219), Color(0xFF7A5226), Color(0xFF3A2612)],
      accent: Color(0xFFFDE68A),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  void _loadStats() {
    final todayPrayers = _storage.getTodayPrayerCount();
    final quranPage = _storage.getQuranPage();

    // قراءة تقدم الختمة الذكية
    int khatmahPage = 0;
    int completedKhatmahs = 0;
    final khatmahRaw = _storage.getString('smart_khatmah_state');
    if (khatmahRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(khatmahRaw);
        if (decoded is Map<String, dynamic>) {
          khatmahPage =
              ((decoded['currentPage'] as num?)?.toInt() ?? 0).clamp(0, 604);
          completedKhatmahs =
              (decoded['completedKhatmahs'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
    }

    // قراءة مقاطع مدرب الحفظ
    int hifzCount = 0;
    final hifzRaw = _storage.getString('hifz_coach_entries');
    if (hifzRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(hifzRaw);
        if (decoded is List) {
          hifzCount = decoded.length;
        }
      } catch (_) {}
    }

    // قراءة خواطر اليوميات الروحية
    int journalCount = 0;
    for (final key in const [
      'spiritual_journal_entries',
      'journal_entries',
      'reflection_journal_entries',
    ]) {
      final raw = _storage.getString(key);
      if (raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            journalCount = decoded.length;
            break;
          }
        } catch (_) {}
      }
    }

    // قراءة نقاط المسابقات الإسلامية
    int quizPoints = 0;
    int quizzesCompleted = 0;
    final quizRaw = _storage.getString('islamic_quiz_stats');
    if (quizRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(quizRaw);
        if (decoded is Map<String, dynamic>) {
          quizPoints = (decoded['totalPoints'] as num?)?.toInt() ?? 0;
          quizzesCompleted =
              (decoded['quizzesCompleted'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
    }

    setState(() {
      _data = _WeeklyReportData(
        todayPrayers: todayPrayers,
        quranPage: quranPage,
        khatmahPage: khatmahPage,
        completedKhatmahs: completedKhatmahs,
        hifzEntriesCount: hifzCount,
        journalNotesCount: journalCount,
        quizPoints: quizPoints,
        quizzesCompleted: quizzesCompleted,
      );
    });
  }

  Future<void> _shareCardAsImage() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final boundary = _cardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('تعذّر تجهيز البطاقة للمشاركة');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('تعذّر تحويل البطاقة إلى صورة');
      }

      final bytes = byteData.buffer.asUint8List();
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/ibrahim_weekly_report_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'بطاقة إنجازي الأسبوعي من تطبيق إبراهيم 🌙',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء المشاركة: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  String _formattedDateRange() {
    final now = DateTime.now();
    final start = now.subtract(const Duration(days: 6));
    return '${start.day}/${start.month} — ${now.day}/${now.month}/${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final preset = _presets[_selectedPreset];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('بطاقة الإنجاز الأسبوعية'),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'تحديث الإحصائيات',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadStats,
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              // اختيار تصميم البطاقة
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_presets.length, (i) {
                  final item = _presets[i];
                  final selected = i == _selectedPreset;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: ChoiceChip(
                      label: Text(item.name),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedPreset = i),
                      avatar: CircleAvatar(
                        backgroundColor: item.gradient.first,
                        radius: 8,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),

              // البطاقة القابلة للمشاركة كصورة
              RepaintBoundary(
                key: _cardKey,
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: preset.gradient,
                    ),
                    border: Border.all(
                      color: preset.accent.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: preset.gradient.first.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ترويسة البطاقة
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              color: preset.accent,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'تقريري الروحي الأسبوعي',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formattedDateRange(),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: preset.accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: preset.accent.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              '${_data.overallScore}%',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: preset.accent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // عبارة تحفيزية
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _data.motivationalTitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: preset.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // شبكة الإحصائيات الستة
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.65,
                        children: [
                          _ReportMetricTile(
                            icon: Icons.mosque_rounded,
                            label: 'صلوات اليوم',
                            value: '${_data.todayPrayers} / 5',
                            accent: preset.accent,
                          ),
                          _ReportMetricTile(
                            icon: Icons.menu_book_rounded,
                            label: 'صفحة القرآن',
                            value: 'ص ${_data.quranPage}',
                            accent: preset.accent,
                          ),
                          _ReportMetricTile(
                            icon: Icons.track_changes_rounded,
                            label: 'الختمة الذكية',
                            value:
                                '${(_data.khatmahPercent * 100).round()}% (${_data.khatmahPage} ص)',
                            accent: preset.accent,
                          ),
                          _ReportMetricTile(
                            icon: Icons.psychology_rounded,
                            label: 'مدرب الحفظ',
                            value: '${_data.hifzEntriesCount} مقطع',
                            accent: preset.accent,
                          ),
                          _ReportMetricTile(
                            icon: Icons.edit_note_rounded,
                            label: 'اليوميات والخواطر',
                            value: '${_data.journalNotesCount} خاطرة',
                            accent: preset.accent,
                          ),
                          _ReportMetricTile(
                            icon: Icons.quiz_rounded,
                            label: 'نقاط المسابقات',
                            value: '${_data.quizPoints} نقطة',
                            accent: preset.accent,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),
                      Divider(color: Colors.white.withValues(alpha: 0.18)),
                      const SizedBox(height: 8),

                      // تذييل البطاقة
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'تطبيق إبراهيم — مرافقك الروحي اليومي',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.8),
                            ),
                          ),
                          Icon(
                            Icons.nights_stay_rounded,
                            size: 16,
                            color: preset.accent,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // زر المشاركة كصورة
              FilledButton.icon(
                onPressed: _isSharing ? null : _shareCardAsImage,
                icon: _isSharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded),
                label: Text(
                  _isSharing
                      ? 'جارٍ تجهيز البطاقة...'
                      : 'مشاركة بطاقة الإنجاز كصورة',
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ملاحظة لطيفة
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'تُحدَّث هذه البطاقة تلقائياً من نشاطك اليومي في الصلاة، القرآن، الختمة الذكية، مدرب الحفظ، اليوميات، والمسابقات.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportMetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  const _ReportMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
