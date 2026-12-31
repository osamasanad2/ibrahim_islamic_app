import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/storage/local_storage.dart';
import 'package:ibrahim/core/utils/notification_service.dart';
import 'package:ibrahim/features/notification_settings/presentation/notification_settings_screen.dart';

class _FakeNotificationService extends NotificationService {
  _FakeNotificationService({
    this.notificationsGranted = true,
    this.exactGranted = true,
  }) : super.forTest();

  bool notificationsGranted;
  bool exactGranted;
  int schedulePrayerCalls = 0;
  int cancelPrayerCalls = 0;

  @override
  Future<bool> areNotificationsEnabled() async => notificationsGranted;

  @override
  Future<bool> canScheduleExact() async => exactGranted;

  @override
  Future<({bool notifications, bool exactAlarms})>
      requestPrayerPermissions() async =>
          (notifications: notificationsGranted, exactAlarms: exactGranted);

  @override
  Future<int> scheduleAllPrayerNotifications() async {
    schedulePrayerCalls++;
    return 35;
  }

  @override
  Future<void> cancelPrayerNotifications() async {
    cancelPrayerCalls++;
  }
}

/// تخزين ذاكري: إدخال/إخراج Hive الحقيقي يعلّق داخل زمن الاختبار الوهمي.
class _FakeStorage extends LocalStorage {
  bool prayer = false;
  bool morning = true;
  bool evening = true;
  bool reminder = false;

  @override
  bool isPrayerNotificationEnabled() => prayer;
  @override
  Future<void> setPrayerNotificationEnabled(bool v) async => prayer = v;
  @override
  bool isAzkarMorningNotificationEnabled() => morning;
  @override
  Future<void> setAzkarMorningNotificationEnabled(bool v) async => morning = v;
  @override
  bool isAzkarEveningNotificationEnabled() => evening;
  @override
  Future<void> setAzkarEveningNotificationEnabled(bool v) async => evening = v;
  @override
  bool isReminderNotificationEnabled() => reminder;
  @override
  Future<void> setReminderNotificationEnabled(bool v) async => reminder = v;
}

void main() {
  late _FakeStorage storage;

  setUp(() {
    storage = _FakeStorage();
  });

  Future<void> pumpScreen(
    WidgetTester tester,
    _FakeNotificationService fake,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: NotificationSettingsScreen(
            storage: storage,
            notificationService: fake,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Switch prayerSwitch(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch).first);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('prayer toggle enables, persists and schedules', (tester) async {
    final fake = _FakeNotificationService();
    await pumpScreen(tester, fake);
    expect(prayerSwitch(tester).value, isFalse);

    await tester.tap(find.byType(Switch).first);
    await settle(tester);

    // كان المفتاح يرتد إلى الإيقاف لأن الشاشة لا تُعيد البناء.
    expect(prayerSwitch(tester).value, isTrue);
    expect(storage.isPrayerNotificationEnabled(), isTrue);
    expect(fake.schedulePrayerCalls, 1);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('denied notification permission reverts toggle with message',
      (tester) async {
    final fake = _FakeNotificationService(
      notificationsGranted: false,
      exactGranted: false,
    );
    await pumpScreen(tester, fake);

    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    // شرح عربي قبل طلب الإذن.
    expect(find.text('إذن الإشعارات'), findsOneWidget);
    await tester.tap(find.text('متابعة'));
    await settle(tester);

    expect(prayerSwitch(tester).value, isFalse);
    expect(storage.isPrayerNotificationEnabled(), isFalse);
    expect(fake.schedulePrayerCalls, 0);
    expect(find.textContaining('إذن الإشعارات مرفوض'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('exact alarm denied still enables with inexact fallback note',
      (tester) async {
    final fake = _FakeNotificationService(exactGranted: false);
    await pumpScreen(tester, fake);

    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    await tester.tap(find.text('متابعة'));
    await settle(tester);

    expect(prayerSwitch(tester).value, isTrue);
    expect(storage.isPrayerNotificationEnabled(), isTrue);
    expect(fake.schedulePrayerCalls, 1);
    expect(find.textContaining('المنبه الدقيق'), findsWidgets);
    await tester.pump(const Duration(seconds: 7));
  });

  testWidgets('disabling prayer toggle cancels scheduled notifications',
      (tester) async {
    storage.prayer = true;
    final fake = _FakeNotificationService();
    await pumpScreen(tester, fake);
    expect(prayerSwitch(tester).value, isTrue);

    await tester.tap(find.byType(Switch).first);
    await settle(tester);

    expect(prayerSwitch(tester).value, isFalse);
    expect(storage.isPrayerNotificationEnabled(), isFalse);
    expect(fake.cancelPrayerCalls, 1);
  });
}
