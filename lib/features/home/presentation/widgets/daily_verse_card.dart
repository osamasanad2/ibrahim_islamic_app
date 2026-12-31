import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/storage/local_storage.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../generated/app_localizations.dart';

class DailyVerseCard extends StatelessWidget {
  final DailyVerse verse;
  const DailyVerseCard({super.key, required this.verse});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final primary = cs.primary;
    final onSurface = cs.onSurface;
    final l10n = AppLocalizations.of(context);
    final radius = BorderRadius.circular(AppDimensions.radiusLg);
    final shareText =
        '﴿ ${verse.arabic} ﴾\nسورة ${verse.surah}، الآية ${verse.ayah}';
    final bookmarkKey = '${verse.surah}:${verse.ayah}';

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
            Positioned(
              bottom: -14,
              left: -14,
              child: IgnorePointer(
                child: Icon(
                  Icons.menu_book_rounded,
                  size: 96,
                  color: primary.withValues(alpha: 0.10),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppDimensions.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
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
                      Icon(Icons.auto_stories_rounded,
                          color: primary, size: 15),
                      const SizedBox(width: 5),
                      Text(
                        l10n?.quranVerseOfDay ?? 'آية اليوم',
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
                  ),
                  const SizedBox(height: AppDimensions.sm),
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
                      fontSize: 21,
                      height: 1.9,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.sm),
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
                  const SizedBox(height: AppDimensions.sm),
                  Text(
                    verse.translation,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: onSurface.withValues(alpha: 0.72),
                      fontFamily: 'Inter',
                      fontSize: 12,
                      height: 1.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.xs),
                  Text(
                    '— سورة ${verse.surah}، الآية ${verse.ayah}',
                    style: TextStyle(
                      color: onSurface.withValues(alpha: 0.65),
                      fontFamily: 'Amiri',
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _GlassCircleAction(
                        icon: Icons.bookmark_add_outlined,
                        tooltip: 'حفظ في الإشارات',
                        primary: primary,
                        onTap: () async {
                          await LocalStorage().addBookmark(bookmarkKey);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n?.savedToBookmarks ?? 'تم الحفظ في الإشارات',
                                  style: const TextStyle(fontFamily: 'Amiri'),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 12),
                      _GlassCircleAction(
                        icon: Icons.share_rounded,
                        tooltip: 'مشاركة',
                        primary: primary,
                        onTap: () => Share.share(shareText),
                      ),
                      const SizedBox(width: 12),
                      _GlassCircleAction(
                        icon: Icons.copy_rounded,
                        tooltip: 'نسخ',
                        primary: primary,
                        onTap: () async {
                          await Clipboard.setData(
                              ClipboardData(text: shareText));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  l10n?.copied ?? 'تم النسخ',
                                  style: const TextStyle(fontFamily: 'Amiri'),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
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

class _GlassCircleAction extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color primary;
  final VoidCallback onTap;

  const _GlassCircleAction({
    required this.icon,
    required this.tooltip,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 38,
        height: 38,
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
              child: Icon(icon, color: primary, size: 18),
            ),
          ),
        ),
      ),
    );
  }
}

