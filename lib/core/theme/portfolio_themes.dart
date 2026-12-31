import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/local_storage.dart';
import 'app_theme.dart';
import '../constants/app_colors.dart';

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
    id: 'deepNight',
    nameAr: 'الكحلي الليلي',
    lightPrimary: Color(0xFF2563EB),
    darkPrimary: Color(0xFF38BDF8),
    darkBg: Color(0xFF050B1A),
    darkCard: Color(0xFF0B1830),
    lightBg: Color(0xFFF2F7FF),
  ),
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
  static const String _defaultPaletteId = 'deepNight';
  static const String _migrationKey = 'portfolio_palette_deep_night_v1';

  PortfolioPaletteNotifier() : super(_loadSavedPaletteId());

  static String _loadSavedPaletteId() {
    try {
      // ترحيل مرة واحدة: الكحلي الليلي افتراضي للجدد والموجودين،
      // ثم حرية التبديل محفوظة كالمعتاد.
      if (!LocalStorage().getBool(_migrationKey)) {
        LocalStorage().saveBool(_migrationKey, true);
        LocalStorage().saveString(_storageKey, _defaultPaletteId);
        return _defaultPaletteId;
      }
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
  AppColors.applyPalette(
    accent: accent,
    darkBg: palette.darkBg,
    darkCard: palette.darkCard,
    lightBg: palette.lightBg,
  );
  final onAccent = isDark ? Colors.black : Colors.white;
  final bgColor = isDark ? palette.darkBg : palette.lightBg;
  final cardColor = isDark ? palette.darkCard : Colors.white;
  final onSurface = base.colorScheme.onSurface;
  final mutedColor = onSurface.withValues(alpha: 0.55);
  final borderColor = accent.withValues(alpha: isDark ? 0.28 : 0.22);
  final inactiveTrack = base.colorScheme.outline;

  return base.copyWith(
    primaryColor: accent,
    scaffoldBackgroundColor: bgColor,
    cardColor: cardColor,
    colorScheme: base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      surface: cardColor,
      onSurface: onSurface,
      primaryContainer: accent.withValues(alpha: isDark ? 0.18 : 0.12),
      onPrimaryContainer: accent,
      tertiary: accent,
      onTertiary: onAccent,
      tertiaryContainer: accent.withValues(alpha: isDark ? 0.18 : 0.12),
      onTertiaryContainer: accent,
      surfaceContainerLowest: bgColor,
      surfaceContainerLow: cardColor,
      surfaceContainer: cardColor,
      surfaceContainerHigh: cardColor,
      surfaceContainerHighest: cardColor,
      outline: borderColor,
      outlineVariant: borderColor,
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: bgColor,
      foregroundColor: onSurface,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: accent),
      titleTextStyle: TextStyle(
        color: accent,
        fontFamily: 'Amiri',
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
    ),
    bottomNavigationBarTheme: base.bottomNavigationBarTheme.copyWith(
      backgroundColor: cardColor,
      selectedItemColor: accent,
      unselectedItemColor: mutedColor,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardColor,
      indicatorColor: accent.withValues(alpha: isDark ? 0.22 : 0.16),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(color: accent);
        }
        return IconThemeData(color: mutedColor);
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(
            color: accent,
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w600,
          );
        }
        return TextStyle(
          color: mutedColor,
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w400,
        );
      }),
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
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: onAccent,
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
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: accent, width: 1.2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accent,
        textStyle: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: cardColor,
      selectedColor: accent.withValues(alpha: isDark ? 0.25 : 0.18),
      checkmarkColor: accent,
      side: BorderSide(color: borderColor),
      labelStyle: TextStyle(
        color: onSurface,
        fontFamily: 'Inter',
        fontSize: 13,
      ),
      secondaryLabelStyle: TextStyle(
        color: accent,
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: 0.7),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor),
      ),
      titleTextStyle: TextStyle(
        color: accent,
        fontFamily: 'Amiri',
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
    tabBarTheme: TabBarThemeData(
      labelColor: accent,
      unselectedLabelColor: mutedColor,
      indicatorColor: accent,
      dividerColor: borderColor,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: accent,
      textColor: onSurface,
      tileColor: Colors.transparent,
      selectedTileColor: accent.withValues(alpha: 0.12),
      selectedColor: accent,
    ),
    dividerTheme: DividerThemeData(color: borderColor, thickness: 0.7),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: cardColor,
      contentTextStyle: TextStyle(
        color: onSurface,
        fontFamily: 'Amiri',
        fontSize: 14,
      ),
      actionTextColor: accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: cardColor,
      hintStyle: TextStyle(color: mutedColor, fontFamily: 'Amiri'),
      prefixIconColor: accent,
      suffixIconColor: accent,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.4),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? accent : null),
      checkColor: WidgetStateProperty.all(onAccent),
      side: BorderSide(color: borderColor),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? accent : mutedColor),
    ),
    iconTheme: IconThemeData(color: accent),
    drawerTheme: DrawerThemeData(backgroundColor: cardColor),
  );
}
