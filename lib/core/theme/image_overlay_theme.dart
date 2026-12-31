import 'package:flutter/material.dart';

/// Unified image-darkening token for every photo card in the app.
///
/// One token per active theme (portfolio palette + brightness) so the home
/// prayer/ayah/hadith cards and any other photo card darken their images by
/// exactly the same amount, in the theme's own color. Dark themes get a
/// strong overlay so ivory text stays readable over photos; light themes get
/// a light wash so dark text stays readable and the photo stays faint.
class ImageOverlayTheme extends ThemeExtension<ImageOverlayTheme> {
  /// Flat overlay placed over card photos (ayah/hadith of the day).
  final Color cardOverlay;

  /// Base color for directional readability gradients over photos
  /// (next-prayer card). Always a dark theme color, even in light themes,
  /// because that card's text is white.
  final Color gradientBase;

  const ImageOverlayTheme({
    required this.cardOverlay,
    required this.gradientBase,
  });

  /// Token for a portfolio palette in the given brightness.
  factory ImageOverlayTheme.forPalette({
    required Color darkBg,
    required Color lightBg,
    required bool isDark,
  }) {
    return ImageOverlayTheme(
      // Stronger darkening (approved preview): photo still visible,
      // ivory text clearly readable.
      cardOverlay: isDark
          ? darkBg.withValues(alpha: 0.58)
          : lightBg.withValues(alpha: 0.55),
      gradientBase: darkBg,
    );
  }

  /// Fallback for themes built without the extension (plain ThemeData).
  factory ImageOverlayTheme.fromTheme(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    final bg = theme.scaffoldBackgroundColor;
    return ImageOverlayTheme(
      cardOverlay: bg.withValues(alpha: isDark ? 0.58 : 0.55),
      gradientBase: isDark
          ? bg
          : (Color.lerp(theme.colorScheme.primary, Colors.black, 0.55) ??
              Colors.black),
    );
  }

  /// Directional gradient over a photo: strongest on the text side.
  List<Color> gradientColors(Color accent) => [
        gradientBase.withValues(alpha: 0.96),
        gradientBase.withValues(alpha: 0.82),
        accent.withValues(alpha: 0.16),
      ];

  @override
  ImageOverlayTheme copyWith({Color? cardOverlay, Color? gradientBase}) {
    return ImageOverlayTheme(
      cardOverlay: cardOverlay ?? this.cardOverlay,
      gradientBase: gradientBase ?? this.gradientBase,
    );
  }

  @override
  ImageOverlayTheme lerp(ImageOverlayTheme? other, double t) {
    if (other == null) return this;
    return ImageOverlayTheme(
      cardOverlay: Color.lerp(cardOverlay, other.cardOverlay, t)!,
      gradientBase: Color.lerp(gradientBase, other.gradientBase, t)!,
    );
  }
}

extension ImageOverlayThemeData on ThemeData {
  /// The unified image-darkening token for this theme.
  ImageOverlayTheme get imageOverlay =>
      extension<ImageOverlayTheme>() ?? ImageOverlayTheme.fromTheme(this);
}
