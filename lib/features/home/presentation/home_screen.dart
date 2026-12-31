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

/// ألوان مميزة لبطاقات الرئيسية مشتقة من لون الثيم النشط بإزاحة درجة اللون،
/// فتختلف البطاقات دون أن تخرج عن هوية الثيم في الوضعين الفاتح والداكن.
Color _cardAccent(BuildContext context, double hueShift) {
  final theme = Theme.of(context);
  final hsl = HSLColor.fromColor(theme.colorScheme.primary);
  final shifted = hsl.withHue((hsl.hue + hueShift) % 360);
  final dark = theme.brightness == Brightness.dark;
  return shifted
      .withSaturation((hsl.saturation * 0.85).clamp(0.35, 0.75))
      .withLightness(dark ? 0.72 : 0.38)
      .toColor();
}

/// بطاقة كحلية موحدة بلون بطاقة الثيم كما هي، بلمسة خفيفة فقط:
/// خط علوي رفيع بلون هادئ مميز لكل بطاقة، دون خلفيات ملونة.
BoxDecoration _accentCardDecoration(BuildContext context, Color accent) {
  final theme = Theme.of(context);
  final muted = theme.colorScheme.primary.withValues(alpha: 0.3);
  return BoxDecoration(
    gradient: LinearGradient(
      colors: [
        accent.withValues(alpha: 0.8),
        accent.withValues(alpha: 0.8),
        theme.cardColor,
        theme.cardColor,
      ],
      stops: const [0, 0.025, 0.025, 1],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
    border: Border.all(color: muted),
  );
}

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
                            height: 92, padding: const EdgeInsets.symmetric(vertical: 8, horizontal: AppDimensions.sm),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                              border: Border.all(color: primaryMuted),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.calendar_month, color: primary, size: 14),
                                const SizedBox(height: 2),
                                Text(dayName, style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 11, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text('${today.hDay} $hijriMonth', style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 10)),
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
                            height: 60,
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                            ),
                            child: Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: primary))),
                          ),
                          error: (_, __) => Container(
                            height: 60,
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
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
                  Builder(builder: (context) {
                    final tipAccent = _cardAccent(context, 45);
                    return Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: 6),
                    decoration: _accentCardDecoration(context, tipAccent),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                tipAccent.withValues(alpha: 0.22),
                                tipAccent.withValues(alpha: 0.08),
                              ],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: tipAccent.withValues(alpha: 0.45),
                              width: 1.1,
                            ),
                          ),
                          child: Icon(Icons.auto_awesome_rounded, color: tipAccent, size: 17),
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
                    );
                  }),
                  const SizedBox(height: AppDimensions.xs),

                  // ========== AYAH OF THE DAY (compact) ==========
                  verseAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                    data: (verse) => _CompactVerseCard(verse: verse),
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
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/global-search'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  border: Border.all(color: primaryMuted),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'بحث في القرآن الكريم...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: onSurface.withValues(alpha: 0.6),
                          fontFamily: 'Amiri',
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
    final onPrimary = Colors.white;

    return GestureDetector(
      onTap: () => context.push('/prayer-times'),
      child: Container(
        height: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color.lerp(primary, Colors.black, 0.62) ?? primary,
              Color.lerp(primary, Colors.black, 0.38) ?? primary,
              Color.lerp(primary, Colors.black, 0.12) ?? primary,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          border: Border.all(color: primary.withValues(alpha: 0.5)),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _MosqueSilhouettePainter(onPrimary, widget.schedule.nextPrayerName)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.arrow_back_ios_new, color: onPrimary, size: 14),
                  const Spacer(),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.schedule.nextPrayerName,
                            style: TextStyle(color: onPrimary, fontFamily: 'Amiri', fontSize: 20, fontWeight: FontWeight.w700, height: 1.1),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.mosque, color: onPrimary, size: 18),
                        ],
                      ),
                      Text(
                        'متبقي',
                        style: TextStyle(color: onPrimary.withValues(alpha: 0.85), fontFamily: 'Amiri', fontSize: 11, height: 1.1),
                      ),
                      Text(
                        _formatDuration(_remaining),
                        style: TextStyle(color: onPrimary, fontFamily: 'Inter', fontSize: 22, fontWeight: FontWeight.w700, height: 1.1),
                      ),
                    ],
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

class _CompactVerseCard extends StatelessWidget {
  final DailyVerse verse;
  const _CompactVerseCard({required this.verse});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _cardAccent(context, 140);
    final onSurface = theme.colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sm, vertical: 6),
      decoration: _accentCardDecoration(context, accent),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _CornerOrnamentPainter(accent))),
        Column(
        children: [
          Row(
            children: [
              Expanded(child: Divider(color: accent.withValues(alpha: 0.4))),
              const SizedBox(width: 8),
              Icon(Icons.menu_book, color: accent, size: 13),
              const SizedBox(width: 4),
              Text(AppLocalizations.of(context)!.quranVerseOfDay, style: TextStyle(color: accent, fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: accent.withValues(alpha: 0.4))),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '﴿ ${verse.arabic} ﴾',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 14, height: 1.45, fontWeight: FontWeight.w400),
          ),
          const SizedBox(height: 2),
          Text(
            '— سورة ${verse.surah}، الآية ${verse.ayah}',
            style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.65), fontFamily: 'Amiri', fontSize: 10),
          ),
          _CardActions(accent: accent,
            text: '﴿ ${verse.arabic} ﴾\nسورة ${verse.surah}، الآية ${verse.ayah}',
            bookmarkKey: '${verse.surah}:${verse.ayah}',
          ),
        ],
        ),
      ]),
    );
  }
}

class _CompactHadithCard extends StatelessWidget {
  final DailyHadith hadith;
  const _CompactHadithCard({required this.hadith});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _cardAccent(context, 300);
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sm, vertical: 6),
      decoration: _accentCardDecoration(context, accent),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _CornerOrnamentPainter(accent, prophetMosque: true))),
        Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.chat, color: accent, size: 13),
              const SizedBox(width: 4),
              Text('${AppLocalizations.of(context)!.hadithDailyHadith.split('—').first.trim()} — ${hadith.number}', style: TextStyle(color: accent, fontFamily: 'Inter', fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sm, vertical: 2),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
            ),
            child: Text(hadith.source, style: TextStyle(color: mutedText, fontFamily: 'Inter', fontSize: 9)),
          ),
          const SizedBox(height: 4),
          Text(
            'عن ${hadith.narrator} رضي الله عنه قال:',
            textAlign: TextAlign.center,
            style: TextStyle(color: onSurface.withValues(alpha: 0.85), fontFamily: 'Amiri', fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '«${hadith.arabic}»',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 13.5, height: 1.45),
          ),
          const SizedBox(height: 4),
          Container(height: 1, decoration: BoxDecoration(color: accent.withValues(alpha: 0.35))),
          const SizedBox(height: 4),
          Text(
            hadith.translation,
            textAlign: TextAlign.center,
            style: TextStyle(color: mutedText, fontFamily: 'Inter', fontSize: 10.5, height: 1.3),
          ),
          _CardActions(accent: accent,
            text: '«${hadith.arabic}»\nعن ${hadith.narrator} رضي الله عنه — ${hadith.source}',
            bookmarkKey: 'hadith:${hadith.number}',
          ),
        ],
        ),
      ]),
    );
  }
}

/// أزرار نسخ ومشاركة وحفظ لبطاقتي آية اليوم وحديث اليوم.
class _CardActions extends StatelessWidget {
  final String text;
  final String bookmarkKey;
  final Color? accent;
  const _CardActions(
      {required this.text, required this.bookmarkKey, this.accent});

  @override
  Widget build(BuildContext context) {
    final primary = accent ?? Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'نسخ',
          icon: Icon(Icons.copy_rounded, color: primary, size: 16), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context)!.copied,
                      style: TextStyle(fontFamily: 'Amiri')),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          },
        ),
        IconButton(
          tooltip: 'مشاركة',
          icon: Icon(Icons.share_rounded, color: primary, size: 16), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
          onPressed: () => Share.share(text),
        ),
        IconButton(
          tooltip: 'حفظ في الإشارات',
          icon: Icon(Icons.bookmark_add_outlined, color: primary, size: 16), visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
          onPressed: () async {
            await LocalStorage().addBookmark(bookmarkKey);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(AppLocalizations.of(context)!.savedToBookmarks,
                      style: TextStyle(fontFamily: 'Amiri')),
                  duration: Duration(seconds: 2),
                ),
              );
            }
          },
        ),
      ],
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
      ('الشروق', schedule.sunrise, Icons.wb_sunny_rounded),
      ('الظهر', schedule.dhuhr, Icons.light_mode_rounded),
      ('العصر', schedule.asr, Icons.wb_cloudy_rounded),
      ('المغرب', schedule.maghrib, Icons.sunny_snowing),
      ('العشاء', schedule.isha, Icons.nightlight_round),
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: _accentCardDecoration(context, _cardAccent(context, 0)),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final (name, time, icon) in times)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: name == schedule.nextPrayerName
                        ? BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: cs.primary.withValues(alpha: 0.55)),
                          )
                        : null,
                    child: Column(
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          color: name == schedule.nextPrayerName
                              ? cs.primary
                              : cs.onSurface.withValues(alpha: 0.65),
                          fontFamily: 'Amiri',
                          fontSize: 11,
                          fontWeight: name == schedule.nextPrayerName
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      Icon(icon,
                          size: 15,
                          color: name == schedule.nextPrayerName
                              ? cs.primary
                              : cs.onSurface.withValues(alpha: 0.75)),
                      Text(
                        _fmt(time),
                        style: TextStyle(
                          color: name == schedule.nextPrayerName
                              ? cs.primary
                              : cs.onSurface,
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            FutureBuilder(
              future: ref.read(locationServiceProvider).getSelectedCity(),
              builder: (context, snap) => Text(
                '${snap.data?.displayName ?? 'الموقع الحالي'} • $methodName',
                style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.55),
                  fontFamily: 'Amiri',
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.nightlight_round, color: cs.primary, size: 12),
                  const SizedBox(width: 4),
                  Text(
                    'الثلث الأخير من الليل ${_fmt(schedule.lastThirdOfNightStart)} ${schedule.lastThirdOfNightStart.hour < 12 ? 'ص' : 'م'}',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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
                                    item.name,
                                    style: TextStyle(
                                      color: onSurface,
                                      fontFamily: 'Amiri',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.detail,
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
              return s.name.contains(q) || s.detail.contains(q);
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
                                    item.name,
                                    style: TextStyle(
                                      color: onSurface,
                                      fontFamily: 'Amiri',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.detail,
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
                        item.name,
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




/// ظل مسجد وهلال في خلفية بطاقة الصلاة القادمة، بلون الثيم دون توهج.
class _MosqueSilhouettePainter extends CustomPainter {
  final Color color;
  final String prayerName;
  const _MosqueSilhouettePainter(this.color, [this.prayerName = 'الفجر']);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.38);
    final base = size.height;
    // مشهد السماء حسب الصلاة القادمة، بلون الثيم
    final sky = Paint()..color = color.withValues(alpha: 0.9);
    final sunCenter = Offset(size.width * 0.30, base * 0.30);
    switch (prayerName) {
      case 'الشروق':
        canvas.drawCircle(Offset(sunCenter.dx, base * 0.62), 13, sky);
        break;
      case 'الظهر':
        canvas.drawCircle(Offset(sunCenter.dx, base * 0.22), 14, sky);
        break;
      case 'العصر':
        canvas.drawCircle(Offset(sunCenter.dx, base * 0.42), 13,
            Paint()..color = color.withValues(alpha: 0.75));
        break;
      case 'المغرب':
        canvas.drawCircle(Offset(sunCenter.dx, base * 0.70), 13,
            Paint()..color = color.withValues(alpha: 0.8));
        break;
      case 'العشاء':
        for (final star in [
          Offset(size.width * 0.12, base * 0.18),
          Offset(size.width * 0.22, base * 0.34),
          Offset(size.width * 0.40, base * 0.16),
          Offset(size.width * 0.48, base * 0.30),
        ]) {
          canvas.drawCircle(star, 1.8, sky);
        }
        break;
      default: // الفجر: هلال أسفل
        break;
    }
    final path = Path()..moveTo(0, base);
    // مئذنة يسارية
    path.lineTo(size.width * 0.06, base);
    path.lineTo(size.width * 0.06, base * 0.38);
    path.lineTo(size.width * 0.075, base * 0.30);
    path.lineTo(size.width * 0.09, base * 0.38);
    path.lineTo(size.width * 0.09, base * 0.72);
    // قبة وسطى
    path.quadraticBezierTo(size.width * 0.16, base * 0.42,
        size.width * 0.24, base * 0.40);
    path.quadraticBezierTo(size.width * 0.32, base * 0.42,
        size.width * 0.38, base * 0.72);
    // مئذنة يمينية صغيرة
    path.lineTo(size.width * 0.42, base * 0.72);
    path.lineTo(size.width * 0.42, base * 0.48);
    path.lineTo(size.width * 0.435, base * 0.42);
    path.lineTo(size.width * 0.45, base * 0.48);
    path.lineTo(size.width * 0.45, base);
    path.close();
    canvas.drawPath(path, paint);
    // هلال للفجر والعشاء
    if (prayerName != 'الفجر' && prayerName != 'العشاء') return;
    final moon = Paint()..color = color.withValues(alpha: 0.9);
    final center = Offset(size.width * 0.55, base * 0.26);
    canvas.drawCircle(center, 11, moon);
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: center, radius: 11)),
      Path()
        ..addOval(
            Rect.fromCircle(center: center + const Offset(6, -2), radius: 9)),
    );
    canvas.drawPath(crescent, moon);
  }

  @override
  bool shouldRepaint(_MosqueSilhouettePainter old) =>
      old.color != color || old.prayerName != prayerName;
}

/// رسم خفيف في زاوية البطاقة بلون الثيم: مصحف لآية اليوم،
/// والمسجد النبوي بمئذنة وقبة خضراء لحديث اليوم، دون إخفاء النص.
class _CornerOrnamentPainter extends CustomPainter {
  final Color color;
  final bool prophetMosque;
  const _CornerOrnamentPainter(this.color, {this.prophetMosque = false});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fill = Paint()..color = color.withValues(alpha: 0.10);
    if (prophetMosque) {
      final base = size.height - 4;
      // قبة خضراء (لمحة خضراء ممزوجة بلون الثيم)
      final dome = Paint()
        ..color = Color.alphaBlend(
            const Color(0xFF2E7D32).withValues(alpha: 0.35),
            color.withValues(alpha: 0.12));
      final domePath = Path()
        ..moveTo(18, base)
        ..lineTo(18, base - 26)
        ..quadraticBezierTo(20, base - 52, 44, base - 58)
        ..quadraticBezierTo(68, base - 52, 70, base - 26)
        ..lineTo(70, base)
        ..close();
      canvas.drawPath(domePath, dome);
      canvas.drawLine(Offset(44, base - 58), Offset(44, base - 70), stroke);
      canvas.drawCircle(Offset(44, base - 73), 3, stroke);
      // مئذنة
      final minaret = Path()
        ..moveTo(84, base)
        ..lineTo(84, base - 78)
        ..lineTo(89, base - 92)
        ..lineTo(94, base - 78)
        ..lineTo(94, base)
        ..close();
      canvas.drawPath(minaret, fill);
      canvas.drawPath(minaret, stroke);
      canvas.drawLine(Offset(80, base - 62), Offset(98, base - 62), stroke);
    } else {
      // مصحف مفتوح بزخرفة غلاف
      final book = Path()
        ..moveTo(10, size.height - 14)
        ..quadraticBezierTo(38, size.height - 26, 58, size.height - 16)
        ..quadraticBezierTo(78, size.height - 26, 106, size.height - 14)
        ..lineTo(106, size.height - 58)
        ..quadraticBezierTo(78, size.height - 70, 58, size.height - 60)
        ..quadraticBezierTo(38, size.height - 70, 10, size.height - 58)
        ..close();
      canvas.drawPath(book, fill);
      canvas.drawPath(book, stroke);
      canvas.drawLine(Offset(58, size.height - 60),
          Offset(58, size.height - 16), stroke);
      for (var i = 0; i < 3; i++) {
        final y = size.height - 50 + i * 10.0;
        canvas.drawLine(Offset(18, y), Offset(50, y - 4), stroke);
        canvas.drawLine(Offset(66, y - 4), Offset(98, y), stroke);
      }
      canvas.drawCircle(Offset(58, size.height - 38), 7, stroke);
    }
  }

  @override
  bool shouldRepaint(_CornerOrnamentPainter old) =>
      old.color != color || old.prophetMosque != prophetMosque;
}
