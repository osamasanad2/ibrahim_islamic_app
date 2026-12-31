import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../storage/local_storage.dart';
import 'prayer_calculator.dart';
import 'cities_data.dart';
import 'location_service.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// للاختبارات فقط: نسخة مستقلة يمكن توريثها بمحاكاة للأذونات والجدولة.
  @visibleForTesting
  NotificationService.forTest();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Future<void> init() async {
    tz.initializeTimeZones();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _notificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {},
    );
  }

  /// هل إذن الإشعارات ممنوح حاليًا؟ على المنصات التي لا تحتاج إذنًا
  /// (أندرويد قبل 13) يعيد true. دون هذا الإذن لا يظهر أي تنبيه أصلًا.
  Future<bool> areNotificationsEnabled() async {
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      return await android.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// طلب إذن الإشعارات (أندرويد 13+) وإذن المنبه الدقيق معًا،
  /// ويعيد حالة كلٍّ منهما لتعرض الواجهة رسالة واضحة عند الرفض.
  /// دون إذن الإشعارات لا يظهر التنبيه، ودون المنبه الدقيق
  /// تُجدول الإشعارات تقريبيًا وقد تتأخر دقائق.
  Future<({bool notifications, bool exactAlarms})>
      requestPrayerPermissions() async {
    final android = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return (notifications: true, exactAlarms: true);
    }
    var notifications = await android.areNotificationsEnabled() ?? true;
    if (!notifications) {
      notifications =
          await android.requestNotificationsPermission() ?? false;
    }
    var exact = await android.canScheduleExactNotifications() ?? false;
    if (notifications && !exact) {
      exact = await android.requestExactAlarmsPermission() ?? false;
    }
    return (notifications: notifications, exactAlarms: exact);
  }

  /// طلب إذن الإشعارات (أندرويد 13+) وإذن المنبه الدقيق،
  /// ويعيد هل المنبه الدقيق متاح؛ بدونه تُجدول الإشعارات تقريبيًا.
  Future<bool> requestPermissions() async {
    final result = await requestPrayerPermissions();
    return result.exactAlarms;
  }

  /// طلب إذن الإشعارات فقط (أندرويد 13+) دون إذن المنبه الدقيق؛
  /// يُستدعى عند أول تشغيل صوتي حتى يظهر تحكم الوسائط في الإشعارات.
  Future<void> requestNotificationPermissionOnly() async {
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (_) {
      // غياب الإذن لا يمنع التشغيل؛ يظهر التحكم في شاشة القفل فقط.
    }
  }

  Future<bool> canScheduleExact() async {
    final android = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await android?.canScheduleExactNotifications() ?? false;
  }

  /// إشعار تجريبي بصوت الأذان ليتأكد المستخدم أن الصوت يعمل.
  Future<void> showTestAdhanNotification() async {
    final storage = LocalStorage();
    final adhan = storage.getBool('notif_adhan_sound', defaultValue: true);
    await _notificationsPlugin.show(
      id: 999,
      title: 'الله أكبر، الله أكبر',
      body: 'إشعار تجريبي — هكذا سيصلك تنبيه وقت الصلاة',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          adhan ? 'prayer_adhan' : 'prayer_times',
          adhan ? 'أذان الصلاة' : 'أوقات الصلاة',
          channelDescription: 'تنبيه دخول وقت الصلاة بصوت التكبير',
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          sound: adhan
              ? const RawResourceAndroidNotificationSound('adhan_takbir')
              : null,
          playSound: true,
        ),
        iOS: const DarwinNotificationDetails(
          presentSound: true,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      ),
    );
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'ibrahim_channel',
      'Ibrahim Notifications',
      importance: Importance.max,
      priority: Priority.high,
    );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    await _notificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: platformDetails,
    );
  }

  static const List<String> prayerKeys = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];
  static const List<String> prayerNamesAr = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  /// جدولة كل صلاة على حدة لسبعة أيام قادمة بمواقيتها الفعلية المتغيرة،
  /// دون تكرار ثابت. تُعاد الجدولة عند فتح التطبيق وتغير المدينة/الموقع/
  /// الإعدادات، فتُحترم تغيرات التوقيت الصيفي والسفر.
  /// يعيد عدد التنبيهات المجدولة فعلًا (0 عند الإيقاف أو الفشل)
  /// حتى لا تفشل الجدولة بصمت دون أن تعلم الواجهة.
  Future<int> scheduleAllPrayerNotifications() async {
    try {
      final storage = LocalStorage();
      if (!storage.isPrayerNotificationEnabled()) {
        await cancelPrayerNotifications();
        return 0;
      }
      final adhan = storage.getBool('notif_adhan_sound', defaultValue: true);
      final exact = await canScheduleExact();
      final locationService = LocationService();
      final location = await locationService.getCurrentLocation();
      final selected = await locationService.getSelectedCity();
      final methodId = storage.getString('prayer_calc_method',
          defaultValue: selected != null
              ? defaultCalcMethodForCountry(selected.countryCode)
              : 'egyptian');
      final hanafi = storage.getBool('prayer_asr_hanafi');

      await cancelPrayerNotifications();
      var scheduled = 0;
      final now = DateTime.now();
      for (var day = 0; day < 7; day++) {
        final date = DateTime(now.year, now.month, now.day + day);
        final schedule = PrayerCalculator.calculate(
          latitude: location.latitude,
          longitude: location.longitude,
          date: date,
          fajrAngle: selected?.fajrAngle ?? 18.0,
          ishaAngle: selected?.ishaAngle ?? 17.0,
          methodId: methodId,
          hanafiAsr: hanafi,
        );
        final times = [
          schedule.fajr,
          schedule.dhuhr,
          schedule.asr,
          schedule.maghrib,
          schedule.isha,
        ];
        for (var i = 0; i < 5; i++) {
          if (!storage.getBool('notif_prayer_${prayerKeys[i]}',
              defaultValue: true)) {
            continue;
          }
          final wall = times[i];
          // إن اختار المستخدم مدينة بمنطقة زمنية مختلفة عن جهازه،
          // تُفسَّر ساعة الصلاة بتوقيت تلك المدينة لا بتوقيت الجهاز.
          tz.TZDateTime when;
          if (selected != null && selected.timezone.isNotEmpty) {
            try {
              final loc = tz.getLocation(selected.timezone);
              when = tz.TZDateTime(
                  loc, wall.year, wall.month, wall.day, wall.hour, wall.minute);
            } catch (_) {
              when = tz.TZDateTime.from(wall, tz.UTC);
            }
          } else {
            when = tz.TZDateTime.from(wall, tz.UTC);
          }
          if (when.isBefore(tz.TZDateTime.now(tz.UTC))) continue;
          await _notificationsPlugin.zonedSchedule(
            id: 100 + day * 5 + i,
            title: 'الله أكبر، الله أكبر',
            body: 'حان وقت صلاة ${prayerNamesAr[i]}',
            scheduledDate: when,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                adhan ? 'prayer_adhan' : 'prayer_times',
                adhan ? 'أذان الصلاة' : 'أوقات الصلاة',
                channelDescription: 'تنبيه دخول وقت الصلاة بصوت التكبير',
                importance: Importance.max,
                priority: Priority.high,
                category: AndroidNotificationCategory.alarm,
                audioAttributesUsage: AudioAttributesUsage.alarm,
                sound: adhan
                    ? const RawResourceAndroidNotificationSound(
                        'adhan_takbir')
                    : null,
                playSound: true,
              ),
              iOS: const DarwinNotificationDetails(
                presentSound: true,
                interruptionLevel: InterruptionLevel.timeSensitive,
              ),
            ),
            androidScheduleMode: exact
                ? AndroidScheduleMode.exactAllowWhileIdle
                : AndroidScheduleMode.inexactAllowWhileIdle,
          );
          scheduled++;
        }
      }
      return scheduled;
    } catch (e) {
      debugPrint('scheduleAllPrayerNotifications failed: $e');
      return 0;
    }
  }

  Future<void> cancelPrayerNotifications() async {
    for (var id = 10; id < 15; id++) {
      await _notificationsPlugin.cancel(id: id);
    }
    for (var id = 100; id < 135; id++) {
      await _notificationsPlugin.cancel(id: id);
    }
  }

  Future<void> _scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
    required String channelId,
    required String channelName,
    String? soundName,
  }) async {
    final now = DateTime.now();
    var scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    await _notificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.max,
          priority: Priority.high,
          sound: soundName != null
              ? RawResourceAndroidNotificationSound(soundName)
              : null,
          playSound: true,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      // دون إذن المنبه الدقيق ترمي exactAllowWhileIdle استثناءً
      // على أندرويد 14+ فلا يُجدول شيء؛ التقريبي خير من لا شيء.
      androidScheduleMode: await canScheduleExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> scheduleMorningAzkarNotification() async {
    try {
      final location = await LocationService().getCurrentLocation();
      final schedule = PrayerCalculator.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      final sunrise = schedule.sunrise;
      final notifTime = sunrise.add(const Duration(minutes: 30));

      await _scheduleDailyNotification(
        id: 20,
        title: 'أذكار الصباح',
        body: '🌅 قال رسول الله ﷺ: من قال حين يصبح لا إله إلا الله وحده لا شريك له...',
        hour: notifTime.hour,
        minute: notifTime.minute,
        channelId: 'azkar_morning',
        channelName: 'أذكار الصباح',
        soundName: 'azkar_morning',
      );
    } catch (_) {}
  }

  Future<void> scheduleEveningAzkarNotification() async {
    try {
      final location = await LocationService().getCurrentLocation();
      final schedule = PrayerCalculator.calculate(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      final asr = schedule.asr;
      final notifTime = asr.add(const Duration(minutes: 10));

      await _scheduleDailyNotification(
        id: 21,
        title: 'أذكار المساء',
        body: '🌆 قال رسول الله ﷺ: من قال حين يمسي أعوذ بكلمات الله التامات من شر ما خلق...',
        hour: notifTime.hour,
        minute: notifTime.minute,
        channelId: 'azkar_evening',
        channelName: 'أذكار المساء',
        soundName: 'azkar_evening',
      );
    } catch (_) {}
  }

  Future<void> cancelAzkarNotifications() async {
    await _notificationsPlugin.cancel(id: 20);
    await _notificationsPlugin.cancel(id: 21);
  }

  Future<void> scheduleReminderNotifications() async {
    try {
      await _scheduleReminderNotifications();
    } catch (e) {
      debugPrint('scheduleReminderNotifications failed: $e');
    }
  }

  Future<void> _scheduleReminderNotifications() async {
    final exact = await canScheduleExact();
    final now = DateTime.now();
    final rng = Random();

    final reminderMessages = [
      (title: 'ﷺ', body: 'قال رسول الله ﷺ: من صلى عليَّ صلاةً صلى الله عليه بها عشراً'),
      (title: 'ﷺ', body: 'اللهم صلِّ وسلم على نبينا محمد ﷺ'),
      (title: 'ﷺ', body: 'أكثروا من الصلاة عليَّ يوم الجمعة فإن صلاتكم معروضة عليَّ'),
      (title: 'ذكر الله', body: '﴿ الَّذِينَ آمَنُوا وَتَطْمَئِنُّ قُلُوبُهُم بِذِكْرِ اللَّهِ ۗ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ ﴾'),
      (title: 'ذكر الله', body: 'سبحان الله وبحمده، سبحان الله العظيم'),
      (title: 'ذكر الله', body: 'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير'),
      (title: 'استغفار', body: 'أستغفر الله الذي لا إله إلا هو الحي القيوم وأتوب إليه'),
      (title: 'حمد', body: 'الحمد لله الذي بنعمته تتم الصالحات'),
    ];

    for (var i = 0; i < 6; i++) {
      final hour = 9 + rng.nextInt(11);
      final minute = rng.nextInt(60);
      final msg = reminderMessages[rng.nextInt(reminderMessages.length)];
      final scheduledDate = DateTime(now.year, now.month, now.day, hour, minute);

      if (scheduledDate.isBefore(now)) continue;

      await _notificationsPlugin.zonedSchedule(
        id: 30 + i,
        title: msg.title,
        body: msg.body,
        scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'reminders',
            'تذكيرات',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  Future<void> cancelReminderNotifications() async {
    for (var i = 0; i < 6; i++) {
      await _notificationsPlugin.cancel(id: 30 + i);
    }
  }

  Future<void> scheduleAll() async {
    final storage = LocalStorage();

    if (storage.isPrayerNotificationEnabled()) {
      await scheduleAllPrayerNotifications();
    }

    if (storage.isAzkarMorningNotificationEnabled()) {
      await scheduleMorningAzkarNotification();
    }

    if (storage.isAzkarEveningNotificationEnabled()) {
      await scheduleEveningAzkarNotification();
    }

    if (storage.isReminderNotificationEnabled()) {
      await scheduleReminderNotifications();
    }
  }

  Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
  }
}
