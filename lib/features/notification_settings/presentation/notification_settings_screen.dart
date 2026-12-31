import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/utils/notification_service.dart';

class NotificationSettingsScreen extends ConsumerStatefulWidget {
  const NotificationSettingsScreen({
    super.key,
    this.storage,
    this.notificationService,
  });

  /// للاختبارات فقط؛ في التطبيق تُستخدم النسخ الافتراضية.
  final LocalStorage? storage;
  final NotificationService? notificationService;

  @override
  ConsumerState<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends ConsumerState<NotificationSettingsScreen> {
  late final LocalStorage _storage = widget.storage ?? LocalStorage();
  late final NotificationService _notifications =
      widget.notificationService ?? NotificationService();

  // حالة المفاتيح محلية وتُحدَّث فورًا عند الضغط؛ كانت الشاشة
  // Stateless تقرأ التخزين عند البناء فقط ولا تُعيد البناء،
  // فيرتد المفتاح إلى الإيقاف ويبدو التفعيل مستحيلًا.
  late bool _prayerEnabled = _storage.isPrayerNotificationEnabled();
  late bool _morningEnabled = _storage.isAzkarMorningNotificationEnabled();
  late bool _eveningEnabled = _storage.isAzkarEveningNotificationEnabled();
  late bool _reminderEnabled = _storage.isReminderNotificationEnabled();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      appBar: AppBar(
        title: const Text('الإشعارات'),
        backgroundColor: AppColors.navy,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        children: [
          _buildSectionHeader('أوقات الصلاة'),
          _buildToggle(
            icon: Icons.mosque,
            title: 'إشعارات أوقات الصلاة',
            subtitle: 'تنبيه عند دخول وقت كل صلاة',
            value: _prayerEnabled,
            onChanged: (v) => _onPrayerChanged(v),
          ),
          const SizedBox(height: AppDimensions.xl),
          _buildSectionHeader('الأذكار'),
          _buildToggle(
            icon: Icons.wb_sunny_outlined,
            title: 'أذكار الصباح',
            subtitle: 'تنبيه بعد شروق الشمس بأذكار الصباح',
            value: _morningEnabled,
            onChanged: (v) => _onMorningChanged(v),
          ),
          const SizedBox(height: AppDimensions.md),
          _buildToggle(
            icon: Icons.nightlight_round,
            title: 'أذكار المساء',
            subtitle: 'تنبيه بعد صلاة العصر بأذكار المساء',
            value: _eveningEnabled,
            onChanged: (v) => _onEveningChanged(v),
          ),
          const SizedBox(height: AppDimensions.xl),
          _buildSectionHeader('تذكيرات متنوعة'),
          _buildToggle(
            icon: Icons.notifications_active,
            title: 'تذكير بذكر الله والصلاة على النبي',
            subtitle: 'تنبيهات عشوائية خلال اليوم',
            value: _reminderEnabled,
            onChanged: (v) => _onReminderChanged(v),
          ),
        ],
      ),
    );
  }

  Future<void> _onPrayerChanged(bool v) async {
    setState(() => _prayerEnabled = v);
    if (!v) {
      await _storage.setPrayerNotificationEnabled(false);
      await _notifications.cancelPrayerNotifications();
      return;
    }
    if (!await _ensurePermissions()) {
      if (mounted) setState(() => _prayerEnabled = false);
      await _storage.setPrayerNotificationEnabled(false);
      return;
    }
    await _storage.setPrayerNotificationEnabled(true);
    final scheduled = await _notifications.scheduleAllPrayerNotifications();
    if (!mounted) return;
    if (scheduled == 0) {
      _showMessage(
        'فُعّلت الإشعارات، لكن لم تُجدول تنبيهات صلاة؛ '
        'تأكد من تفعيل الصلوات في الإعدادات ومن اختيار المدينة.',
      );
    } else {
      _showMessage(
          'فُعّلت إشعارات أوقات الصلاة، وسيصلك الأذان عند دخول كل وقت.');
    }
  }

  Future<void> _onMorningChanged(bool v) async {
    setState(() => _morningEnabled = v);
    if (!v) {
      await _storage.setAzkarMorningNotificationEnabled(false);
      await _notifications.cancelAzkarNotifications();
      if (_eveningEnabled) {
        await _notifications.scheduleEveningAzkarNotification();
      }
      return;
    }
    if (!await _ensurePermissions()) {
      if (mounted) setState(() => _morningEnabled = false);
      await _storage.setAzkarMorningNotificationEnabled(false);
      return;
    }
    await _storage.setAzkarMorningNotificationEnabled(true);
    await _notifications.scheduleMorningAzkarNotification();
  }

  Future<void> _onEveningChanged(bool v) async {
    setState(() => _eveningEnabled = v);
    if (!v) {
      await _storage.setAzkarEveningNotificationEnabled(false);
      await _notifications.cancelAzkarNotifications();
      if (_morningEnabled) {
        await _notifications.scheduleMorningAzkarNotification();
      }
      return;
    }
    if (!await _ensurePermissions()) {
      if (mounted) setState(() => _eveningEnabled = false);
      await _storage.setAzkarEveningNotificationEnabled(false);
      return;
    }
    await _storage.setAzkarEveningNotificationEnabled(true);
    await _notifications.scheduleEveningAzkarNotification();
  }

  Future<void> _onReminderChanged(bool v) async {
    setState(() => _reminderEnabled = v);
    if (!v) {
      await _storage.setReminderNotificationEnabled(false);
      await _notifications.cancelReminderNotifications();
      return;
    }
    if (!await _ensurePermissions()) {
      if (mounted) setState(() => _reminderEnabled = false);
      await _storage.setReminderNotificationEnabled(false);
      return;
    }
    await _storage.setReminderNotificationEnabled(true);
    await _notifications.scheduleReminderNotifications();
  }

  /// يطلب إذن الإشعارات والمنبه الدقيق بعد شرح عربي واضح.
  /// يعيد true إذا كان إذن الإشعارات ممنوحًا (به يظهر التنبيه)،
  /// ولو رُفض المنبه الدقيق وحده تبقى الجدولة تقريبية مع تنبيه المستخدم.
  Future<bool> _ensurePermissions() async {
    final notificationsOk = await _notifications.areNotificationsEnabled();
    final exactOk = await _notifications.canScheduleExact();
    if (notificationsOk && exactOk) return true;
    if (!mounted) return false;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إذن الإشعارات'),
        content: const Text(
          'ليصلك تنبيه الأذان عند دخول وقت الصلاة يحتاج التطبيق إلى:\n\n'
          '• إذن الإشعارات: حتى يظهر التنبيه على هاتفك.\n'
          '• إذن المنبه الدقيق: حتى يصلك التنبيه في وقته تمامًا '
          'دون تأخير.\n\n'
          'لن تُستخدم هذه الأذونات إلا لتنبيهات الصلاة والأذكار.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
    if (proceed != true) {
      if (mounted) {
        _showMessage('لم تُفعَّل الإشعارات؛ يمكنك تفعيلها متى شئت من هنا.');
      }
      return false;
    }

    final result = await _notifications.requestPrayerPermissions();
    if (!mounted) return result.notifications;
    if (!result.notifications) {
      _showMessage(
        'إذن الإشعارات مرفوض، فلن يصلك أي تنبيه. '
        'فعّله من إعدادات النظام ثم عودة إلى هنا.',
        openSettings: true,
      );
      return false;
    }
    if (!result.exactAlarms) {
      _showMessage(
        'فُعّلت الإشعارات، لكن دون إذن المنبه الدقيق قد يتأخر '
        'التنبيه بضع دقائق. يمكنك تفعيله من إعدادات النظام.',
        openSettings: true,
      );
    }
    return true;
  }

  void _showMessage(String message, {bool openSettings = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        action: openSettings
            ? SnackBarAction(
                label: 'فتح الإعدادات',
                onPressed: () => openAppSettings(),
              )
            : null,
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.md),
      child: Text(
        title,
        style: TextStyle(
          color: AppColors.gold,
          fontFamily: 'Amiri',
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildToggle({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.navyLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.goldMuted),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.gold),
        title: Text(
          title,
          style: const TextStyle(
            color: AppColors.textOnDark,
            fontFamily: 'Amiri',
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: AppColors.textOnDarkMuted,
            fontFamily: 'Inter',
            fontSize: 12,
          ),
        ),
        trailing: Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppColors.gold,
          activeTrackColor: AppColors.goldMuted,
        ),
      ),
    );
  }
}
