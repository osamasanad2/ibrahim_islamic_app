import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/theme/portfolio_themes.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/theme/font_size_provider.dart';
import '../../../core/storage/local_storage.dart';
import '../../../core/services/locale_provider.dart';
import '../../../core/providers/mushaf_style_provider.dart';
import '../../../core/widgets/printed_mushaf_page.dart';

/// رقم واتساب المطور لمراسلته من التطبيق (يُستبدل عند إرسال Dam رقمًا جديدًا).
const String kDeveloperWhatsApp = '00967774561368';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeNotifierProvider);
    final activePaletteId = ref.watch(portfolioPaletteProvider);
    final fontScale = ref.watch(fontScaleNotifierProvider);
    final locale = ref.watch(localeProvider);
    final mushafEdition = ref.watch(mushafStyleProvider);
    final storage = LocalStorage();
    final bookmarks = storage.getBookmarks();
    final quranPage = storage.getQuranPage();
    final spiritualLevel = storage.getSpiritualLevel();

    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('الملف الشخصي'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        child: Column(
          children: [
            _buildProfileHeader(context),
            const SizedBox(height: AppDimensions.xl),
            _buildStatsRow(context, quranPage, bookmarks.length, spiritualLevel),
            const SizedBox(height: AppDimensions.xl),
            _buildPortfolioThemesCard(context, ref, activePaletteId),
            const SizedBox(height: AppDimensions.xl),
            _buildMushafEditionCard(context, ref, mushafEdition),
            const SizedBox(height: AppDimensions.xl),
            _buildMenuSection(context, ref, themeMode, fontScale, locale),
            const SizedBox(height: AppDimensions.xl),
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildMushafEditionCard(
    BuildContext context,
    WidgetRef ref,
    MushafScriptEdition activeEdition,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.menu_book_rounded, color: cs.primary, size: 22),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  'نوع ورسم المصحف',
                  style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                activeEdition.title,
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'يطبق الرسم المختار على المصحف الأساسي ومصحف التجويد ومصحف التسميع',
            style: TextStyle(
              color: onSurface.withValues(alpha: 0.65),
              fontFamily: 'Amiri',
              fontSize: 13,
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          SizedBox(
            height: 235,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: MushafScriptEdition.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final edition = MushafScriptEdition.values[index];
                final isSelected = edition == activeEdition;
                return InkWell(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  onTap: () {
                    ref.read(mushafStyleProvider.notifier).setEdition(edition);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            'تم تفعيل: ${edition.title}',
                            style: const TextStyle(fontFamily: 'Amiri'),
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                  },
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? cs.primary.withValues(alpha: 0.12)
                          : theme.scaffoldBackgroundColor
                              .withValues(alpha: 0.55),
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusMd),
                      border: Border.all(
                        color: isSelected
                            ? cs.primary
                            : cs.outlineVariant.withValues(alpha: 0.45),
                        width: isSelected ? 1.8 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                edition.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isSelected ? cs.primary : onSurface,
                                  fontFamily: 'Amiri',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFF2E9E5B),
                                size: 20,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surface.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: cs.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: edition.isPrinted
                                ? Center(
                                    child: PrintedMushafPage(
                                      pageNumber: 312,
                                      fixedWidth: 104,
                                      tajweedColors: ref.watch(
                                          mushafTajweedColorsProvider),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ﴿١﴾\nٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ ﴿٢﴾',
                                textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: edition.fontFamily,
                                        fontSize: 15,
                                        height: 1.65,
                                        color: onSurface,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          edition.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: onSurface.withValues(alpha: 0.65),
                            fontFamily: 'Amiri',
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              Icon(Icons.colorize_rounded, color: cs.primary, size: 20),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  'إظهار ألوان التجويد',
                  style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(
                value: ref.watch(mushafTajweedColorsProvider),
                activeThumbColor: const Color(0xFF2E9E5B),
                onChanged: (v) => ref
                    .read(mushafTajweedColorsProvider.notifier)
                    .setEnabled(v),
              ),
            ],
          ),
          Text(
            'ألوان تعليمية لأحكام التجويد تظهر فورًا في الطبعة المطبوعة ومصحف التجويد',
            style: TextStyle(
              color: onSurface.withValues(alpha: 0.65),
              fontFamily: 'Amiri',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final mutedText = theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.all(AppDimensions.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cardBg, Color.lerp(cardBg, primary, 0.16) ?? cardBg],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(color: primary, width: 2),
            ),
            child: Center(
              child: Icon(Icons.person, color: primary, size: 44),
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          Text('المستخدم', style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 24, fontWeight: FontWeight.w700)),
          Text('حساب محلي', style: TextStyle(color: mutedText, fontFamily: 'Inter', fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildStatsRow(BuildContext context, int quranPage, int bookmarkCount, int spiritualLevel) {
    return Row(
      children: [
        _buildStatCard(context, 'صفحات القرآن', '$quranPage/604', Icons.menu_book),
        const SizedBox(width: AppDimensions.md),
        _buildStatCard(context, 'الإشارات', '$bookmarkCount', Icons.bookmark),
        const SizedBox(width: AppDimensions.md),
        _buildStatCard(context, 'المستوى', '$spiritualLevel', Icons.track_changes),
      ],
    );
  }

  Widget _buildStatCard(BuildContext context, String label, String value, IconData icon) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: primary.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: primary, size: 22),
            const SizedBox(height: AppDimensions.sm),
            Text(value, style: TextStyle(color: onSurface, fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700)),
            Text(label, style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 11)),
          ],
        ),
      ),
    );
  }

  /// صف مضغوط للثيمات: أيقونة صغيرة واسم الثيم الحالي فقط،
  /// حتى لا تزدحم شاشة الملف؛ والنقر يفتح ورقة اختيار الثيمات العشرة.
  Widget _buildPortfolioThemesCard(
    BuildContext context,
    WidgetRef ref,
    String activePaletteId,
  ) {
    final theme = Theme.of(context);
    final activePalette = portfolioPaletteById(activePaletteId);
    final isDark = theme.brightness == Brightness.dark;
    final activeAccent =
        isDark ? activePalette.darkPrimary : activePalette.lightPrimary;
    final onSurface = theme.colorScheme.onSurface;

    return Material(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
      child: InkWell(
        key: const ValueKey('themes_icon_button'),
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        onTap: () => _showThemesSheet(context),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.lg,
            vertical: AppDimensions.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
            border: Border.all(color: activeAccent.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              Icon(Icons.palette_outlined, color: activeAccent, size: 22),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  'ثيمات التطبيق',
                  style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                activePalette.nameAr,
                style: TextStyle(
                  color: activeAccent,
                  fontFamily: 'Amiri',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppDimensions.xs),
              Icon(
                Icons.chevron_left_rounded,
                color: onSurface.withValues(alpha: 0.55),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showThemesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => const ThemesSheet(),
    );
  }

  Widget _buildMenuSection(BuildContext context, WidgetRef ref, ThemeMode themeMode, double fontScale, Locale locale) {
    return Column(
      children: [
        _buildMenuItem(
          context: context,
          icon: Icons.settings_rounded,
          title: 'الإعدادات',
          subtitle: 'الإشعارات والمواقيت والتخزين والخصوصية',
          onTap: () => context.push('/settings'),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.notifications,
          title: 'الإشعارات',
          onTap: () => context.push('/notification-settings'),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.dark_mode,
          title: 'المظهر',
          subtitle: _themeModeLabel(themeMode),
          onTap: () => ref.read(themeModeNotifierProvider.notifier).toggleTheme(),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.language,
          title: 'اللغة',
          subtitle: _localeLabel(locale),
          onTap: () => _showLocaleSheet(context, ref),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.text_fields,
          title: 'حجم الخط',
          subtitle: _fontSizeLabel(fontScale),
          onTap: () => _showFontSizeSheet(context, ref, fontScale),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.bookmark,
          title: 'الإشارات',
          subtitle: '${LocalStorage().getBookmarks().length} إشارة',
          onTap: () => _showBookmarks(context),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.share,
          title: 'مشاركة التطبيق',
          onTap: () => _shareApp(),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.info_outline,
          title: 'عن التطبيق',
          onTap: () => _showAbout(context),
        ),
        _buildMenuItem(
          context: context,
          icon: Icons.chat,
          title: 'مراسلة المطور',
          subtitle: 'واتساب',
          onTap: () => _openWhatsApp(),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final cardBg = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return Container(
      margin: const EdgeInsets.only(bottom: AppDimensions.sm),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: primary.withValues(alpha: 0.3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          leading: Icon(icon, color: primary),
        title: Text(title, style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16)),
        subtitle: subtitle != null ? Text(subtitle, style: TextStyle(color: mutedText, fontFamily: 'Inter', fontSize: 12)) : null,
        trailing: trailing ?? Icon(Icons.arrow_forward_ios, color: primary, size: 16),
          onTap: onTap,
        ),
      ),
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'نهاري';
      case ThemeMode.system:
        return 'تلقائي';
      case ThemeMode.dark:
        return 'ليلي';
    }
  }

  String _fontSizeLabel(double scale) {
    if (scale <= 0.9) return 'صغير';
    if (scale <= 1.05) return 'متوسط';
    if (scale <= 1.25) return 'كبير';
    return 'كبير جداً';
  }

  String _localeLabel(Locale locale) {
    switch (locale.languageCode) {
      case 'ar': return 'العربية';
      case 'en': return 'English';
      case 'fr': return 'Français';
      case 'ru': return 'Русский';
      case 'tr': return 'Türkçe';
      case 'es': return 'Español';
      case 'de': return 'Deutsch';
      default: return 'English';
    }
  }

  void _showLocaleSheet(BuildContext context, WidgetRef ref) {
    final locales = [
      const Locale('ar'), const Locale('en'), const Locale('fr'),
      const Locale('ru'), const Locale('tr'), const Locale('es'),
      const Locale('de'),
    ];
    final labels = ['العربية', 'English', 'Français', 'Русский', 'Türkçe', 'Español', 'Deutsch'];
    final current = ref.read(localeProvider);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        return Container(
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text('اللغة', style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 22, fontWeight: FontWeight.w700)),
              Divider(color: primary.withValues(alpha: 0.25)),
              ...List.generate(locales.length, (i) {
                final isSelected = current.languageCode == locales[i].languageCode;
                return ListTile(
                  title: Text(labels[i], style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                  )),
                  trailing: isSelected ? Icon(Icons.check, color: primary) : null,
                  onTap: () async {
                    await ref.read(localeProvider.notifier).setLocale(locales[i]);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _showFontSizeSheet(BuildContext context, WidgetRef ref, double currentScale) {
    final options = [
      {'label': 'صغير', 'scale': 0.85},
      {'label': 'متوسط', 'scale': 1.0},
      {'label': 'كبير', 'scale': 1.15},
      {'label': 'كبير جداً', 'scale': 1.3},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        return Container(
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text('حجم الخط', style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 22, fontWeight: FontWeight.w700)),
              Divider(color: primary.withValues(alpha: 0.25)),
              ...options.map((opt) {
                final scale = opt['scale'] as double;
                final label = opt['label'] as String;
                final isSelected = currentScale == scale;
                return ListTile(
                  title: Text(label, style: TextStyle(
                    color: onSurface,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                  )),
                  trailing: isSelected ? Icon(Icons.check, color: primary) : null,
                  onTap: () {
                    ref.read(fontScaleNotifierProvider.notifier).setFontScale(scale);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFooter(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final primaryMuted = primary.withValues(alpha: 0.3);
    final cardBg = theme.cardColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: AppDimensions.xl, horizontal: AppDimensions.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXl),
        border: Border.all(color: primaryMuted),
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.asset('assets/images/app_icon.png', height: 48, width: 48),
          ),
          const SizedBox(height: AppDimensions.md),
          Text(
            'تطبيق إبراهيم',
            style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppDimensions.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(color: primaryMuted),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite, color: primary, size: 16),
                const SizedBox(width: 8),
                Text(
                  'لا تنسونا من صالح دعائكم',
                  style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Icon(Icons.favorite, color: primary, size: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _shareApp() {
    Share.share(
      'تطبيق إبراهيم - رفيقك الروحي اليومي\n'
      'كل ما تحتاجه لرحلة إيمانية متكاملة: قرآن، أذكار، أدعية، مواقيت الصلاة، وأكثر!\n'
      'حمّله الآن',
    );
  }

  void _showBookmarks(BuildContext context) {
    final storage = LocalStorage();
    final bookmarks = storage.getBookmarks();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final primary = theme.colorScheme.primary;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);
        return Container(
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: primary.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: AppDimensions.lg),
              Text('الإشارات', style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 22, fontWeight: FontWeight.w700)),
              Divider(color: primary.withValues(alpha: 0.25)),
              if (bookmarks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppDimensions.xxl),
                  child: Text('لا توجد إشارات بعد', style: TextStyle(color: mutedText, fontFamily: 'Amiri', fontSize: 16)),
                )
              else
                ...bookmarks.map((b) => ListTile(
                  title: Text(b, style: TextStyle(color: onSurface, fontFamily: 'Inter', fontSize: 14)),
                  trailing: IconButton(
                    icon: Icon(Icons.delete_outline, color: theme.colorScheme.error, size: 20),
                    onPressed: () {
                      storage.removeBookmark(b);
                      Navigator.pop(ctx);
                      _showBookmarks(context);
                    },
                  ),
                )),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openWhatsApp() async {
    final url = Uri.parse('https://wa.me/$kDeveloperWhatsApp');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _showAbout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final primary = theme.colorScheme.primary;
        final onPrimary = theme.colorScheme.onPrimary;
        final cardBg = theme.cardColor;
        final onSurface = theme.colorScheme.onSurface;
        final mutedText = onSurface.withValues(alpha: 0.65);
        return Dialog(
          backgroundColor: cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusXl)),
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60, height: 60,
                  decoration: BoxDecoration(color: primary, borderRadius: BorderRadius.circular(14)),
                  child: Icon(Icons.mosque, color: onPrimary, size: 32),
                ),
                const SizedBox(height: AppDimensions.md),
                Text('إبراهيم', style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 26, fontWeight: FontWeight.bold)),
                Text('الإصدار 1.0.0', style: TextStyle(color: mutedText, fontFamily: 'Inter', fontSize: 12)),
                const SizedBox(height: AppDimensions.md),
                Text('مرافقك الروحي اليومي', textAlign: TextAlign.center,
                  style: TextStyle(color: onSurface, fontFamily: 'Amiri', fontSize: 16)),
                const SizedBox(height: AppDimensions.lg),
                Container(
                  padding: const EdgeInsets.all(AppDimensions.md),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
                    border: Border.all(color: primary.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.favorite, color: primary, size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'لا تنسونا من صالح دعائكم',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: primary, fontFamily: 'Amiri', fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.favorite, color: primary, size: 18),
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.lg),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () { Navigator.pop(ctx); _openWhatsApp(); },
                    icon: const Icon(Icons.chat, size: 18),
                    label: const Text('مراسلة المطور عبر واتساب', style: TextStyle(fontFamily: 'Amiri', fontSize: 14)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMd)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.sm),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('إغلاق', style: TextStyle(color: mutedText, fontFamily: 'Amiri')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


/// ورقة اختيار الثيمات العشرة (نفس الأسماء والألوان وعلامة الاختيار)،
/// تُطبَّق فورًا على التطبيق كله وتُحفظ بالآلية الحالية.
class ThemesSheet extends ConsumerWidget {
  const ThemesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final activePaletteId = ref.watch(portfolioPaletteProvider);
    final activePalette = portfolioPaletteById(activePaletteId);
    final isDark = theme.brightness == Brightness.dark;
    final activeAccent =
        isDark ? activePalette.darkPrimary : activePalette.lightPrimary;
    final onSurface = theme.colorScheme.onSurface;
    final mutedText = onSurface.withValues(alpha: 0.65);

    return SafeArea(
      key: const ValueKey('themes_sheet'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          0,
          AppDimensions.lg,
          AppDimensions.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.palette_outlined, color: activeAccent, size: 22),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: Text(
                    'ثيمات التطبيق (10 ثيمات)',
                    style: TextStyle(
                      color: onSurface,
                      fontFamily: 'Amiri',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  activePalette.nameAr,
                  style: TextStyle(
                    color: activeAccent,
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.md),
        Wrap(
          spacing: AppDimensions.sm,
          runSpacing: AppDimensions.md,
          children: kPortfolioThemes.map((palette) {
            final isSelected = palette.id == activePaletteId;
            final swatchColor =
                isDark ? palette.darkPrimary : palette.lightPrimary;

            return InkWell(
              onTap: () {
                ref
                    .read(portfolioPaletteProvider.notifier)
                    .setPalette(palette.id);
              },
              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
              child: Container(
                width: 96,
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? swatchColor.withValues(alpha: 0.16)
                      : theme.scaffoldBackgroundColor.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                  border: Border.all(
                    color: isSelected
                        ? swatchColor
                        : activeAccent.withValues(alpha: 0.25),
                    width: isSelected ? 1.5 : 0.8,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            palette.lightPrimary,
                            palette.darkPrimary,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: isSelected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.25),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      palette.nameAr,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSelected ? swatchColor : mutedText,
                        fontFamily: 'Amiri',
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
          ],
        ),
      ),
    );
  }
}
