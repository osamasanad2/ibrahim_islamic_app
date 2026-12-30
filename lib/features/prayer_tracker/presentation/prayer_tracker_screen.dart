import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/storage/local_storage.dart';

class _PrayerHabit {
  final String id;
  final String name;
  final String subtitle;
  final bool isFard;

  const _PrayerHabit({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.isFard,
  });
}

class PrayerTrackerScreen extends StatefulWidget {
  const PrayerTrackerScreen({super.key});

  @override
  State<PrayerTrackerScreen> createState() => _PrayerTrackerScreenState();
}

class _PrayerTrackerScreenState extends State<PrayerTrackerScreen> {
  static const _habits = <_PrayerHabit>[
    _PrayerHabit(id: 'fajr', name: 'صلاة الفجر', subtitle: 'فريضة • ركعتان', isFard: true),
    _PrayerHabit(id: 'dhuhr', name: 'صلاة الظهر', subtitle: 'فريضة • 4 ركعات', isFard: true),
    _PrayerHabit(id: 'asr', name: 'صلاة العصر', subtitle: 'فريضة • 4 ركعات', isFard: true),
    _PrayerHabit(id: 'maghrib', name: 'صلاة المغرب', subtitle: 'فريضة • 3 ركعات', isFard: true),
    _PrayerHabit(id: 'isha', name: 'صلاة العشاء', subtitle: 'فريضة • 4 ركعات', isFard: true),
    _PrayerHabit(id: 'sunnah_fajr', name: 'سنة الفجر', subtitle: 'ركعتان قبل الفجر', isFard: false),
    _PrayerHabit(id: 'duha', name: 'صلاة الضحى', subtitle: 'ركعتان أو أكثر', isFard: false),
    _PrayerHabit(id: 'sunnah_dhuhr', name: 'رواتب الظهر', subtitle: '4 قبلها و 2 بعدها', isFard: false),
    _PrayerHabit(id: 'sunnah_maghrib', name: 'راتبة المغرب', subtitle: 'ركعتان بعد المغرب', isFard: false),
    _PrayerHabit(id: 'sunnah_isha', name: 'راتبة العشاء', subtitle: 'ركعتان بعد العشاء', isFard: false),
    _PrayerHabit(id: 'witr', name: 'صلاة الوتر', subtitle: 'ختام صلاة الليل', isFard: false),
  ];

  final _storage = LocalStorage();
  Set<String> _completedToday = {};

  String get _todayKey {
    final now = DateTime.now();
    return 'prayer_tracker_${now.year}_${now.month}_${now.day}';
  }

  @override
  void initState() {
    super.initState();
    _loadToday();
  }

  void _loadToday() {
    final raw = _storage.getString(_todayKey, defaultValue: '[]');
    try {
      final list = (jsonDecode(raw) as List).cast<String>();
      setState(() => _completedToday = list.toSet());
    } catch (_) {
      setState(() => _completedToday = {});
    }
  }

  Future<void> _toggle(String id) async {
    setState(() {
      if (_completedToday.contains(id)) {
        _completedToday.remove(id);
      } else {
        _completedToday.add(id);
      }
    });
    await _storage.saveString(_todayKey, jsonEncode(_completedToday.toList()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;

    final fardDone = _habits
        .where((h) => h.isFard && _completedToday.contains(h.id))
        .length;
    final sunnahDone = _habits
        .where((h) => !h.isFard && _completedToday.contains(h.id))
        .length;
    final progress = _completedToday.length / _habits.length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'متتبع الصلوات والسنن',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppDimensions.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppDimensions.lg),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 7,
                          backgroundColor: cs.primary.withValues(alpha: 0.15),
                          color: cs.primary,
                        ),
                        Text(
                          '${(progress * 100).round()}%',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppDimensions.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إنجازك اليومي في الصلاة',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الفرائض: $fardDone / 5   •   السنن: $sunnahDone / 6',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 14,
                            color: onSurface.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.lg),
            Text(
              'الصلوات الخمس المفروضة',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 8),
            ..._habits.where((h) => h.isFard).map(_buildHabitTile),
            const SizedBox(height: AppDimensions.lg),
            Text(
              'السنن الرواتب والنوافل',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
            const SizedBox(height: 8),
            ..._habits.where((h) => !h.isFard).map(_buildHabitTile),
          ],
        ),
      ),
    );
  }

  Widget _buildHabitTile(_PrayerHabit habit) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final done = _completedToday.contains(habit.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: done ? cs.primary.withValues(alpha: 0.12) : theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: done
              ? cs.primary
              : cs.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: CheckboxListTile(
        value: done,
        activeColor: cs.primary,
        onChanged: (_) => _toggle(habit.id),
        title: Text(
          habit.name,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            decoration: done ? TextDecoration.lineThrough : null,
            color: done ? cs.primary : cs.onSurface,
          ),
        ),
        subtitle: Text(
          habit.subtitle,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 13,
            color: cs.onSurface.withValues(alpha: 0.65),
          ),
        ),
      ),
    );
  }
}
