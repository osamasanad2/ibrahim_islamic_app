import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:mushaf_text/mushaf_text.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/utils/prayer_background_helper.dart';
import '../../../core/constants/explore_services.dart';
import '../../../core/di/providers.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/utils/daily_hadith.dart';
import '../../../core/utils/daily_suggestion.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/prayer_calculator.dart';
import '../../../core/utils/quran_audio.dart';
import '../../books/data/book_model.dart';
import 'widgets/progress_tracker_row.dart';
import 'widgets/quick_actions_grid.dart';
import 'widgets/continue_reading_card.dart';
import 'widgets/recent_activity_section.dart';
import '../../../generated/app_localizations.dart';

final dailyVerseProvider = FutureProvider<DailyVerse>((ref) async {
  return DailyVerseSelector.getDailyVerse();
});

final dailyHadithProvider = FutureProvider<DailyHadith>((ref) async {
  return DailyHadithSelector.getDailyHadith();
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _dayNames = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const _hijriMonths = ['محرم', 'صفر', 'ربيع الأول', 'ربيع الثاني', 'جمادى الأولى', 'جمادى الآخرة', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'];


  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheduleAsync = ref.watch(prayerScheduleProvider);
    final verseAsync = ref.watch(dailyVerseProvider);
    final hadithAsync = ref.watch(dailyHadithProvider);
    final storage = LocalStorage();
    final now = DateTime.now();
    final today = HijriCalendar.now();
    final dayName = _dayNames[now.weekday - 1];
    final hijriMonth = _hijriMonths[today.hMonth - 1];
    final suggestion = DailySuggestion.getForToday();

    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryMuted = primary.withValues(alpha: 0.3);
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _buildHeader(context),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  const SizedBox(height: AppDimensions.sm),

                  // ========== DATE + PRAYER ROW ==========
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          onTap: () => context.push('/calendar'),
                          child: Container(
                            height: 72,
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: AppDimensions.sm),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                              border: Border.all(color: primary.withValues(alpha: 0.45)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.calendar_month, color: primary, size: 15),
                                const SizedBox(height: 2),
                                Text(dayName, style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 12, fontWeight: FontWeight.w700)),
                                Text('${today.hDay} $hijriMonth', style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 10.5)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppDimensions.sm),
                      Expanded(
                        flex: 5,
                        child: scheduleAsync.when(
                          loading: () => Container(
                            height: 72,
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                            ),
                            child: Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: primary))),
                          ),
                          error: (_, __) => Container(
                            height: 72,
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                            ),
                            child: Center(child: Icon(Icons.error_outline, color: primaryMuted)),
                          ),
                          data: (schedule) => _CompactPrayerCard(schedule: schedule),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.sm),
                  scheduleAsync.maybeWhen(
                    data: (schedule) => _TodayPrayerStrip(schedule: schedule),
                    orElse: () => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: AppDimensions.sm),

                  // ========== SUGGESTION OF THE DAY (compact) ==========
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: 6),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                      border: Border.all(color: primaryMuted),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                primary.withValues(alpha: 0.22),
                                primary.withValues(alpha: 0.08),
                              ],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: primary.withValues(alpha: 0.45),
                              width: 1.1,
                            ),
                          ),
                          child: Icon(Icons.auto_awesome_rounded, color: primary, size: 17),
                        ),
                        const SizedBox(width: AppDimensions.sm),
                        Expanded(
                          child: Text(
                            suggestion.text,
                            textDirection: TextDirection.rtl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 13, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.xs),

                  // ========== AYAH OF THE DAY (compact) ==========
                  verseAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (verse) => CompactVerseCard(verse: verse),
                  ),
                  if (verseAsync.hasValue) const SizedBox(height: AppDimensions.xs),

                  // ========== HADITH OF THE DAY (compact) ==========
                  hadithAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (hadith) => _CompactHadithCard(hadith: hadith),
                  ),
                  if (hadithAsync.hasValue) const SizedBox(height: AppDimensions.sm),

                  // ========== MY PINNED SHORTCUTS ==========
                  const _PinnedShortcutsSection(),
                  const SizedBox(height: AppDimensions.sm),

                  // ========== MY FAVORITES ==========
                  const _FavoritesSection(),
                  const SizedBox(height: AppDimensions.sm),

                  // ========== CONTINUE READING ==========
                  const ContinueReadingCard(),
                  const SizedBox(height: AppDimensions.sm),

                  // ========== RECENTLY USED ==========
                  const RecentActivitySection(),
                  const SizedBox(height: AppDimensions.sm),

                  // ========== PROGRESS ==========
                  ProgressTrackerRow(storage: storage),
                  const SizedBox(height: AppDimensions.lg),

                  // ========== MOOD SECTION ==========
                  _buildMoodSection(context),
                  const SizedBox(height: AppDimensions.xxl),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodSection(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryMuted = primary.withValues(alpha: 0.3);
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    const moods = [
      (Icons.air_rounded, Color(0xFF6366F1), 'قلق'),
      (Icons.volunteer_activism_rounded, Color(0xFF10B981), 'شاكر'),
      (Icons.water_drop_rounded, Color(0xFF3B82F6), 'حزين'),
      (Icons.wb_sunny_rounded, Color(0xFFF59E0B), 'سعيد'),
      (Icons.bedtime_rounded, Color(0xFF8B5CF6), 'متعب'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context)!.howFeelNow,
          style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: AppDimensions.md),
        SizedBox(
          height: 76,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: moods.length,
            itemBuilder: (context, i) {
              final iconData = moods[i].$1;
              final iconColor = moods[i].$2;
              final label = moods[i].$3;
              return GestureDetector(
                onTap: () => context.push('/dua'),
                child: Container(
                  width: 66,
                  margin: const EdgeInsets.only(left: AppDimensions.sm),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                    border: Border.all(color: primaryMuted),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              iconColor.withValues(alpha: 0.22),
                              iconColor.withValues(alpha: 0.08),
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: iconColor.withValues(alpha: 0.45),
                            width: 1.1,
                          ),
                        ),
                        child: Icon(iconData, color: iconColor, size: 18),
                      ),
                      const SizedBox(height: 4),
                      Text(label,
                        style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 11, fontWeight: FontWeight.w600)),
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

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryMuted = primary.withValues(alpha: 0.35);
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      margin: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.lg, AppDimensions.lg, AppDimensions.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: primaryMuted, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
            child: Image.asset('assets/images/app_icon.png', height: 36, width: 36),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('إبراهيم',
                style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 20, fontWeight: FontWeight.bold, height: 1.2)),
              Text(AppLocalizations.of(context)!.appTagline,
                style: TextStyle(color: onSurface.withValues(alpha: 0.75), fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600, height: 1.2)),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.push('/global-search'),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                border: Border.all(color: primaryMuted),
              ),
              child: Icon(Icons.search, color: primary, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactPrayerCard extends StatefulWidget {
  final PrayerScheduleModel schedule;
  const _CompactPrayerCard({required this.schedule});

  @override
  State<_CompactPrayerCard> createState() => _CompactPrayerCardState();
}

class _CompactPrayerCardState extends State<_CompactPrayerCard> {
  late Timer _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _update();
    });
  }

  void _update() {
    setState(() {
      _remaining = widget.schedule.timeUntilNextPrayer;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final radius = BorderRadius.circular(AppDimensions.radiusLg);

    return GestureDetector(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: primary.withValues(alpha: 0.65),
            width: 1.3,
          ),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg - 1),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PrayerBackgroundHelper.buildDynamicBackground(
                widget.schedule.nextPrayerName,
                accentColor: primary,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.md,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.mosque_rounded,
                                color: Colors.white,
                                size: 15,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                widget.schedule.nextPrayerName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontFamily: 'Amiri',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                'متبقي ',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontFamily: 'Amiri',
                                  fontSize: 10.5,
                                ),
                              ),
                              Text(
                                _formatDuration(_remaining),
                                style: const TextStyle(
                                  color: Color(0xFF56CCF2),
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white.withValues(alpha: 0.85),
                      size: 20,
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

class CompactVerseCard extends StatelessWidget {
  final DailyVerse verse;
  const CompactVerseCard({required this.verse});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final primary = cs.primary;
    final onSurface = cs.onSurface;
    final radius = BorderRadius.circular(AppDimensions.radiusLg);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.alphaBlend(primary.withValues(alpha: 0.20), theme.cardColor),
            theme.cardColor,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: radius,
        border: Border.all(
          color: primary.withValues(alpha: 0.50),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.18),
            blurRadius: 16,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: theme.brightness == Brightness.dark ? 0.72 : 0.24,
                  child: Image.asset(
                    'assets/images/ayah_mushaf_bg.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomLeft,
                  ),
                ),
              ),
            ),
            // طبقة تعتيم خفيفة بلون الثيم فوق الصورة لتحسين قراءة النص
            // دون إخفاء الصورة.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: theme.scaffoldBackgroundColor.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.28 : 0.10,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                children: [
                  _GlowingCardHeader(
                    icon: Icons.menu_book_rounded,
                    title: AppLocalizations.of(context)!.quranVerseOfDay,
                    primary: primary,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '﴿ ${verse.arabic} ﴾',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      // Ivory white on dark cards (approved preview); dark
                      // text stays readable on light themes.
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFFFFF8E7)
                          : onSurface,
                      fontFamily: 'UthmanicHafs',
                      fontSize: 19,
                      height: 1.85,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '— سورة ${verse.surah}، الآية ${verse.ayah}',
                    style: TextStyle(
                      color: onSurface.withValues(alpha: 0.65),
                      fontFamily: 'Amiri',
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _CardActions(
                    text:
                        '﴿ ${verse.arabic} ﴾\nسورة ${verse.surah}، الآية ${verse.ayah}',
                    bookmarkKey: '${verse.surah}:${verse.ayah}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactHadithCard extends StatelessWidget {
  final DailyHadith hadith;
  const _CompactHadithCard({required this.hadith});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final primary = cs.primary;
    final onSurface = cs.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);
    final radius = BorderRadius.circular(AppDimensions.radiusLg);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color.alphaBlend(primary.withValues(alpha: 0.20), theme.cardColor),
            theme.cardColor,
          ],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: radius,
        border: Border.all(
          color: primary.withValues(alpha: 0.50),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.18),
            blurRadius: 16,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: theme.brightness == Brightness.dark ? 0.72 : 0.24,
                  child: Image.asset(
                    'assets/images/hadith_mosque_bg.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomLeft,
                  ),
                ),
              ),
            ),
            // طبقة تعتيم خفيفة بلون الثيم فوق الصورة لتحسين قراءة النص
            // دون إخفاء الصورة.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: theme.scaffoldBackgroundColor.withValues(
                    alpha: theme.brightness == Brightness.dark ? 0.28 : 0.10,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                children: [
                  _GlowingCardHeader(
                    icon: Icons.mosque_rounded,
                    title:
                        '${AppLocalizations.of(context)!.hadithDailyHadith.split('—').first.trim()} — ${hadith.number}',
                    primary: primary,
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.sm, vertical: 3),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.12),
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusFull),
                      border: Border.all(
                        color: primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      hadith.source,
                      style: TextStyle(
                        color: mutedText,
                        fontFamily: 'Inter',
                        fontSize: 9,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'عن ${hadith.narrator} رضي الله عنه قال:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: onSurface.withValues(alpha: 0.85),
                      fontFamily: 'Amiri',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '«${hadith.arabic}»',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      color: theme.brightness == Brightness.dark
                          ? const Color(0xFFFFF8E7)
                          : onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 1,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          primary.withValues(alpha: 0.35),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hadith.translation,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: mutedText,
                      fontFamily: 'Inter',
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _CardActions(
                    text:
                        '«${hadith.arabic}»\nعن ${hadith.narrator} رضي الله عنه — ${hadith.source}',
                    bookmarkKey: 'hadith:${hadith.number}',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowingCardHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color primary;

  const _GlowingCardHeader({
    required this.icon,
    required this.title,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  primary.withValues(alpha: 0.55),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Icon(icon, color: primary, size: 14),
        const SizedBox(width: 5),
        Text(
          title,
          style: TextStyle(
            color: primary,
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primary.withValues(alpha: 0.55),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// أزرار نسخ ومشاركة وحفظ لبطاقتي آية اليوم وحديث اليوم.
class _CardActions extends StatelessWidget {
  final String text;
  final String bookmarkKey;
  const _CardActions({required this.text, required this.bookmarkKey});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _GlassActionPill(
          tooltip: 'حفظ في الإشارات',
          icon: Icons.bookmark_add_outlined,
          primary: primary,
          onTap: () async {
            await LocalStorage().addBookmark(bookmarkKey);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context)!.savedToBookmarks,
                    style: const TextStyle(fontFamily: 'Amiri'),
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        ),
        const SizedBox(width: 12),
        _GlassActionPill(
          tooltip: 'مشاركة',
          icon: Icons.share_rounded,
          primary: primary,
          onTap: () => Share.share(text),
        ),
        const SizedBox(width: 12),
        _GlassActionPill(
          tooltip: 'نسخ',
          icon: Icons.copy_rounded,
          primary: primary,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context)!.copied,
                    style: const TextStyle(fontFamily: 'Amiri'),
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
        ),
      ],
    );
  }
}

class _GlassActionPill extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color primary;
  final VoidCallback onTap;

  const _GlassActionPill({
    required this.tooltip,
    required this.icon,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: primary.withValues(alpha: 0.16),
          border: Border.all(
            color: primary.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: Icon(icon, color: primary, size: 16),
            ),
          ),
        ),
      ),
    );
  }
}

/// مواقيت اليوم كلها مع المدينة وطريقة الحساب، تحت بطاقة الصلاة القادمة.
class _TodayPrayerStrip extends ConsumerWidget {
  final PrayerScheduleModel schedule;
  const _TodayPrayerStrip({required this.schedule});

  String _fmt(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final times = <(String, DateTime, IconData)>[
      ('الفجر', schedule.fajr, Icons.wb_twilight_rounded),
      ('الشروق', schedule.sunrise, Icons.wb_sunny_outlined),
      ('الظهر', schedule.dhuhr, Icons.wb_sunny_rounded),
      ('العصر', schedule.asr, Icons.wb_cloudy_rounded),
      ('المغرب', schedule.maghrib, Icons.nights_stay_outlined),
      ('العشاء', schedule.isha, Icons.bedtime_rounded),
    ];
    final methodId = LocalStorage()
        .getString('prayer_calc_method', defaultValue: 'egyptian');
    final methodName = kPrayerCalcMethods
        .firstWhere((m) => m.id == methodId,
            orElse: () => kPrayerCalcMethods.first)
        .nameAr;
    return GestureDetector(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.alphaBlend(
                cs.primary.withValues(alpha: 0.14),
                theme.cardColor,
              ),
              theme.cardColor,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
              color: cs.primary.withValues(alpha: 0.16),
              blurRadius: 14,
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                for (final (name, time, icon) in times)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final isNext = name == schedule.nextPrayerName;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 280),
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(
                            vertical: 1,
                            horizontal: 2,
                          ),
                          decoration: isNext
                              ? BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      cs.primary.withValues(alpha: 0.34),
                                      cs.primary.withValues(alpha: 0.14),
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: cs.primary,
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: cs.primary.withValues(alpha: 0.42),
                                      blurRadius: 12,
                                    ),
                                  ],
                                )
                              : null,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isNext
                                      ? Colors.white
                                      : cs.onSurface.withValues(alpha: 0.72),
                                  fontFamily: 'Amiri',
                                  fontSize: 10,
                                  fontWeight: isNext
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Icon(
                                icon,
                                size: 12.5,
                                color: isNext
                                    ? const Color(0xFF56CCF2)
                                    : const Color(0xFFF5C242),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                _fmt(time),
                                style: TextStyle(
                                  color: isNext ? Colors.white : cs.onSurface,
                                  fontFamily: 'Inter',
                                  fontSize: 11,
                                  fontWeight: isNext
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              if (isNext) ...[
                                const SizedBox(height: 1),
                                Container(
                                  width: 24,
                                  height: 2.5,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF56CCF2),
                                    borderRadius: BorderRadius.circular(2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF56CCF2)
                                            .withValues(alpha: 0.8),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 1),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    cs.primary.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            const SizedBox(height: 1),
            FutureBuilder(
              future: ref.read(locationServiceProvider).getSelectedCity(),
              builder: (context, snap) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 11,
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${snap.data?.displayName ?? 'الموقع الحالي'} • $methodName',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.6),
                      fontFamily: 'Amiri',
                      fontSize: 9.5,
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
}

// ============================================================================
// SECTION A: EDITABLE & REORDERABLE PINNED SHORTCUTS («اختصاراتي السريعة»)
// ============================================================================

class _PinnedShortcutsSection extends StatefulWidget {
  const _PinnedShortcutsSection();

  @override
  State<_PinnedShortcutsSection> createState() => _PinnedShortcutsSectionState();
}

class _PinnedShortcutsSectionState extends State<_PinnedShortcutsSection> {
  static const String _storageKey = 'home_pinned_services';
  final LocalStorage _storage = LocalStorage();
  late List<String> _pinnedIds;

  @override
  void initState() {
    super.initState();
    _pinnedIds = _loadPinnedIds();
  }

  List<String> _loadPinnedIds() {
    final raw = _storage.getString(_storageKey);
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final valid = decoded
              .map((e) => e.toString())
              .where((id) => findExploreServiceById(id) != null)
              .toList();
          if (valid.isNotEmpty) return valid;
        }
      } catch (_) {}
    }
    return List<String>.from(kDefaultHomeServiceIds);
  }

  Future<void> _savePinnedIds() async {
    await _storage.saveString(_storageKey, jsonEncode(_pinnedIds));
  }

  List<ExploreServiceItem> get _pinnedServices {
    return _pinnedIds
        .map(findExploreServiceById)
        .whereType<ExploreServiceItem>()
        .toList();
  }

  void _openCustomizeSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final services = _pinnedServices;

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.78,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Row(
                      children: [
                        Icon(Icons.tune_rounded, color: primary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تخصيص الشاشة الرئيسية',
                            style: TextStyle(
                              color: onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'تم',
                            style: TextStyle(
                              color: primary,
                              fontFamily: 'Amiri',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'اسحب لترتيب الاختصارات أو أزل ما لا تحتاجه',
                        style: TextStyle(
                          color: mutedText,
                          fontFamily: 'Amiri',
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: services.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد اختصارات حالياً — أضف خدمة من الأسفل',
                              style: TextStyle(
                                color: mutedText,
                                fontFamily: 'Amiri',
                                fontSize: 15,
                              ),
                            ),
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            itemCount: services.length,
                            onReorderItem: (oldIndex, newIndex) {
                              final moved = _pinnedIds.removeAt(oldIndex);
                              _pinnedIds.insert(newIndex, moved);
                              _savePinnedIds();
                              setSheetState(() {});
                              if (mounted) setState(() {});
                            },
                            itemBuilder: (context, index) {
                              final item = services[index];
                              return Container(
                                key: ValueKey(item.id),
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: theme.cardColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: primary.withValues(alpha: 0.2)),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                                  leading: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          item.color.withValues(alpha: 0.22),
                                          item.color.withValues(alpha: 0.08),
                                        ],
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: item.color.withValues(alpha: 0.45),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Icon(item.icon, color: item.color, size: 20),
                                  ),
                                  title: Text(
                                    item.localizedName(AppLocalizations.of(context)!),
                                    style: TextStyle(
                                      color: onSurface,
                                      fontFamily: 'Amiri',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.localizedDetail(AppLocalizations.of(context)!),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: mutedText,
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          color: Color(0xFFEF4444),
                                          size: 22,
                                        ),
                                        tooltip: 'إزالة',
                                        onPressed: () {
                                          _pinnedIds.remove(item.id);
                                          _savePinnedIds();
                                          setSheetState(() {});
                                          if (mounted) setState(() {});
                                        },
                                      ),
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: Icon(
                                          Icons.drag_handle,
                                          color: mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _openAddServiceSheet(
                          onAdded: () {
                            setSheetState(() {});
                            if (mounted) setState(() {});
                          },
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: const Text(
                          'إضافة خدمة من استكشف +',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
  }

  void _openAddServiceSheet({required VoidCallback onAdded}) {
    final searchCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);

        return StatefulBuilder(
          builder: (ctx, setAddState) {
            final q = searchCtrl.text.trim();
            final remaining = kAllExploreServices.where((s) {
              if (_pinnedIds.contains(s.id)) return false;
              if (q.isEmpty) return true;
              final l10n = AppLocalizations.of(ctx)!;
              return s.name.contains(q) || s.detail.contains(q) || s.localizedName(l10n).toLowerCase().contains(q.toLowerCase()) || s.localizedDetail(l10n).toLowerCase().contains(q.toLowerCase());
            }).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.78,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    child: Row(
                      children: [
                        Icon(Icons.add_circle_outline_rounded, color: primary, size: 22),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'إضافة خدمة من استكشف',
                            style: TextStyle(
                              color: onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close, color: mutedText),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setAddState(() {}),
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن خدمة لإضافتها...',
                        hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 15),
                        prefixIcon: Icon(Icons.search, color: primary),
                        filled: true,
                        fillColor: theme.cardColor,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: primary.withValues(alpha: 0.25)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: remaining.isEmpty
                        ? Center(
                            child: Text(
                              'لا توجد خدمات إضافية مطابقة',
                              style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 15),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            itemCount: remaining.length,
                            itemBuilder: (context, index) {
                              final item = remaining[index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                decoration: BoxDecoration(
                                  color: theme.cardColor,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: primary.withValues(alpha: 0.18)),
                                ),
                                child: ListTile(
                                  onTap: () {
                                    _pinnedIds.add(item.id);
                                    _savePinnedIds();
                                    onAdded();
                                    setAddState(() {});
                                  },
                                  leading: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          item.color.withValues(alpha: 0.22),
                                          item.color.withValues(alpha: 0.08),
                                        ],
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                      ),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: item.color.withValues(alpha: 0.45),
                                        width: 1.1,
                                      ),
                                    ),
                                    child: Icon(item.icon, color: item.color, size: 20),
                                  ),
                                  title: Text(
                                    item.localizedName(AppLocalizations.of(context)!),
                                    style: TextStyle(
                                      color: onSurface,
                                      fontFamily: 'Amiri',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.localizedDetail(AppLocalizations.of(context)!),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: mutedText,
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                    ),
                                  ),
                                  trailing: Icon(Icons.add_circle_rounded, color: primary, size: 24),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(searchCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final services = _pinnedServices;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'اختصاراتي السريعة',
              style: TextStyle(
                color: primary,
                fontFamily: 'Amiri',
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            GestureDetector(
              onTap: _openCustomizeSheet,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  border: Border.all(color: primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.tune_rounded, color: primary, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      'تعديل',
                      style: TextStyle(
                        color: primary,
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.xs),
        if (services.isEmpty)
          GestureDetector(
            onTap: _openCustomizeSheet,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppDimensions.md),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Center(
                child: Text(
                  'اضغط لإضافة اختصاراتك المفضلة من استكشف +',
                  style: TextStyle(
                    color: onSurface.withValues(alpha: 0.7),
                    fontFamily: 'Amiri',
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: services.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, index) {
              final item = services[index];
              return GestureDetector(
                onTap: () => context.push(item.route),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  decoration: BoxDecoration(
                    color: cardBg,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                    border: Border.all(color: primary.withValues(alpha: 0.22)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              item.color.withValues(alpha: 0.22),
                              item.color.withValues(alpha: 0.08),
                            ],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: item.color.withValues(alpha: 0.45),
                            width: 1.1,
                          ),
                        ),
                        child: Icon(item.icon, color: item.color, size: 20),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.localizedName(AppLocalizations.of(context)!),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: onSurface,
                          fontFamily: 'Amiri',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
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
}

// ============================================================================
// SECTION B: FAVORITES («مفضلاتي» — القارئ / الكتاب / السورة)
// ============================================================================

class _FavoritesSection extends StatefulWidget {
  const _FavoritesSection();

  @override
  State<_FavoritesSection> createState() => _FavoritesSectionState();
}

class _FavoritesSectionState extends State<_FavoritesSection> {
  final LocalStorage _storage = LocalStorage();
  final BookRepository _bookRepo = BookRepository();

  late String _favReciterName;
  late String _favReciterCode;
  late String _favBookId;
  late String _favBookTitle;
  late String _favSurahNum;
  late String _favSurahName;
  late String _favSurahPage;

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  void _loadFavorites() {
    _favReciterName = _storage.getString('fav_reciter_name', defaultValue: 'أبو بكر الشاطري');
    _favReciterCode = _storage.getString('fav_reciter_code', defaultValue: 'shatri');
    _favBookId = _storage.getString('fav_book_id', defaultValue: '2');
    _favBookTitle = _storage.getString('fav_book_title', defaultValue: 'صحيح البخاري');
    _favSurahNum = _storage.getString('fav_surah_num', defaultValue: '18');
    _favSurahName = _storage.getString('fav_surah_name', defaultValue: 'الكهف');
    _favSurahPage = _storage.getString('fav_surah_page', defaultValue: '293');
  }

  void _openChangeFavoritesMenu() {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final onSurface = theme.colorScheme.onSurface;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'تغيير مفضلاتي',
              style: TextStyle(
                color: primary,
                fontFamily: 'Amiri',
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.headphones_rounded, color: Color(0xFF3B82F6)),
              title: Text('القارئ المفضل', style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700)),
              subtitle: Text(_favReciterName, style: TextStyle(color: onSurface.withValues(alpha: 0.65), fontFamily: 'Amiri', fontSize: 13)),
              trailing: Icon(Icons.chevron_left, color: primary),
              onTap: () {
                Navigator.pop(ctx);
                _pickReciter();
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded, color: Color(0xFFD97706)),
              title: Text('الكتاب المفضل', style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700)),
              subtitle: Text(_favBookTitle, style: TextStyle(color: onSurface.withValues(alpha: 0.65), fontFamily: 'Amiri', fontSize: 13)),
              trailing: Icon(Icons.chevron_left, color: primary),
              onTap: () {
                Navigator.pop(ctx);
                _pickBook();
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_stories_rounded, color: Color(0xFF10B981)),
              title: Text('السورة المفضلة', style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.w700)),
              subtitle: Text('سورة $_favSurahName', style: TextStyle(color: onSurface.withValues(alpha: 0.65), fontFamily: 'Amiri', fontSize: 13)),
              trailing: Icon(Icons.chevron_left, color: primary),
              onTap: () {
                Navigator.pop(ctx);
                _pickSurah();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _pickReciter() {
    final searchCtrl = TextEditingController();
    final entries = QuranAudio.reciters.entries.toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchCtrl.text.trim();
            final filtered = q.isEmpty
                ? entries
                : entries.where((e) => e.key.contains(q)).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Text(
                      'اختر القارئ المفضل',
                      style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن قارئ...',
                        hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri'),
                        prefixIcon: Icon(Icons.search, color: primary),
                        filled: true,
                        fillColor: theme.cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: filtered.length,
                      itemBuilder: (_, index) {
                        final entry = filtered[index];
                        final selected = entry.value.code == _favReciterCode;
                        return ListTile(
                          leading: Icon(
                            Icons.headphones_rounded,
                            color: selected ? primary : const Color(0xFF3B82F6),
                          ),
                          title: Text(
                            entry.key,
                            style: TextStyle(
                              color: selected ? primary : onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 16,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            entry.value.riwayah,
                            style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 12),
                          ),
                          trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
                          onTap: () async {
                            await _storage.saveString('fav_reciter_name', entry.key);
                            await _storage.saveString('fav_reciter_code', entry.value.code);
                            if (mounted) {
                              setState(() {
                                _favReciterName = entry.key;
                                _favReciterCode = entry.value.code;
                              });
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(searchCtrl.dispose);
  }

  Future<void> _pickBook() async {
    final searchCtrl = TextEditingController();
    final booksFuture = _bookRepo.loadBooksMeta();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Text(
                      'اختر الكتاب المفضل',
                      style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'ابحث في المكتبة الإسلامية...',
                        hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri'),
                        prefixIcon: Icon(Icons.search, color: primary),
                        filled: true,
                        fillColor: theme.cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>>(
                      future: booksFuture,
                      builder: (_, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return Center(child: CircularProgressIndicator(color: primary));
                        }
                        final books = snapshot.data ?? [];
                        final q = searchCtrl.text.trim();
                        final filtered = q.isEmpty
                            ? books
                            : books.where((b) {
                                final title = (b['title'] ?? '').toString();
                                final author = (b['author'] ?? '').toString();
                                return title.contains(q) || author.contains(q);
                              }).toList();

                        if (filtered.isEmpty) {
                          return Center(
                            child: Text('لا توجد كتب مطابقة', style: TextStyle(color: mutedText, fontFamily: 'Amiri')),
                          );
                        }

                        return ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          itemCount: filtered.length,
                          itemBuilder: (_, index) {
                            final book = filtered[index];
                            final id = (book['id'] ?? '').toString();
                            final title = (book['title'] ?? 'كتاب').toString();
                            final author = (book['author'] ?? '').toString();
                            final selected = id == _favBookId;

                            return ListTile(
                              leading: Icon(
                                Icons.menu_book_rounded,
                                color: selected ? primary : const Color(0xFFD97706),
                              ),
                              title: Text(
                                title,
                                style: TextStyle(
                                  color: selected ? primary : onSurface,
                                  fontFamily: 'Amiri',
                                  fontSize: 15,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                              subtitle: author.isNotEmpty
                                  ? Text(
                                      author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 12),
                                    )
                                  : null,
                              trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
                              onTap: () async {
                                await _storage.saveString('fav_book_id', id);
                                await _storage.saveString('fav_book_title', title);
                                if (mounted) {
                                  setState(() {
                                    _favBookId = id;
                                    _favBookTitle = title;
                                  });
                                }
                                if (ctx.mounted) Navigator.pop(ctx);
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    searchCtrl.dispose();
  }

  void _pickSurah() {
    final searchCtrl = TextEditingController();
    final surahs = Quran.surahs;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);

        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final q = searchCtrl.text.trim();
            final filtered = q.isEmpty
                ? surahs
                : surahs.where((s) => s.nameArabic.contains(q) || '${s.number}'.contains(q)).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: primary.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Text(
                      'اختر السورة المفضلة',
                      style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setSheetState(() {}),
                      textDirection: TextDirection.rtl,
                      style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن سورة...',
                        hintStyle: TextStyle(color: mutedText, fontFamily: 'Amiri'),
                        prefixIcon: Icon(Icons.search, color: primary),
                        filled: true,
                        fillColor: theme.cardColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: filtered.length,
                      itemBuilder: (_, index) {
                        final surah = filtered[index];
                        final selected = '${surah.number}' == _favSurahNum;
                        return ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: primary.withValues(alpha: 0.14),
                            child: Text(
                              '${surah.number}',
                              style: TextStyle(color: primary, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                          title: Text(
                            surah.nameArabic,
                            style: TextStyle(
                              color: selected ? primary : onSurface,
                              fontFamily: 'Amiri',
                              fontSize: 16,
                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            'صفحة ${surah.startPage}',
                            style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 12),
                          ),
                          trailing: selected ? Icon(Icons.check_circle, color: primary) : null,
                          onTap: () async {
                            final numStr = '${surah.number}';
                            final pageStr = '${surah.startPage}';
                            await _storage.saveString('fav_surah_num', numStr);
                            await _storage.saveString('fav_surah_name', surah.nameArabic);
                            await _storage.saveString('fav_surah_page', pageStr);
                            if (mounted) {
                              setState(() {
                                _favSurahNum = numStr;
                                _favSurahName = surah.nameArabic;
                                _favSurahPage = pageStr;
                              });
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(searchCtrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'مفضلاتي',
              style: TextStyle(
                color: primary,
                fontFamily: 'Amiri',
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            GestureDetector(
              onTap: _openChangeFavoritesMenu,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  border: Border.all(color: primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_rounded, color: primary, size: 13),
                    const SizedBox(width: 4),
                    Text(
                      'تغيير',
                      style: TextStyle(
                        color: primary,
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.xs),
        Row(
          children: [
            Expanded(
              child: _FavoriteCard(
                label: 'القارئ المفضل',
                value: _favReciterName,
                icon: Icons.headphones_rounded,
                color: const Color(0xFF3B82F6),
                onTap: () => context.push('/surah-audio'),
                onLongPress: _pickReciter,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _FavoriteCard(
                label: 'الكتاب المفضل',
                value: _favBookTitle,
                icon: Icons.menu_book_rounded,
                color: const Color(0xFFD97706),
                onTap: () => context.push('/book-reader/$_favBookId'),
                onLongPress: _pickBook,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _FavoriteCard(
                label: 'السورة المفضلة',
                value: _favSurahName,
                icon: Icons.auto_stories_rounded,
                color: const Color(0xFF10B981),
                onTap: () => context.push('/mushaf?page=$_favSurahPage'),
                onLongPress: _pickSurah,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _FavoriteCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          border: Border.all(color: primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withValues(alpha: 0.22),
                    color.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.45), width: 1.1),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: mutedText,
                fontFamily: 'Amiri',
                fontSize: 10.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: onSurface,
                fontFamily: 'Amiri',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AyahCardBackdropPainter extends CustomPainter {
  final Color primary;

  const _AyahCardBackdropPainter({required this.primary});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Ambient luminous bloom in top-right corner
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.75),
        radius: 0.9,
        colors: [
          primary.withValues(alpha: 0.24),
          primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), glowPaint);

    // 2. Decorative open Mushaf & geometric medallion silhouette in bottom-left
    final mushafFill = Paint()
      ..color = primary.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    final mushafStroke = Paint()
      ..color = primary.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.save();
    canvas.translate(-12, size.height - 62);
    canvas.rotate(-0.22);

    // Left page of open Mushaf
    final leftPage = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 56, 72),
      const Radius.circular(6),
    );
    canvas.drawRRect(leftPage, mushafFill);
    canvas.drawRRect(leftPage, mushafStroke);

    // Right page of open Mushaf
    final rightPage = RRect.fromRectAndRadius(
      const Rect.fromLTWH(56, 0, 56, 72),
      const Radius.circular(6),
    );
    canvas.drawRRect(rightPage, mushafFill);
    canvas.drawRRect(rightPage, mushafStroke);

    // Ornate medallion circles on cover
    canvas.drawCircle(const Offset(28, 36), 14, mushafStroke);
    canvas.drawCircle(const Offset(28, 36), 8, mushafStroke);
    canvas.drawCircle(const Offset(84, 36), 14, mushafStroke);
    canvas.drawCircle(const Offset(84, 36), 8, mushafStroke);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AyahCardBackdropPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

class _HadithCardBackdropPainter extends CustomPainter {
  final Color primary;

  const _HadithCardBackdropPainter({required this.primary});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Ambient luminous bloom on left & top-right
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.75, 0.35),
        radius: 0.85,
        colors: [
          primary.withValues(alpha: 0.22),
          primary.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), glowPaint);

    // 2. Atmospheric Mosque dome & minarets silhouette on bottom-left
    final silhouette = Paint()
      ..color = primary.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    final h = size.height;
    final path = Path()
      ..moveTo(0, h)
      ..lineTo(0, h - 38)
      // Tall left minaret
      ..lineTo(14, h - 38)
      ..lineTo(14, h - 98)
      ..lineTo(18, h - 114)
      ..lineTo(22, h - 98)
      ..lineTo(22, h - 42)
      // Main dome
      ..lineTo(32, h - 42)
      ..quadraticBezierTo(54, h - 86, 76, h - 42)
      // Smaller side dome
      ..lineTo(84, h - 42)
      ..quadraticBezierTo(98, h - 64, 112, h - 42)
      // Second slender minaret
      ..lineTo(118, h - 42)
      ..lineTo(118, h - 76)
      ..lineTo(121, h - 88)
      ..lineTo(124, h - 76)
      ..lineTo(124, h - 30)
      ..lineTo(150, h)
      ..close();

    canvas.drawPath(path, silhouette);
  }

  @override
  bool shouldRepaint(covariant _HadithCardBackdropPainter oldDelegate) =>
      oldDelegate.primary != primary;
}




