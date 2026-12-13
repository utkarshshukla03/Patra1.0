import 'package:flutter/material.dart';

import '../../theme/theme.dart';

enum AppBadgeTone { brand, boost, superLike, verified, success, neutral }

/// Small status pill: "Boosted", "Matched", "Verified", "Super like".
/// Every tone meets AA contrast. Boost uses dark text on gold, never white.
class AppBadge extends StatelessWidget {
  final String label;
  final IconData? icon;
  final AppBadgeTone tone;

  const AppBadge({
    super.key,
    required this.label,
    this.icon,
    this.tone = AppBadgeTone.brand,
  });

  const AppBadge.boosted({super.key})
      : label = 'Boosted',
        icon = Icons.bolt_rounded,
        tone = AppBadgeTone.boost;

  const AppBadge.matched({super.key})
      : label = 'Matched',
        icon = Icons.favorite_rounded,
        tone = AppBadgeTone.brand;

  const AppBadge.superLike({super.key})
      : label = 'Super like',
        icon = Icons.star_rounded,
        tone = AppBadgeTone.superLike;

  const AppBadge.verified({super.key})
      : label = 'Verified',
        icon = Icons.verified_rounded,
        tone = AppBadgeTone.verified;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    final (Color bg, Color fg) = switch (tone) {
      AppBadgeTone.brand => (colors.primary, colors.onPrimary),
      AppBadgeTone.boost => (patra.boost, patra.onBoost),
      // These colours turn light in dark mode, so pick the text colour
      // from the background instead of always using white.
      AppBadgeTone.superLike => (patra.superLike, onColor(patra.superLike)),
      AppBadgeTone.verified => (patra.verified, onColor(patra.verified)),
      AppBadgeTone.success => (patra.success, onColor(patra.success)),
      AppBadgeTone.neutral => (colors.surfaceContainerHigh, colors.onSurface),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: AppRadius.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(label, style: context.text.labelMedium?.copyWith(color: fg)),
        ],
      ),
    );
  }
}

/// Inline verified tick after a name. Screen readers hear "Verified student".
class VerifiedMark extends StatelessWidget {
  final double size;

  /// Use white on photos.
  final Color? color;

  const VerifiedMark({super.key, this.size = 18, this.color});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Verified student',
      child: Icon(
        Icons.verified_rounded,
        size: size,
        color: color ?? context.patra.verified,
      ),
    );
  }
}

/// Puts a count (unread messages, new likes) on an icon or avatar. Hidden
/// at 0, and shows "99+" above [max].
///
/// The count is decoration only: also put it in the parent's tooltip or
/// label, e.g. `tooltip: 'Messages, 3 unread'`.
class AppCountBadge extends StatelessWidget {
  final int count;
  final Widget child;
  final int max;

  /// Show a plain dot instead of a number.
  final bool dotOnly;

  const AppCountBadge({
    super.key,
    required this.count,
    required this.child,
    this.max = 99,
    this.dotOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: colors.primary,
      textColor: colors.onPrimary,
      smallSize: 10,
      label: dotOnly
          ? null
          : ExcludeSemantics(child: Text(count > max ? '$max+' : '$count')),
      child: child,
    );
  }
}
