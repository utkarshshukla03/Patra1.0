import 'package:flutter/material.dart';

import '../../theme/theme.dart';

enum AppButtonVariant {
  /// Filled brand pink: the one main action on a screen.
  primary,

  /// Outlined: the alternative next to a primary button ("Skip").
  secondary,

  /// Soft pink fill: lower-emphasis actions that still need weight.
  tonal,

  /// Text only: tertiary actions and links.
  text,

  /// Filled red: unmatch, block, delete.
  destructive,
}

enum AppButtonSize { regular, small }

/// Patra's standard button.
///
/// - Disabled when [onPressed] is null.
/// - While [isLoading], shows a spinner, ignores taps and keeps its colours
///   and width, so the layout doesn't jump. Screen readers hear
///   "[label], loading".
/// - The small size is 40px tall but keeps a 48px touch target.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool isLoading;

  /// Stretch to the parent's full width.
  final bool expand;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.regular,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.regular,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  }) : variant = AppButtonVariant.text;

  const AppButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.regular,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  }) : variant = AppButtonVariant.destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final small = size == AppButtonSize.small;

    final (Color bg, Color fg) = switch (variant) {
      AppButtonVariant.primary => (colors.primary, colors.onPrimary),
      AppButtonVariant.tonal => (
          colors.primaryContainer,
          colors.onPrimaryContainer
        ),
      AppButtonVariant.destructive => (colors.error, colors.onError),
      AppButtonVariant.secondary || AppButtonVariant.text => (
          Colors.transparent,
          colors.primary
        ),
    };

    var style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(
        small ? AppSizes.minTapTarget : 64,
        small ? AppSizes.buttonHeightSmall : AppSizes.buttonHeight,
      )),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(
        horizontal: small ? AppSpacing.lg : AppSpacing.xl,
      )),
      tapTargetSize: MaterialTapTargetSize.padded,
      textStyle: WidgetStatePropertyAll(
        small ? context.text.labelMedium : context.text.labelLarge,
      ),
    );

    // Keep the enabled colours while loading instead of greying out.
    if (isLoading) {
      style = style.copyWith(
        backgroundColor: WidgetStatePropertyAll(bg),
        foregroundColor: WidgetStatePropertyAll(fg),
      );
    }

    final effectiveOnPressed = isLoading ? null : onPressed;
    final child = _ButtonContent(
      label: label,
      icon: icon,
      isLoading: isLoading,
      spinnerColor: fg,
      iconSize: small ? AppSizes.iconSm : 20,
    );

    final Widget button = switch (variant) {
      AppButtonVariant.primary =>
        FilledButton(onPressed: effectiveOnPressed, style: style, child: child),
      AppButtonVariant.tonal => FilledButton.tonal(
          onPressed: effectiveOnPressed, style: style, child: child),
      AppButtonVariant.destructive => FilledButton(
          onPressed: effectiveOnPressed,
          style: style.copyWith(
            backgroundColor: WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.disabled) && !isLoading
                    ? null
                    : colors.error),
            foregroundColor: WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.disabled) && !isLoading
                    ? null
                    : colors.onError),
          ),
          child: child,
        ),
      AppButtonVariant.secondary => OutlinedButton(
          onPressed: effectiveOnPressed, style: style, child: child),
      AppButtonVariant.text =>
        TextButton(onPressed: effectiveOnPressed, style: style, child: child),
    };

    return Semantics(
      label: isLoading ? '$label, loading' : null,
      excludeSemantics: isLoading,
      button: isLoading ? true : null,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}

class _ButtonContent extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool isLoading;
  final Color spinnerColor;
  final double iconSize;

  const _ButtonContent({
    required this.label,
    required this.icon,
    required this.isLoading,
    required this.spinnerColor,
    required this.iconSize,
  });

  @override
  Widget build(BuildContext context) {
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: iconSize),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
    if (!isLoading) return content;

    // The invisible label keeps the button's width while the spinner shows.
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0, child: content),
        SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: spinnerColor,
          ),
        ),
      ],
    );
  }
}

/// Round icon button for actions on photos and the swipe deck (pass, like,
/// super like, close). [tooltip] is required: it's the screen-reader label.
class AppCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Icon colour. Defaults to the theme's text colour.
  final Color? color;

  /// Fill colour. Defaults to the surface colour (a lighter grey for
  /// raised buttons in dark mode).
  final Color? backgroundColor;

  /// Overall diameter, at least 48.
  final double size;

  final bool elevated;

  const AppCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.backgroundColor,
    this.size = AppSizes.minTapTarget,
    this.elevated = true,
  }) : assert(size >= AppSizes.minTapTarget);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dark = context.theme.brightness == Brightness.dark;
    // Shadows don't show on dark backgrounds, so a raised button uses a
    // lighter fill instead.
    final fill = backgroundColor ??
        (dark && elevated ? colors.surfaceContainerHighest : colors.surface);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow:
            elevated && onPressed != null && !dark ? AppShadows.card : null,
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        iconSize: size * 0.46,
        style: IconButton.styleFrom(
          fixedSize: Size.square(size),
          backgroundColor: fill,
          foregroundColor: color ?? colors.onSurface,
          disabledBackgroundColor: colors.surfaceContainerHigh,
        ),
        icon: Icon(icon),
      ),
    );
  }
}
