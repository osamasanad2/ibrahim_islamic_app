import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/storage/local_storage.dart';

class _KhatmahState {
  final int targetDays;
  final String startDateIso;
  final int currentPage;
  final int completedKhatmahs;

  const _KhatmahState({
    required this.targetDays,
    required this.startDateIso,
    required this.currentPage,
    required this.completedKhatmahs,
  });

  factory _KhatmahState.initial() => _KhatmahState(
        targetDays: 30,
        startDateIso: DateTime.now().toIso8601String(),
        currentPage: 0,
        completedKhatmahs: 0,
      );

  factory _KhatmahState.fromJson(Map<String, dynamic> json) {
    return _KhatmahState(
      targetDays: (json['targetDays'] as num?)?.toInt() ?? 30,
      startDateIso:
          (json['startDateIso'] as String?) ?? DateTime.now().toIso8601String(),
      currentPage: ((json['currentPage'] as num?)?.toInt() ?? 0).clamp(0, 604),
      completedKhatmahs: (json['completedKhatmahs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'targetDays': targetDays,
        'startDateIso': startDateIso,
        'currentPage': currentPage,
        'completedKhatmahs': completedKhatmahs,
      };

  _KhatmahState copyWith({
    int? targetDays,
    String? startDateIso,
    int? currentPage,
    int? completedKhatmahs,
  }) {
    return _KhatmahState(
      targetDays: targetDays ?? this.targetDays,
      startDateIso: startDateIso ?? this.startDateIso,
      currentPage: currentPage ?? this.currentPage,
      completedKhatmahs: completedKhatmahs ?? this.completedKhatmahs,
    );
  }
}

class SmartKhatmahScreen extends StatefulWidget {
  const SmartKhatmahScreen({super.key});

  @override
  State<SmartKhatmahScreen> createState() => _SmartKhatmahScreenState();
}

class _SmartKhatmahScreenState extends State<SmartKhatmahScreen> {
  static const String _storageKey = 'smart_khatmah_state';
  static const int _totalPages = 604;
  static const List<int> _presetDays = [15, 30, 60, 90];

  final LocalStorage _storage = LocalStorage();
  _KhatmahState _state = _KhatmahState.initial();

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  void _loadState() {
    final raw = _storage.getString(_storageKey);
    if (raw.isEmpty) {
      _saveState(_state);
      return;
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _state = _KhatmahState.fromJson(decoded);
      });
    } catch (_) {
      _saveState(_state);
    }
  }

  Future<void> _saveState(_KhatmahState newState) async {
    setState(() {
      _state = newState;
    });
    await _storage.saveString(_storageKey, jsonEncode(newState.toJson()));
  }

  int get _daysElapsed {
    final start = DateTime.tryParse(_state.startDateIso) ?? DateTime.now();
    final now = DateTime.now();
    final startDay = DateTime(start.year, start.month, start.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(startDay).inDays;
    return diff < 0 ? 0 : diff;
  }

  int get _remainingPages => (_totalPages - _state.currentPage).clamp(0, _totalPages);

  int get _remainingDays => (_state.targetDays - _daysElapsed).clamp(1, 365);

  int get _todayGoal =>
      _remainingPages == 0 ? 0 : (_remainingPages / _remainingDays).ceil();

  int get _currentJuz => _state.currentPage == 0
      ? 1
      : (((_state.currentPage - 1) ~/ 20) + 1).clamp(1, 30);

  double get _progress => _state.currentPage / _totalPages;

  ({String label, Color color, IconData icon}) get _statusInfo {
    final idealDaily = _totalPages / _state.targetDays;
    final expectedByNow = (_daysElapsed * idealDaily).floor();

    if (_state.currentPage < expectedByNow) {
      return (
        label: 'تم إعادة توزيع الورد تلقائياً',
        color: AppColors.Dark.warning,
        icon: Icons.auto_fix_high_rounded,
      );
    }
    if (_state.currentPage >= _totalPages ||
        _state.currentPage > expectedByNow + idealDaily.ceil()) {
      return (
        label: 'متقدم عن الخطة',
        color: AppColors.Dark.secondaryLight,
        icon: Icons.trending_up_rounded,
      );
    }
    return (
      label: 'على المسار الصحيح',
      color: AppColors.gold,
      icon: Icons.verified_rounded,
    );
  }

  Future<void> _completeTodayWird() async {
    if (_state.currentPage >= _totalPages) return;
    final nextPage = (_state.currentPage + _todayGoal).clamp(0, _totalPages);
    final finishedNow = nextPage >= _totalPages && _state.currentPage < _totalPages;

    await _saveState(
      _state.copyWith(
        currentPage: nextPage,
        completedKhatmahs:
            finishedNow ? _state.completedKhatmahs + 1 : _state.completedKhatmahs,
      ),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.navyLight,
        behavior: SnackBarBehavior.floating,
        content: Text(
          finishedNow
              ? 'مبارك! أتممت الختمة بحمد الله وتوفيقه'
              : 'أحسنت! تم تسجيل ورد اليوم حتى صفحة $nextPage',
          style: const TextStyle(
            fontFamily: 'Amiri',
            color: AppColors.goldLight,
            fontSize: 16,
          ),
        ),
      ),
    );
  }

  Future<void> _updateCurrentPage(int newPage) async {
    final clamped = newPage.clamp(0, _totalPages);
    final finishedNow = clamped >= _totalPages && _state.currentPage < _totalPages;
    await _saveState(
      _state.copyWith(
        currentPage: clamped,
        completedKhatmahs:
            finishedNow ? _state.completedKhatmahs + 1 : _state.completedKhatmahs,
      ),
    );
  }

  Future<void> _updateTargetDays(int days) async {
    await _saveState(_state.copyWith(targetDays: days));
  }

  Future<void> _confirmStartNewKhatmah() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: AppColors.navyLight,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.35)),
          ),
          title: const Text(
            'بدء ختمة جديدة',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.goldLight,
              fontWeight: FontWeight.bold,
              fontSize: 22,
            ),
          ),
          content: const Text(
            'هل تريد إعادة تعيين التقدم الحالي والبدء بختمة جديدة من الصفحة الأولى؟',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.textOnDark,
              fontSize: 17,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text(
                'إلغاء',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  color: AppColors.textOnDarkMuted,
                  fontSize: 16,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.navy,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'بدء الآن',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await _saveState(
        _state.copyWith(
          currentPage: 0,
          startDateIso: DateTime.now().toIso8601String(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _statusInfo;
    final percentText = '${(_progress * 100).round()}%';
    final fromPage = (_state.currentPage + 1).clamp(1, _totalPages);
    final toPage = (_state.currentPage + _todayGoal).clamp(1, _totalPages);
    final todayCount = _remainingPages == 0 ? 0 : (toPage - fromPage + 1);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.navy,
        appBar: AppBar(
          backgroundColor: AppColors.navy,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: AppColors.goldLight),
          title: const Text(
            'مُتتبع الختمة الذكي',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.goldLight,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            if (_state.completedKhatmahs > 0)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.goldMuted,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      'ختمات: ${_state.completedKhatmahs}',
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.goldLight,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProgressCard(percentText, status),
                const SizedBox(height: 16),
                _buildTodayWirdCard(fromPage, toPage, todayCount),
                const SizedBox(height: 16),
                _buildManualSyncCard(),
                const SizedBox(height: 16),
                _buildPlanSettingsCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard(
    String percentText,
    ({String label, Color color, IconData icon}) status,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            AppColors.navyLight,
            AppColors.Dark.surfaceCard,
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: status.color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: status.color.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(status.icon, size: 18, color: status.color),
                const SizedBox(width: 6),
                Text(
                  status.label,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    color: status.color,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 176,
            height: 176,
            child: CustomPaint(
              painter: _KhatmahRingPainter(progress: _progress),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      percentText,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.goldLight,
                        fontSize: 38,
                        fontWeight: FontWeight.bold,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_state.currentPage} / $_totalPages صفحة',
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.textOnDark,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'الجزء $_currentJuz من 30',
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        color: AppColors.textOnDarkMuted,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _buildStatPill('المتبقي', '$_remainingPages صفحة'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatPill('الأيام المتبقية', '$_remainingDays يوم'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStatPill('الهدف اليومي', '$_todayGoal صفحة'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatPill(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.textOnDarkMuted,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.goldLight,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayWirdCard(int fromPage, int toPage, int todayCount) {
    final isCompleted = _state.currentPage >= _totalPages;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.menu_book_rounded, color: AppColors.gold, size: 22),
              SizedBox(width: 8),
              Text(
                'ورد اليوم',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  color: AppColors.goldLight,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isCompleted
                ? 'مبارك! لقد أتممت قراءة القرآن الكريم كاملاً (604 صفحة).'
                : 'ورد اليوم المقترح: من صفحة $fromPage إلى صفحة $toPage ($todayCount صفحات)',
            style: const TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.textOnDark,
              fontSize: 18,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  onPressed: isCompleted ? null : _completeTodayWird,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    disabledBackgroundColor: AppColors.gold.withValues(alpha: 0.25),
                    foregroundColor: AppColors.navy,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'أتممت ورد اليوم ✓',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/mushaf'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.goldLight,
                    side: const BorderSide(color: AppColors.gold),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.auto_stories_rounded, size: 18),
                  label: const Text(
                    'افتح المصحف',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildManualSyncCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'مزامنة الصفحة الحالية يدوياً',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  color: AppColors.goldLight,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'صفحة ${_state.currentPage}',
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  color: AppColors.textOnDark,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.gold,
              inactiveTrackColor: AppColors.navy,
              thumbColor: AppColors.goldLight,
              overlayColor: AppColors.goldMuted,
            ),
            child: Slider(
              min: 0,
              max: _totalPages.toDouble(),
              divisions: _totalPages,
              value: _state.currentPage.toDouble(),
              onChanged: (value) => _updateCurrentPage(value.round()),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildStepperButton('-5', () => _updateCurrentPage(_state.currentPage - 5)),
              _buildStepperButton('-1', () => _updateCurrentPage(_state.currentPage - 1)),
              _buildStepperButton('+1', () => _updateCurrentPage(_state.currentPage + 1)),
              _buildStepperButton('+5', () => _updateCurrentPage(_state.currentPage + 5)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepperButton(String label, VoidCallback onTap) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.goldLight,
        side: BorderSide(color: AppColors.gold.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildPlanSettingsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.Dark.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'مدة الختمة المستهدفة',
            style: TextStyle(
              fontFamily: 'Amiri',
              color: AppColors.goldLight,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _presetDays.map((days) {
              final selected = _state.targetDays == days;
              return ChoiceChip(
                label: Text(
                  '$days يوم',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: selected ? AppColors.navy : AppColors.textOnDark,
                  ),
                ),
                selected: selected,
                selectedColor: AppColors.gold,
                backgroundColor: AppColors.navy,
                side: BorderSide(
                  color: selected
                      ? AppColors.gold
                      : AppColors.gold.withValues(alpha: 0.35),
                ),
                onSelected: (_) => _updateTargetDays(days),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: _confirmStartNewKhatmah,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.Dark.accentRose,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: AppColors.Dark.accentRose.withValues(alpha: 0.4),
                ),
              ),
            ),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text(
              'بدء ختمة جديدة',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KhatmahRingPainter extends CustomPainter {
  final double progress;

  const _KhatmahRingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 10;
    const strokeWidth = 12.0;

    final trackPaint = Paint()
      ..color = AppColors.navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final progressPaint = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.gold, AppColors.goldLight],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    final sweepAngle = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweepAngle > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweepAngle,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _KhatmahRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
