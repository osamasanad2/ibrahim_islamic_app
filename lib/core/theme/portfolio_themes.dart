import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_storage.dart';
import 'app_theme.dart';

class PortfolioThemePalette {
  final String id;
  final String nameAr;
  final Color lightPrimary;
  final Color darkPrimary;
  final Color darkBg;
  final Color darkCard;
  final Color lightBg;

  const PortfolioThemePalette({
    required this.id,
    required this.nameAr,
    required this.lightPrimary,
    required this.darkPrimary,
    required this.darkBg,
    required this.darkCard,
    required this.lightBg,
  });
}

const List<PortfolioThemePalette> kPortfolioThemes = [
  PortfolioThemePalette(
    id: 'champagne',
    nameAr: 'الذهبي الفاخر',
    lightPrimary: Color(0xFFB8862D),
    darkPrimary: Color(0xFFD1A450),
    darkBg: Color(0xFF0A0E17),
    darkCard: Color(0xFF131B2E),
    lightBg: Color(0xFFFAF8F5),
  ),
  PortfolioThemePalette(
    id: 'blue',
    nameAr: 'الأزرق الكلاسيكي',
    lightPrimary: Color(0xFF3B82F6),
    darkPrimary: Color(0xFF60A5FA),
    darkBg: Color(0xFF090F1D),
    darkCard: Color(0xFF121D33),
    lightBg: Color(0xFFF6F9FF),
  ),
  PortfolioThemePalette(
    id: 'emerald',
    nameAr: 'الأخضر الزمردي',
    lightPrimary: Color(0xFF2E9E72),
    darkPrimary: Color(0xFF5EBE97),
    darkBg: Color(0xFF081410),
    darkCard: Color(0xFF10241D),
    lightBg: Color(0xFFF4FBF8),
  ),
  PortfolioThemePalette(
    id: 'coral',
    nameAr: 'المرجاني الدافئ',
    lightPrimary: Color(0xFFE05A45),
    darkPrimary: Color(0xFFFF806A),
    darkBg: Color(0xFF160C0B),
    darkCard: Color(0xFF261513),
    lightBg: Color(0xFFFFF7F5),
  ),
  PortfolioThemePalette(
    id: 'arctic',
    nameAr: 'الأزرق القطبي',
    lightPrimary: Color(0xFF2B95B5),
    darkPrimary: Color(0xFF4DB6D6),
    darkBg: Color(0xFF081318),
    darkCard: Color(0xFF10222B),
    lightBg: Color(0xFFF4FAFC),
  ),
  PortfolioThemePalette(
    id: 'rose',
    nameAr: 'الوردي الفاخر',
    lightPrimary: Color(0xFFA85C75),
    darkPrimary: Color(0xFFC27C92),
    darkBg: Color(0xFF150C10),
    darkCard: Color(0xFF24151C),
    lightBg: Color(0xFFFDF6F8),
  ),
  PortfolioThemePalette(
    id: 'lime',
    nameAr: 'الليموني المشرق',
    lightPrimary: Color(0xFF65A30D),
    darkPrimary: Color(0xFF8FD728),
    darkBg: Color(0xFF0D1408),
    darkCard: Color(0xFF182410),
    lightBg: Color(0xFFF8FBF3),
  ),
  PortfolioThemePalette(
    id: 'teal',
    nameAr: 'الفيروزي',
    lightPrimary: Color(0xFF0D9488),
    darkPrimary: Color(0xFF2ED4C7),
    darkBg: Color(0xFF071414),
    darkCard: Color(0xFF0F2424),
    lightBg: Color(0xFFF3FBFA),
  ),
  PortfolioThemePalette(
    id: 'amethyst',
    nameAr: 'البنفسجي الجمشت',
    lightPrimary: Color(0xFF7C3AED),
    darkPrimary: Color(0xFFA56DE2),
    darkBg: Color(0xFF100B1A),
    darkCard: Color(0xFF1C142E),
    lightBg: Color(0xFFF9F6FF),
  ),
  PortfolioThemePalette(
    id: 'copper',
    nameAr: 'النحاسي الدافئ',
    lightPrimary: Color(0xFFB45328),
    darkPrimary: Color(0xFFD2693C),
    darkBg: Color(0xFF150E0A),
    darkCard: Color(0xFF241812),
    lightBg: Color(0xFFFCF7F4),
  ),
];

PortfolioThemePalette portfolioPaletteById(String id) {
  for (final palette in kPortfolioThemes) {
    if (palette.id == id) return palette;
  }
  return kPortfolioThemes.first;
}

class PortfolioPaletteNotifier extends StateNotifier<String> {
  static const String _storageKey = 'portfolio_palette_id';
  static const String _defaultPaletteId = 'champagne';

  PortfolioPaletteNotifier() : super(_loadSavedPaletteId());

  static String _loadSavedPaletteId() {
    try {
      final saved = LocalStorage().getString(
        _storageKey,
        defaultValue: _defaultPaletteId,
      );
      if (kPortfolioThemes.any((p) => p.id == saved)) {
        return saved;
      }
    } catch (_) {}
    return _defaultPaletteId;
  }

  Future<void> setPalette(String id) async {
    if (!kPortfolioThemes.any((p) => p.id == id)) return;
    state = id;
    try {
      await LocalStorage().saveString(_storageKey, id);
    } catch (_) {}
  }
}

final portfolioPaletteProvider =
    StateNotifierProvider<PortfolioPaletteNotifier, String>(
  (ref) => PortfolioPaletteNotifier(),
);

ThemeData buildPortfolioTheme(
  PortfolioThemePalette palette, {
  required bool isDark,
}) {
  final base = isDark ? AppTheme.darkTheme : AppTheme.lightTheme;
  final accent = isDark ? palette.darkPrimary : palette.lightPrimary;
  final onAccent = isDark ? Colors.black : Colors.white;
  final inactiveTrack = base.colorScheme.outline;
  final mutedColor = base.colorScheme.onSurface.withValues(alpha: 0.45);

  return base.copyWith(
    primaryColor: accent,
    colorScheme: base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: accent.withValues(alpha: isDark ? 0.16 : 0.12),
      onPrimaryContainer: accent,
    ),
    floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
      backgroundColor: accent,
      foregroundColor: onAccent,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
        disabledBackgroundColor: mutedColor.withValues(alpha: 0.3),
        disabledForegroundColor: mutedColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    progressIndicatorTheme: base.progressIndicatorTheme.copyWith(
      color: accent,
      linearTrackColor: inactiveTrack,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return accent;
        return mutedColor;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return accent.withValues(alpha: 0.5);
        }
        return inactiveTrack;
      }),
    ),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: accent,
      inactiveTrackColor: inactiveTrack,
      thumbColor: accent,
      overlayColor: accent.withValues(alpha: 0.12),
    ),
    bottomNavigationBarTheme: base.bottomNavigationBarTheme.copyWith(
      selectedItemColor: accent,
    ),
  );
}
