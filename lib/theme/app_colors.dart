import 'package:flutter/material.dart';

/// Patra's raw colour palette.
///
/// Screens should read colours from the theme (`context.colors` for Material
/// roles, `context.patra` for dating-specific ones) so they follow light and
/// dark mode. Use these constants directly only inside `lib/theme/`.
///
/// Contrast ratios in the comments are against white unless stated, checked
/// against WCAG AA (4.5:1 body text, 3:1 large text and icons).
abstract final class AppColors {
  // ---------- brand ----------

  /// Primary brand pink (pink 700). White text on it: 5.9:1.
  static const brand = Color(0xFFC2185B);

  /// Brighter pink (pink 500), for gradients and illustrations only, never
  /// behind small white text (3.6:1).
  static const brandBright = Color(0xFFE91E63);

  /// Pink 50: tinted surfaces such as selected chips and avatar backgrounds.
  static const brandSoft = Color(0xFFFCE4EC);

  /// Pink 900: text and icons on [brandSoft] (10:1).
  static const brandDeep = Color(0xFF880E4F);

  /// Pink 200: the primary colour in dark mode.
  static const brandOnDark = Color(0xFFF48FB1);

  // ---------- dating actions ----------

  static const like = brand;

  /// Pass is deliberately neutral, not red: passing isn't an error.
  static const pass = Color(0xFF616161);

  /// White text on it: 4.6:1.
  static const superLike = Color(0xFF1976D2);

  /// Boost gold. Never put white text on it (1.9:1); use [onBoost].
  static const boost = Color(0xFFFFB300);

  /// Text and icons on [boost] (7.9:1).
  static const onBoost = Color(0xFF3E2723);

  /// Boost-coloured text or icons on a white surface (5.2:1).
  static const boostText = Color(0xFFA15C00);

  /// Verified-student badge.
  static const verified = Color(0xFF1976D2);

  /// "Active now" dot.
  static const online = Color(0xFF2E7D32);

  // ---------- status ----------

  static const success = Color(0xFF2E7D32); // 5.1:1
  static const warning = Color(0xFFA15C00); // 5.2:1
  static const error = Color(0xFFC62828); // 5.6:1
  static const errorSoft = Color(0xFFFFEBEE);

  // ---------- neutrals, light ----------

  /// Primary text (16:1).
  static const ink = Color(0xFF1A1A1A);

  /// Secondary text: subtitles, metadata (6.2:1).
  static const inkSecondary = Color(0xFF616161);

  /// Tertiary text: timestamps, hints (4.6:1). The lightest grey allowed
  /// for text that carries information.
  static const inkTertiary = Color(0xFF757575);

  static const border = Color(0xFFE0E0E0);
  static const borderStrong = Color(0xFFBDBDBD);

  static const surface = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF7F7F7);
  static const surfaceMuted = Color(0xFFEEEEEE);
  static const surfaceStrong = Color(0xFFE6E6E6);

  // ---------- neutrals, dark ----------

  static const inkDark = Color(0xFFF2F2F2);
  static const inkSecondaryDark = Color(0xFFBDBDBD);
  static const inkTertiaryDark = Color(0xFF9E9E9E);

  static const borderDark = Color(0xFF3A3A3A);
  static const borderStrongDark = Color(0xFF5A5A5A);

  static const surfaceDark = Color(0xFF121212);
  static const surfaceSubtleDark = Color(0xFF1C1C1C);
  static const surfaceMutedDark = Color(0xFF262626);
  static const surfaceStrongDark = Color(0xFF303030);

  // ---------- overlays ----------

  /// Bottom gradient behind text on photos.
  static const photoScrim = Color(0xD9000000);
}
