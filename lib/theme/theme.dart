/// Patra's design tokens and theme. Import this one file:
///
/// ```dart
/// import 'package:patra_initial/theme/theme.dart';
///
/// Text('Discover', style: context.text.displaySmall);
/// Icon(Icons.bolt, color: context.patra.boostText);
/// Padding(padding: AppSpacing.screenPadding, ...);
/// ```
library;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'patra_colors.dart';

export 'app_colors.dart';
export 'app_theme.dart';
export 'app_tokens.dart';
export 'app_typography.dart';
export 'patra_colors.dart';

/// Short access to the theme from a widget's context.
extension ThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;

  /// Patra-specific colours. Falls back to the light set if a widget is
  /// built outside the app theme (for example in a bare test).
  PatraColors get patra =>
      Theme.of(this).extension<PatraColors>() ?? PatraColors.light;
}

/// White or near-black, whichever reads better on [background]. Use for
/// text on status colours that are dark in light mode but light in dark
/// mode (success, error, verified, super like).
Color onColor(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
        ? Colors.white
        : AppColors.ink;
