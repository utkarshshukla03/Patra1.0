import 'package:flutter/material.dart';

/// Patra's type scale.
///
/// Ginger, the brand font, is for display text only (the wordmark and page
/// titles). Everything else uses the platform font (Roboto or SF), which
/// reads better at small sizes.
///
/// | Role           | Use                                 | Size / weight      |
/// |----------------|-------------------------------------|--------------------|
/// | displaySmall   | Page titles ("Discover"), wordmark  | Ginger 30 bold     |
/// | headlineSmall  | Screen headings, match overlay      | 24 w700            |
/// | titleLarge     | Section titles, app bars            | 20 w700            |
/// | titleMedium    | Card names, list titles             | 16 w600            |
/// | titleSmall     | Small headers                       | 14 w600            |
/// | bodyLarge      | Bio, chat messages                  | 16                 |
/// | bodyMedium     | Default text                        | 14                 |
/// | bodySmall      | Captions, timestamps                | 12                 |
/// | labelLarge     | Buttons                             | 15 w600            |
/// | labelMedium    | Chips, badges                       | 12 w600            |
abstract final class AppTypography {
  static const String brandFont = 'Ginger';

  /// Builds the text theme on top of Material's default [base] so line
  /// heights and letter spacing stay the platform's. Only sizes, weights and
  /// colours change.
  static TextTheme build(
    TextTheme base, {
    required Color primary,
    required Color secondary,
  }) {
    final themed = base.apply(bodyColor: primary, displayColor: primary);
    return themed.copyWith(
      displaySmall: themed.displaySmall?.copyWith(
        fontFamily: brandFont,
        fontSize: 30,
        fontWeight: FontWeight.bold,
        letterSpacing: 0,
      ),
      headlineSmall: themed.headlineSmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),
      titleLarge: themed.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: themed.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      titleSmall: themed.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      bodySmall: themed.bodySmall?.copyWith(color: secondary),
      labelLarge: themed.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: themed.labelMedium?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
