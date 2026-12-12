import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'app_typography.dart';
import 'patra_colors.dart';

/// Light and dark [ThemeData] for Patra.
///
/// The theme styles Material's defaults: buttons, app bars, dialogs, sheets,
/// snackbars, menus and progress indicators. It does **not** set input
/// borders or fills globally, because existing fields draw their own
/// containers and a global input theme would add a second border to them.
/// New fields should use `AppTextField`, which carries its own styling.
abstract final class AppTheme {
  static ThemeData get light => _build(_lightScheme, PatraColors.light);
  static ThemeData get dark => _build(_darkScheme, PatraColors.dark);

  static final ColorScheme _lightScheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.brand,
    onPrimary: Colors.white,
    primaryContainer: AppColors.brandSoft,
    onPrimaryContainer: AppColors.brandDeep,
    secondary: AppColors.superLike,
    onSecondary: Colors.white,
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: AppColors.errorSoft,
    onErrorContainer: Color(0xFF8E0000),
    // Neutral surfaces: without these overrides, Material 3 tints dialogs,
    // sheets and menus pink.
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkSecondary,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.surfaceSubtle,
    surfaceContainer: AppColors.surfaceSubtle,
    surfaceContainerHigh: AppColors.surfaceMuted,
    surfaceContainerHighest: AppColors.surfaceStrong,
    surfaceTint: Colors.transparent,
    outline: AppColors.borderStrong,
    outlineVariant: AppColors.border,
  );

  static final ColorScheme _darkScheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.brandOnDark,
    onPrimary: Color(0xFF4A0828),
    primaryContainer: Color(0xFF6D1240),
    onPrimaryContainer: AppColors.brandSoft,
    secondary: Color(0xFF64B5F6),
    onSecondary: Color(0xFF0D2A4A),
    error: Color(0xFFEF9A9A),
    onError: Color(0xFF5F0000),
    surface: AppColors.surfaceDark,
    onSurface: AppColors.inkDark,
    onSurfaceVariant: AppColors.inkSecondaryDark,
    surfaceContainerLowest: AppColors.surfaceDark,
    surfaceContainerLow: AppColors.surfaceSubtleDark,
    surfaceContainer: AppColors.surfaceSubtleDark,
    surfaceContainerHigh: AppColors.surfaceMutedDark,
    surfaceContainerHighest: AppColors.surfaceStrongDark,
    surfaceTint: Colors.transparent,
    outline: AppColors.borderStrongDark,
    outlineVariant: AppColors.borderDark,
  );

  static ThemeData _build(ColorScheme scheme, PatraColors patra) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: scheme.brightness,
    );
    final text = AppTypography.build(
      base.textTheme,
      primary: scheme.onSurface,
      secondary: patra.textSecondary,
    );

    const pill = StadiumBorder();
    final buttonText = text.labelLarge;
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.xl);
    const buttonMinSize = Size(64, AppSizes.buttonHeight);

    return base.copyWith(
      extensions: [patra],
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pill,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: pill,
          textStyle: buttonText,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: buttonText),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        clipBehavior: Clip.antiAlias,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
        titleTextStyle: text.titleLarge,
        contentTextStyle:
            text.bodyMedium?.copyWith(color: patra.textSecondary),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheetTop),
        clipBehavior: Clip.antiAlias,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      tabBarTheme: const TabBarThemeData(dividerColor: Colors.transparent),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: scheme.primary),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: scheme.primary,
        selectionHandleColor: scheme.primary,
        selectionColor: scheme.primary.withValues(alpha: 0.25),
      ),
    );
  }
}
