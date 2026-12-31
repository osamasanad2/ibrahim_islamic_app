import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/di/providers.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/utils/prayer_calculator.dart';
import '../../../core/utils/notification_service.dart';
import '../../profile/presentation/profile_screen.dart' show kDeveloperWhatsApp;
import '../../../generated/app_localizations.dart';

/// صفحة إعدادات داخل التطبيق تجمع ما كان متفرقًا:
/// الإشعارات، المواقيت (مدينة/طريقة حساب/مذهب العصر)، التخزين،
/// مفتاح الذكاء الاصطناعي، الخصوصية والمصادر، المشاركة ومراسلة المطور.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _storage = LocalStorage();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final methodId =
        _storage.getString('prayer_calc_method', defaultValue: 'egyptian');
    final methodName = kPrayerCalcMethods
        .firstWhere((m) => m.id == methodId,
            orElse: () => kPrayerCalcMethods.first)
        .nameAr;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: Text(l.navSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, 'الإشعارات والأذان'),
          _switch(
            context,
            icon: Icons.mosque_rounded,
            title: l.settingsPrayerNotifications,
            value: _storage.isPrayerNotificationEnabled(),
            onChanged: (v) async {
              // الحفظ وحده لا يكفي: التفعيل يحتاج إذنًا وجدولة فعلية،
              // والإيقاف يحتاج إلغاء التنبيهات المجدولة.
              if (v) {
                final result =
                    await NotificationService().requestPrayerPermissions();
                if (!result.notifications) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'إذن الإشعارات مرفوض، فلن يصلك تنبيه الأذان. '
                          'فعّله من إعدادات النظام ثم حاول مجددًا.',
                        ),
                      ),
                    );
                  }
                  return;
                }
              }
              await _storage.setPrayerNotificationEnabled(v);
              if (v) {
                await NotificationService().scheduleAllPrayerNotifications();
              } else {
                await NotificationService().cancelPrayerNotifications();
              }
              setState(() {});
            },
          ),
          _switch(
            context,
            icon: Icons.wb_sunny_rounded,
            title: l.settingsMorningAzkarNotif,
            value: _storage.isAzkarMorningNotificationEnabled(),
            onChanged: (v) async {
              await _storage.setAzkarMorningNotificationEnabled(v);
              setState(() {});
            },
          ),
          _switch(
            context,
            icon: Icons.nights_stay_rounded,
            title: l.settingsEveningAzkarNotif,
            value: _storage.isAzkarEveningNotificationEnabled(),
            onChanged: (v) async {
              await _storage.setAzkarEveningNotificationEnabled(v);
              setState(() {});
            },
          ),
          _switch(
            context,
            icon: Icons.volume_up_rounded,
            title: l.settingsAdhanSound,
            subtitle: l.settingsAdhanSoundDesc,
            value: _storage.getBool('notif_adhan_sound', defaultValue: true),
            onChanged: (v) async {
              await _storage.saveBool('notif_adhan_sound', v);
              await NotificationService().scheduleAllPrayerNotifications();
              setState(() {});
            },
          ),
          for (var i = 0; i < 5; i++)
            _switch(
              context,
              icon: Icons.mosque_outlined,
              title: 'تنبيه صلاة ${NotificationService.prayerNamesAr[i]}',
              value: _storage.getBool(
                  'notif_prayer_${NotificationService.prayerKeys[i]}',
                  defaultValue: true),
              onChanged: (v) async {
                await _storage.saveBool(
                    'notif_prayer_${NotificationService.prayerKeys[i]}', v);
                await NotificationService().scheduleAllPrayerNotifications();
                setState(() {});
              },
            ),
          _tile(
            context,
            icon: Icons.play_circle_rounded,
            title: l.settingsTestAdhan,
            subtitle: l.settingsTestAdhanDesc,
            onTap: () async {
              await NotificationService().requestPermissions();
              await NotificationService().showTestAdhanNotification();
            },
          ),
          _tile(
            context,
            icon: Icons.notifications_active_rounded,
            title: l.settingsAdvancedNotif,
            subtitle: l.settingsAdvancedNotifDesc,
            onTap: () => context.push('/notification-settings'),
          ),
          _section(context, 'مواقيت الصلاة'),
          FutureBuilder<bool>(
            future: ref.read(locationServiceProvider).isAutoGpsEnabled(),
            builder: (context, snap) => _switch(
              context,
              icon: Icons.my_location_rounded,
              title: l.settingsAutoGps,
              subtitle: l.settingsAutoGpsDesc,
              value: snap.data ?? true,
              onChanged: (v) async {
                final service = ref.read(locationServiceProvider);
                if (v) {
                  final result =
                      await service.requestLocationPermission(context);
                  if (result != 'granted') return;
                }
                await service.setAutoGpsEnabled(v);
                ref.invalidate(prayerScheduleProvider);
                await NotificationService().scheduleAllPrayerNotifications();
                setState(() {});
              },
            ),
          ),
          FutureBuilder(
            future: ref.read(locationServiceProvider).getSelectedCity(),
            builder: (context, snap) => _tile(
              context,
              icon: Icons.location_city_rounded,
              title: l.settingsCity,
              subtitle: snap.data?.displayName ?? 'الموقع الحالي (GPS)',
              onTap: () => context.push('/prayer-times'),
            ),
          ),
          _tile(
            context,
            icon: Icons.calculate_rounded,
            title: l.settingsCalcMethod,
            subtitle: methodName,
            onTap: () => _pickMethod(context, methodId),
          ),
          _switch(
            context,
            icon: Icons.schedule_rounded,
            title: l.settingsAsrHanafi,
            subtitle: l.settingsAsrHanafiDesc,
            value: _storage.getBool('prayer_asr_hanafi'),
            onChanged: (v) async {
              await _storage.saveBool('prayer_asr_hanafi', v);
              ref.invalidate(prayerScheduleProvider);
              setState(() {});
            },
          ),
          _section(context, 'التخزين والتنزيلات'),
          _tile(
            context,
            icon: Icons.bookmark_rounded,
            title: l.profileBookmarks,
            subtitle: l.savedBookmarksCount(_storage.getBookmarks().length),
            onTap: () => context.push('/bookmarks'),
          ),
          _tile(
            context,
            icon: Icons.cleaning_services_rounded,
            title: l.settingsClearCache,
            subtitle: l.settingsClearCacheDesc,
            onTap: () {
              PaintingBinding.instance.imageCache.clear();
              PaintingBinding.instance.imageCache.clearLiveImages();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(l.settingsCacheCleared,
                      style: TextStyle(fontFamily: 'Amiri')),
                ),
              );
            },
          ),
          _section(context, 'الذكاء الاصطناعي'),
          _tile(
            context,
            icon: Icons.smart_toy_rounded,
            title: 'مفتاح الذكاء الاصطناعي (BYOK)',
            subtitle: l.settingsAiKeyDesc,
            onTap: () => context.push('/ai-assistant'),
          ),
          _section(context, 'حول التطبيق'),
          _tile(
            context,
            icon: Icons.verified_user_rounded,
            title: l.settingsPrivacySources,
            subtitle: l.settingsPrivacyDesc,
            onTap: () => context.push('/sources'),
          ),
          _tile(
            context,
            icon: Icons.share_rounded,
            title: l.profileShareApp,
            onTap: () => Share.share(
              'تطبيق إبراهيم — رفيقك الديني: مصحف ومواقيت وأذكار وتسميع بالذكاء الاصطناعي',
            ),
          ),
          _tile(
            context,
            icon: Icons.chat_rounded,
            title: l.profileContactDeveloper,
            subtitle: l.profileWhatsApp,
            onTap: () => launchUrl(
              Uri.parse('https://wa.me/$kDeveloperWhatsApp'),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              'إبراهيم — رفيقك الديني',
              style: TextStyle(
                color: cs.primary,
                fontFamily: 'Amiri',
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickMethod(BuildContext context, String current) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'طريقة حساب المواقيت',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final m in kPrayerCalcMethods)
              ListTile(
                title: Text(m.nameAr,
                    style: const TextStyle(fontFamily: 'Amiri')),
                trailing: m.id == current
                    ? Icon(Icons.check_circle,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, m.id),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      await _storage.saveString('prayer_calc_method', picked);
      ref.invalidate(prayerScheduleProvider);
      setState(() {});
    }
  }

  Widget _section(BuildContext context, String title) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        title,
        style: TextStyle(
          color: cs.primary,
          fontFamily: 'Amiri',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Widget child) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: child,
    );
  }

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return _card(
      context,
      ListTile(
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontFamily: 'Amiri')),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(fontFamily: 'Amiri')),
        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
        onTap: onTap,
      ),
    );
  }

  Widget _switch(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return _card(
      context,
      SwitchListTile(
        secondary: Icon(icon),
        title: Text(title, style: const TextStyle(fontFamily: 'Amiri')),
        subtitle: subtitle == null
            ? null
            : Text(subtitle, style: const TextStyle(fontFamily: 'Amiri')),
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
