import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';

import '../../core/storage/local_storage.dart';

class _SeasonalEvent {
  final String title;
  final String subtitle;
  final String hijriLabel;
  final int daysRemaining;
  final bool isToday;
  final IconData icon;

  const _SeasonalEvent({
    required this.title,
    required this.subtitle,
    required this.hijriLabel,
    required this.daysRemaining,
    required this.isToday,
    required this.icon,
  });
}

class _WorshipDeed {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;

  const _WorshipDeed({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

/// مُخطط رمضان والعبادات الموسمية
class SeasonalWorshipScreen extends StatefulWidget {
  const SeasonalWorshipScreen({super.key});

  @override
  State<SeasonalWorshipScreen> createState() => _SeasonalWorshipScreenState();
}

class _SeasonalWorshipScreenState extends State<SeasonalWorshipScreen> {
  static const String _storageKey = 'seasonal_worship_checks';

  static const List<String> _arabicMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const List<_WorshipDeed> _deeds = [
    _WorshipDeed(
      id: 'monday_thursday',
      title: 'صيام الاثنين والخميس',
      subtitle: 'تُعرض فيهما الأعمال على الله تعالى',
      icon: Icons.wb_twilight_rounded,
    ),
    _WorshipDeed(
      id: 'ayyam_al_beed',
      title: 'صيام أيام البيض',
      subtitle: 'الأيام ١٣، ١٤، ١٥ من كل شهر هجري',
      icon: Icons.brightness_3_rounded,
    ),
    _WorshipDeed(
      id: 'qiyam_al_layl',
      title: 'قيام الليل',
      subtitle: 'شرف المؤمن وركعات في جوف الليل',
      icon: Icons.nights_stay_rounded,
    ),
    _WorshipDeed(
      id: 'surah_al_kahf',
      title: 'سورة الكهف يوم الجمعة',
      subtitle: 'نورٌ ما بين الجمعتين بإذن الله',
      icon: Icons.menu_book_rounded,
    ),
    _WorshipDeed(
      id: 'weekly_sadaqah',
      title: 'الصدقة الأسبوعية',
      subtitle: 'ما نقص مالٌ من صدقة',
      icon: Icons.volunteer_activism_rounded,
    ),
  ];

  final LocalStorage _storage = LocalStorage();
  late HijriCalendar _todayHijri;
  late List<_SeasonalEvent> _events;
  Map<String, bool> _checks = {};

  @override
  void initState() {
    super.initState();
    HijriCalendar.setLocal('ar');
    _todayHijri = HijriCalendar.now();
    _events = _buildSeasonalEvents();
    _loadChecks();
  }

  void _loadChecks() {
    final raw = _storage.getString(_storageKey);
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _checks = decoded.map((k, v) => MapEntry(k, v == true));
      } catch (_) {
        _checks = {};
      }
    }
  }

  Future<void> _toggleDeed(String id, bool value) async {
    setState(() {
      _checks[id] = value;
    });
    await _storage.saveString(_storageKey, jsonEncode(_checks));
  }

  Future<void> _resetChecks() async {
    setState(() {
      _checks = {};
    });
    await _storage.saveString(_storageKey, jsonEncode(_checks));
  }

  String _monthName(int month) {
    if (month >= 1 && month <= 12) {
      return _arabicMonths[month - 1];
    }
    return '';
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  int _daysUntilHijriDate(int targetMonth, int targetDay) {
    final now = _dateOnly(DateTime.now());
    final converter = HijriCalendar();
    int year = _todayHijri.hYear;
    DateTime targetGreg = _dateOnly(
      converter.hijriToGregorian(year, targetMonth, targetDay),
    );
    if (targetGreg.isBefore(now)) {
      year += 1;
      targetGreg = _dateOnly(
        converter.hijriToGregorian(year, targetMonth, targetDay),
      );
    }
    return targetGreg.difference(now).inDays;
  }

  int _daysUntilAyyamAlBeed() {
    final day = _todayHijri.hDay;
    if (day >= 13 && day <= 15) {
      return 0;
    }
    final now = _dateOnly(DateTime.now());
    final converter = HijriCalendar();
    int year = _todayHijri.hYear;
    int month = _todayHijri.hMonth;
    if (day > 15) {
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
    }
    final targetGreg = _dateOnly(converter.hijriToGregorian(year, month, 13));
    final diff = targetGreg.difference(now).inDays;
    return diff < 0 ? 0 : diff;
  }

  List<_SeasonalEvent> _buildSeasonalEvents() {
    final isRamadanNow = _todayHijri.hMonth == 9;
    final ramadanDays = isRamadanNow ? 0 : _daysUntilHijriDate(9, 1);

    final isArafahToday = _todayHijri.hMonth == 12 && _todayHijri.hDay == 9;
    final arafahDays = isArafahToday ? 0 : _daysUntilHijriDate(12, 9);

    final isAshuraToday = _todayHijri.hMonth == 1 && _todayHijri.hDay == 10;
    final ashuraDays = isAshuraToday ? 0 : _daysUntilHijriDate(1, 10);

    final isBeedToday = _todayHijri.hDay >= 13 && _todayHijri.hDay <= 15;
    final beedDays = _daysUntilAyyamAlBeed();

    return [
      _SeasonalEvent(
        title: 'شهر رمضان المبارك',
        subtitle: isRamadanNow
            ? 'نحن في شهر رمضان المبارك'
            : 'أعظم مواسم الطاعة والقرآن',
        hijriLabel: '١ رمضان',
        daysRemaining: ramadanDays,
        isToday: isRamadanNow,
        icon: Icons.dark_mode_rounded,
      ),
      _SeasonalEvent(
        title: 'يوم عرفة',
        subtitle: 'صيامه يكفّر السنة الماضية والباقية',
        hijriLabel: '٩ ذو الحجة',
        daysRemaining: arafahDays,
        isToday: isArafahToday,
        icon: Icons.landscape_rounded,
      ),
      _SeasonalEvent(
        title: 'يوم عاشوراء',
        subtitle: 'صيامه يكفّر السنة الماضية',
        hijriLabel: '١٠ محرم',
        daysRemaining: ashuraDays,
        isToday: isAshuraToday,
        icon: Icons.auto_awesome_rounded,
      ),
      _SeasonalEvent(
        title: 'أيام البيض',
        subtitle: isBeedToday
            ? 'أنت في أيام البيض المباركة'
            : '١٣، ١٤، ١٥ من الشهر الهجري',
        hijriLabel: '١٣ - ١٥ ${_monthName(_todayHijri.hMonth)}',
        daysRemaining: beedDays,
        isToday: isBeedToday,
        icon: Icons.brightness_3_rounded,
      ),
    ];
  }

  int get _completedCount =>
      _deeds.where((d) => _checks[d.id] == true).length;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final progress = _deeds.isEmpty ? 0.0 : _completedCount / _deeds.length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مُخطط رمضان والعبادات الموسمية'),
          centerTitle: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildHijriHeaderCard(theme, colorScheme),
            const SizedBox(height: 20),
            Text(
              'المواسم والأيام الفاضلة',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ..._events.map((event) => _buildEventCard(theme, colorScheme, event)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'متابعة صيام السنن والعبادات',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_completedCount > 0)
                  TextButton.icon(
                    onPressed: _resetChecks,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('إعادة ضبط'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _buildProgressSummary(theme, colorScheme, progress),
            const SizedBox(height: 12),
            ..._deeds.map((deed) => _buildDeedTile(theme, colorScheme, deed)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildHijriHeaderCard(ThemeData theme, ColorScheme colorScheme) {
    final hijriDateStr =
        '${_todayHijri.hDay} ${_monthName(_todayHijri.hMonth)} ${_todayHijri.hYear} هـ';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            colorScheme.primaryContainer,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                color: colorScheme.onPrimary,
                size: 28,
              ),
              const SizedBox(width: 10),
              Text(
                'التاريخ الهجري اليوم',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.onPrimary.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            hijriDateStr,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colorScheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'اغتنم مواسم الخير والأيام الفاضلة بالطاعة والذكر',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onPrimary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(
    ThemeData theme,
    ColorScheme colorScheme,
    _SeasonalEvent event,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: event.isToday
              ? colorScheme.primary
              : colorScheme.outlineVariant,
          width: event.isToday ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                event.icon,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    event.subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.hijriLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: event.isToday
                    ? colorScheme.primary
                    : colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    event.isToday ? 'اليوم' : '${event.daysRemaining}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: event.isToday
                          ? colorScheme.onPrimary
                          : colorScheme.onSecondaryContainer,
                    ),
                  ),
                  if (!event.isToday)
                    Text(
                      event.daysRemaining == 1 ? 'يوم' : 'يوم متبقٍ',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgressSummary(
    ThemeData theme,
    ColorScheme colorScheme,
    double progress,
  ) {
    final percent = (progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'الإنجاز الحالي: $_completedCount من ${_deeds.length}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '$percent%',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.bold,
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeedTile(
    ThemeData theme,
    ColorScheme colorScheme,
    _WorshipDeed deed,
  ) {
    final isChecked = _checks[deed.id] == true;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isChecked
              ? colorScheme.primary.withValues(alpha: 0.6)
              : colorScheme.outlineVariant,
        ),
      ),
      child: CheckboxListTile(
        value: isChecked,
        onChanged: (val) => _toggleDeed(deed.id, val ?? false),
        secondary: Icon(
          deed.icon,
          color: isChecked ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
        title: Text(
          deed.title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            decoration: isChecked ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          deed.subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
