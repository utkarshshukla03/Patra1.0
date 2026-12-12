import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Shared look for the story camera, editor and viewer: dark, full-bleed,
/// with frosted controls and the brand pink as the accent.
const storyAccent = AppColors.brandBright;
const storyCanvas = Color(0xFF111118);
const storyGradient = LinearGradient(
  colors: [AppColors.brandBright, AppColors.brand],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

/// Frosted round button used for story tools. At least 48px; screen
/// readers hear [tooltip], and "selected" when [active].
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.active = false,
    this.size = AppSizes.minTapTarget,
  }) : assert(size >= AppSizes.minTapTarget);

  final Widget child;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        selected: active,
        label: tooltip,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: ClipOval(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: AnimatedContainer(
                duration: AppDurations.fast,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: active ? storyGradient : null,
                  color: active ? null : Colors.black.withValues(alpha: 0.35),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: active ? 0.4 : 0.2),
                  ),
                ),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted rounded label.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.pillAll,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: AppRadius.pillAll,
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Pill button on the dark story screens: [primary] is the brand gradient
/// ("Share to story"), otherwise frosted ("Retake"). 52px tall.
class StoryPillButton extends StatelessWidget {
  const StoryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.primary = false,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool primary;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(
                strokeWidth: 2.2, color: Colors.white),
          )
        else if (icon != null)
          Icon(icon, color: Colors.white, size: 20),
        if (isLoading || icon != null) const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelLarge?.copyWith(color: Colors.white),
          ),
        ),
        if (trailingIcon != null && !isLoading) ...[
          const SizedBox(width: AppSpacing.sm),
          Icon(trailingIcon, color: Colors.white, size: 20),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: isLoading ? '$label, loading' : label,
      excludeSemantics: true,
      child: AnimatedOpacity(
        opacity: enabled || isLoading ? 1 : 0.5,
        duration: AppDurations.fast,
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            height: AppSizes.buttonHeight,
            decoration: BoxDecoration(
              gradient: primary ? storyGradient : null,
              color: primary ? null : Colors.white.withValues(alpha: 0.12),
              borderRadius: AppRadius.pillAll,
              border: primary
                  ? null
                  : Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: InkWell(
              onTap: enabled ? onPressed : null,
              borderRadius: AppRadius.pillAll,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
