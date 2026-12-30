import 'package:flutter/material.dart';

class AppColors {
  // ──────────────────────────────────────────────
  // ألوان الثيم النشط: تُضبط من buildPortfolioTheme عند كل بناء،
  // فتصل الثيمات العشرة إلى كل قسم يستخدم AppColors.
  // ──────────────────────────────────────────────
  static Color _accent = const Color(0xFFC9A84C);
  static Color _darkBg = const Color(0xFF0F1C3A);
  static Color _darkCard = const Color(0xFF1A2C4E);
  static Color _lightBg = const Color(0xFFF7F5F0);

  static void applyPalette({
    required Color accent,
    required Color darkBg,
    required Color darkCard,
    required Color lightBg,
  }) {
    _accent = accent;
    _darkBg = darkBg;
    _darkCard = darkCard;
    _lightBg = lightBg;
  }

  static Color get accent => _accent;
  static Color get navy => _darkBg;
  static Color get navyLight => _darkCard;
  static Color get gold => _accent;
  static Color get goldLight =>
      Color.lerp(_accent, Colors.white, 0.35) ?? _accent;
  static Color get goldMuted => _accent.withValues(alpha: 0.15);

  // Neutrals
  static const white       = Color(0xFFFFFFFF);
  static const offWhite    = Color(0xFFF8F6F0);
  static const surface     = Color(0xFFF2EDE4);

  // Semantics
  static const success     = Color(0xFF2E7D32);
  static const warning     = Color(0xFFE65100);
  static const error       = Color(0xFFC62828);

  // Text
  static const textPrimary    = Color(0xFF1A1A1A);
  static const textSecondary  = Color(0xFF6B6B6B);
  static const textOnDark     = Color(0xFFFFFFFF);
  static const textOnDarkMuted = Color(0x99FFFFFF);

  // ──────────────────────────────────────────────
  // Comprehensive Dark Palette (Eye-optimized)
  // ──────────────────────────────────────────────
  static const Dark = _DarkPalette();
  static const Light = _LightPalette();
}

class _DarkPalette {
  const _DarkPalette();

  // Backgrounds — warm dark blue-grays (no pure black)
  Color get background     => AppColors._darkBg;
  Color get backgroundAlt  => const Color(0xFF131822);
  Color get surface        => AppColors._darkCard;
  Color get surfaceHover   => const Color(0xFF263041);
  Color get surfaceNav     => const Color(0xFF101828);
  Color get surfaceCard    => AppColors._darkCard;

  // Primary — warm Islamic gold
  Color get primary        => AppColors._accent;
  Color get primaryLight   => AppColors.goldLight;
  Color get primaryMuted   => AppColors._accent.withValues(alpha: 0.2);
  Color get primaryDark    => const Color(0xFFB8952E);

  // Secondary — calming emerald
  Color get secondary      => AppColors._accent;
  Color get secondaryLight => const Color(0xFF3DAA78);
  Color get secondaryMuted => const Color(0x332D8A5E);

  // Accents
  Color get accentTeal     => AppColors._accent;
  Color get accentAmber    => AppColors._accent;
  Color get accentRose     => const Color(0xFFC47272);

  // Text
  Color get textPrimary    => const Color(0xFFE6EDF3);
  Color get textSecondary  => const Color(0xFF8B949E);
  Color get textMuted      => const Color(0xFF5C6773);
  Color get textInverse    => const Color(0xFF1F2937);

  // Borders & Dividers
  Color get border         => const Color(0xFF2D3748);
  Color get borderLight    => const Color(0xFF3D4A5C);
  Color get divider        => const Color(0xFF1E2A3A);

  // Shadows
  Color get shadow         => const Color(0x40000000);

  // Semantic
  Color get success        => const Color(0xFF2EA043);
  Color get warning        => const Color(0xFFD29922);
  Color get error          => const Color(0xFFF85149);
  Color get info           => const Color(0xFF58A6FF);
}

class _LightPalette {
  const _LightPalette();

  // Backgrounds — warm cream / parchment
  Color get background     => AppColors._lightBg;
  Color get backgroundAlt  => const Color(0xFFF0EDE5);
  Color get surface        => const Color(0xFFFFFDF7);
  Color get surfaceHover   => const Color(0xFFEDE9DF);
  Color get surfaceNav     => const Color(0xFFF0EDE5);
  Color get surfaceCard    => const Color(0xFFFFFDF5);

  // Primary — deep navy with warmth
  Color get primary        => AppColors._accent;
  Color get primaryLight   => const Color(0xFF2C4068);
  Color get primaryMuted   => const Color(0x331B2A4A);
  Color get primaryDark    => const Color(0xFF0F1C3A);

  // Secondary — warm gold
  Color get secondary      => AppColors._accent;
  Color get secondaryLight => const Color(0xFFD4B85C);
  Color get secondaryMuted => const Color(0x33B8953A);

  // Accents
  Color get accentTeal     => AppColors._accent;
  Color get accentAmber    => AppColors._accent;
  Color get accentRose     => const Color(0xFFB86565);

  // Text
  Color get textPrimary    => const Color(0xFF1F2937);
  Color get textSecondary  => const Color(0xFF6B7280);
  Color get textMuted      => const Color(0xFF9CA3AF);
  Color get textInverse    => const Color(0xFFE6EDF3);

  // Borders & Dividers
  Color get border         => const Color(0xFFE5E1D8);
  Color get borderLight    => const Color(0xFFD4CFC4);
  Color get divider        => const Color(0xFFE8E4DB);

  // Shadows
  Color get shadow         => const Color(0x1A000000);

  // Semantic
  Color get success        => const Color(0xFF2E7D32);
  Color get warning        => const Color(0xFFE65100);
  Color get error          => const Color(0xFFDC2626);
  Color get info           => const Color(0xFF2563EB);
}
