import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/di/providers.dart';
import '../../../core/services/recent_activity_service.dart';
import '../../../core/utils/cities_data.dart';
import '../../../core/utils/prayer_calculator.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/utils/quran_audio.dart';
import '../../../core/utils/audio_focus.dart';

final prayerStatusProvider =
    StateNotifierProvider<PrayerStatusNotifier, Map<String, bool>>((ref) {
  return PrayerStatusNotifier();
});

class PrayerStatusNotifier extends StateNotifier<Map<String, bool>> {
  final _storage = LocalStorage();
  final List<String> _prayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

  PrayerStatusNotifier() : super({}) {
    _load();
  }

  void _load() {
    for (final key in _prayerKeys) {
      state = {...state, key: _storage.getPrayerStatus(key)};
    }
  }

  void toggle(String key) {
    final current = _storage.getPrayerStatus(key);
    _storage.savePrayerStatus(key, !current);
    state = {...state, key: !current};
  }
}

class PrayerTimesScreen extends ConsumerWidget {
  const PrayerTimesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheduleAsync = ref.watch(prayerScheduleProvider);
    ref.listen(prayerScheduleProvider, (prev, next) {
      if (prev == null && next.hasValue) {
        recordActivity(
            id: 'prayer-times',
            title: 'مواقيت الصلاة',
            subtitle: 'أوقات الصلاة اليوم',
            route: '/prayer-times',
            icon: '🕌');
      }
    });

    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        backgroundColor: AppColors.navy,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.location_city, color: AppColors.gold),
            tooltip: 'تغيير المدينة',
            onPressed: () => _showCityPicker(context, ref),
          ),
        ],
      ),
      body: scheduleAsync.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: AppColors.gold)),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.location_off,
                  color: AppColors.textOnDarkMuted, size: 48),
              const SizedBox(height: AppDimensions.md),
              const Text('تعذر تحديد موقعك',
                  style: TextStyle(
                      color: AppColors.textOnDark,
                      fontFamily: 'Amiri',
                      fontSize: 20)),
              const SizedBox(height: AppDimensions.md),
              ElevatedButton(
                onPressed: () {
                  _showCityPicker(context, ref);
                },
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.gold),
                child:
                    Text('اختر مدينة', style: TextStyle(color: AppColors.navy)),
              ),
            ],
          ),
        ),
        data: (schedule) => _PrayerTimesBody(schedule: schedule),
      ),
    );
  }

  void _showCityPicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.navyLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          String search = '';
          return DraggableScrollableSheet(
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Text('اختر المدينة',
                          style: TextStyle(
                              color: AppColors.gold,
                              fontFamily: 'Amiri',
                              fontSize: 20,
                              fontWeight: FontWeight.w700)),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close,
                            color: AppColors.textOnDarkMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                        color: AppColors.textOnDark,
                        fontFamily: 'Amiri',
                        fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'ابحث بالعربية أو الإنجليزية في آلاف المدن...',
                      hintStyle: const TextStyle(
                          color: AppColors.textOnDarkMuted,
                          fontFamily: 'Amiri',
                          fontSize: 14),
                      prefixIcon:
                          Icon(Icons.search, color: AppColors.gold, size: 20),
                      filled: true,
                      fillColor: AppColors.navy,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (v) => setState(() => search = v),
                  ),
                ),
                ListTile(
                  leading:
                      Icon(Icons.my_location_rounded, color: AppColors.gold),
                  title: const Text('استخدام موقعي الدقيق (GPS)',
                      style: TextStyle(
                          color: AppColors.textOnDark,
                          fontFamily: 'Amiri',
                          fontSize: 16)),
                  subtitle: const Text('يبقى على جهازك ولا يُرسل لخادم',
                      style: TextStyle(
                          color: AppColors.textOnDarkMuted,
                          fontFamily: 'Amiri',
                          fontSize: 12)),
                  onTap: () async {
                    final service = ref.read(locationServiceProvider);
                    final result = await service.requestLocationPermission(ctx);
                    if (result == 'granted') {
                      await service.setAutoGpsEnabled(true);
                      await service.clearSelectedCity();
                      ref.invalidate(prayerScheduleProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: FutureBuilder<List<CityInfo>>(
                    future: searchCities(search),
                    builder: (ctx, snap) {
                      if (!snap.hasData) {
                        return Center(
                            child: CircularProgressIndicator(
                                color: AppColors.gold));
                      }
                      final results = snap.data!;
                      if (results.isEmpty) {
                        return const Center(
                          child: Text('لا مدينة بهذا الاسم',
                              style: TextStyle(
                                  color: AppColors.textOnDarkMuted,
                                  fontFamily: 'Amiri')),
                        );
                      }
                      return ListView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(8),
                        itemCount: results.length,
                        itemBuilder: (ctx, i) {
                          final city = results[i];
                          return ListTile(
                            dense: true,
                            title: Text(
                              city.displayName,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                  color: AppColors.textOnDark,
                                  fontFamily: 'Amiri',
                                  fontSize: 18),
                            ),
                            subtitle: Text(
                              '${city.nameEn} • ${city.countryCode}${city.timezone.isNotEmpty ? ' • ${city.timezone}' : ''}',
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                  color: AppColors.textOnDarkMuted,
                                  fontSize: 12),
                            ),
                            trailing: Icon(Icons.chevron_left,
                                color: AppColors.goldMuted),
                            onTap: () async {
                              final service = ref.read(locationServiceProvider);
                              await service.setSelectedCity(city);
                              await service.setAutoGpsEnabled(false);
                              await LocalStorage().saveString(
                                'prayer_calc_method',
                                defaultCalcMethodForCountry(city.countryCode),
                              );
                              ref.invalidate(prayerScheduleProvider);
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
      ),
    );
  }
}

class _PrayerTimesBody extends ConsumerStatefulWidget {
  final PrayerScheduleModel schedule;
  const _PrayerTimesBody({required this.schedule});

  @override
  ConsumerState<_PrayerTimesBody> createState() => _PrayerTimesBodyState();
}

class _PrayerTimesBodyState extends ConsumerState<_PrayerTimesBody> {
  bool _permissionAsked = false;
  bool _locationEnabled = false;

  @override
  void initState() {
    super.initState();
    _checkLocation();
  }

  Future<void> _checkLocation() async {
    final status = await Geolocator.checkPermission();
    if (mounted) {
      setState(() => _locationEnabled = status == LocationPermission.always ||
          status == LocationPermission.whileInUse);
    }
  }

  Future<void> _requestLocation() async {
    final service = ref.read(locationServiceProvider);
    final result = await service.requestLocationPermission(context);
    if (mounted) {
      setState(() {
        _permissionAsked = true;
        _locationEnabled = result == 'granted';
      });
      if (result == 'granted') {
        ref.invalidate(prayerScheduleProvider);
      }
    }
  }

  final _adhanPlayer = AudioPlayer();

  Future<void> _playAdhan() async {
    try {
      if (!await AudioFocus()
          .claim('adhan-preview', () => _adhanPlayer.pause())) return;
      await _adhanPlayer.setUrl(AdhanAudio.getAdhanUrl(makkah: true));
      await _adhanPlayer.play();
    } catch (_) {}
  }

  @override
  void dispose() {
    _adhanPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statuses = ref.watch(prayerStatusProvider);

    final prayers = [
      _PrayerEntry('الفجر', 'fajr', widget.schedule.fajr, Icons.brightness_3),
      _PrayerEntry(
          'الشروق', 'sunrise', widget.schedule.sunrise, Icons.wb_sunny),
      _PrayerEntry(
          'الظهر', 'dhuhr', widget.schedule.dhuhr, Icons.wb_sunny_outlined),
      _PrayerEntry('العصر', 'asr', widget.schedule.asr, Icons.cloud),
      _PrayerEntry(
          'المغرب', 'maghrib', widget.schedule.maghrib, Icons.wb_twilight),
      _PrayerEntry(
          'العشاء', 'isha', widget.schedule.isha, Icons.nightlight_round),
    ];

    return ListView(
      padding: const EdgeInsets.all(AppDimensions.lg),
      children: [
        if (!_locationEnabled)
          Container(
            margin: const EdgeInsets.only(bottom: AppDimensions.md),
            padding: const EdgeInsets.all(AppDimensions.md),
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.location_on, color: AppColors.gold, size: 20),
                const SizedBox(width: AppDimensions.sm),
                const Expanded(
                  child: Text('فعّل الموقع للتحديث التلقائي',
                      style: TextStyle(
                          color: AppColors.textOnDark,
                          fontFamily: 'Amiri',
                          fontSize: 14)),
                ),
                TextButton(
                  onPressed: _requestLocation,
                  child: Text('تفعيل',
                      style: TextStyle(
                          color: AppColors.gold,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        _NextPrayerBanner(schedule: widget.schedule, onPlayAdhan: _playAdhan),
        const SizedBox(height: AppDimensions.lg),
        ...prayers.map((p) => _PrayerCard(
              entry: p,
              isActive: widget.schedule.nextPrayerName == p.name,
              isDone: statuses[p.key] ?? false,
              onTap: p.key != 'sunrise'
                  ? () => ref.read(prayerStatusProvider.notifier).toggle(p.key)
                  : null,
              onAdhanTap:
                  widget.schedule.nextPrayerName == p.name ? _playAdhan : null,
            )),
      ],
    );
  }
}

class _PrayerEntry {
  final String name;
  final String key;
  final DateTime time;
  final IconData icon;
  const _PrayerEntry(this.name, this.key, this.time, this.icon);
}

class _NextPrayerBanner extends StatefulWidget {
  final PrayerScheduleModel schedule;
  final VoidCallback? onPlayAdhan;
  const _NextPrayerBanner({required this.schedule, this.onPlayAdhan});

  @override
  State<_NextPrayerBanner> createState() => _NextPrayerBannerState();
}

class _NextPrayerBannerState extends State<_NextPrayerBanner> {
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

  String _fmt(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.navyLight, Color(0xFF1E3A6E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
        border: Border.all(color: AppColors.goldMuted),
      ),
      padding: const EdgeInsets.all(AppDimensions.xl),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('الصلاة القادمة',
                  style: TextStyle(
                      color: AppColors.textOnDarkMuted,
                      fontFamily: 'Inter',
                      fontSize: 12)),
              const SizedBox(width: AppDimensions.md),
              if (widget.onPlayAdhan != null)
                GestureDetector(
                  onTap: widget.onPlayAdhan,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.2),
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusFull),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up, color: AppColors.gold, size: 16),
                        SizedBox(width: 4),
                        Text('أذان',
                            style: TextStyle(
                                color: AppColors.gold,
                                fontFamily: 'Amiri',
                                fontSize: 12)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Text(widget.schedule.nextPrayerName,
              style: TextStyle(
                  color: AppColors.gold,
                  fontFamily: 'Amiri',
                  fontSize: 36,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: AppDimensions.xs),
          Text(_fmt(_remaining),
              style: const TextStyle(
                  color: AppColors.textOnDark,
                  fontFamily: 'Inter',
                  fontSize: 20,
                  letterSpacing: 2)),
        ],
      ),
    );
  }
}

class _PrayerCard extends StatelessWidget {
  final _PrayerEntry entry;
  final bool isActive;
  final bool isDone;
  final VoidCallback? onTap;
  final VoidCallback? onAdhanTap;

  const _PrayerCard(
      {required this.entry,
      required this.isActive,
      required this.isDone,
      this.onTap,
      this.onAdhanTap});

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color borderColor;

    if (isDone) {
      bgColor = AppColors.success.withValues(alpha: 0.1);
      borderColor = AppColors.success.withValues(alpha: 0.4);
    } else if (isActive) {
      bgColor = AppColors.goldMuted;
      borderColor = AppColors.gold;
    } else {
      bgColor = AppColors.navyLight;
      borderColor = AppColors.goldMuted;
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppDimensions.md),
        padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.lg, vertical: AppDimensions.md),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(entry.icon,
                color: isActive ? AppColors.gold : AppColors.textOnDarkMuted,
                size: 22),
            const SizedBox(width: AppDimensions.md),
            Expanded(
              child: Text(entry.name,
                  style: TextStyle(
                    color: isActive ? AppColors.gold : AppColors.textOnDark,
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                  )),
            ),
            Text(
              '${entry.time.hour.toString().padLeft(2, '0')}:${entry.time.minute.toString().padLeft(2, '0')}',
              style: TextStyle(
                color: isActive ? AppColors.gold : AppColors.textOnDark,
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: AppDimensions.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
                child: Text('الآن',
                    style: TextStyle(
                        color: AppColors.navy,
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ],
            if (onAdhanTap != null) ...[
              const SizedBox(width: AppDimensions.sm),
              GestureDetector(
                onTap: onAdhanTap,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.2),
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusFull),
                  ),
                  child: Icon(Icons.volume_up, color: AppColors.gold, size: 18),
                ),
              ),
            ],
            if (isDone) ...[
              const SizedBox(width: AppDimensions.sm),
              const Icon(Icons.check_circle,
                  color: AppColors.success, size: 20),
            ],
          ],
        ),
      ),
    );
  }
}
