import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import 'ui/app_badge.dart';

class PatraNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// Number on the icon (unread messages). Hidden at 0.
  final int badgeCount;

  /// Plain dot when there's something new but no count to show (new likes).
  final bool showDot;

  /// Extra screen-reader text, e.g. "3 unread messages".
  final String? semanticsHint;

  const PatraNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    this.showDot = false,
    this.semanticsHint,
  });
}

/// The floating, frosted bottom navigation bar.
///
/// Put it in `Scaffold.bottomNavigationBar` with `extendBody: true`: pages
/// scroll under the frosted glass, and floating snackbars appear above the
/// bar instead of behind it. Pages must leave [clearance] of space at the
/// end, or the bar covers the last items. It hides while the keyboard is
/// open.
class PatraNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<PatraNavItem> items;

  const PatraNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  static const double _height = 66;

  static double _bottomOffset(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    // On phones with a home indicator, sit just above it; otherwise leave
    // a small gap so the bar still floats.
    return inset > 0 ? inset : AppSpacing.lg;
  }

  /// Space a page must leave at its bottom so the bar doesn't cover it.
  ///
  /// Inside the shell's `extendBody` Scaffold, the body's bottom padding is
  /// the bar's full height (bar plus home indicator). On a screen without
  /// the bar it is just the safe area, so this stays correct there too.
  static double clearance(BuildContext context) =>
      MediaQuery.paddingOf(context).bottom + AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final colors = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        _bottomOffset(context),
      ),
      child: Offstage(
        offstage: keyboardOpen,
        child: DecoratedBox(
          // Same pill shape as the clip below, so the shadow has no corners.
          decoration: BoxDecoration(
            borderRadius: AppRadius.pillAll,
            boxShadow: light ? AppShadows.floating : null,
          ),
          child: ClipRRect(
            borderRadius: AppRadius.pillAll,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: _height,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: light ? 0.88 : 0.8),
                  borderRadius: AppRadius.pillAll,
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                // Labels may grow a little with the system text size, but
                // not so much that they no longer fit the bar.
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _NavButton(
                            item: items[i],
                            selected: i == currentIndex,
                            index: i,
                            count: items.length,
                            onTap: () {
                              if (i != currentIndex) {
                                HapticFeedback.selectionClick();
                              }
                              onTap(i);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final PatraNavItem item;
  final bool selected;
  final int index;
  final int count;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.selected,
    required this.index,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppDurations.normal;

    Widget icon = Icon(
      selected ? item.activeIcon : item.icon,
      size: AppSizes.icon,
      color: selected ? colors.onPrimaryContainer : patra.textSecondary,
    );
    if (item.badgeCount > 0) {
      icon = AppCountBadge(count: item.badgeCount, child: icon);
    } else if (item.showDot) {
      icon = AppCountBadge(count: 1, dotOnly: true, child: icon);
    }

    final label = [
      item.label,
      if (item.semanticsHint != null) item.semanticsHint!,
      'tab ${index + 1} of $count',
    ].join(', ');

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: selected ? 56 : 40,
              height: 30,
              decoration: BoxDecoration(
                color:
                    selected ? colors.primaryContainer : Colors.transparent,
                borderRadius: AppRadius.pillAll,
              ),
              alignment: Alignment.center,
              child: icon,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium?.copyWith(
                color: selected ? colors.onSurface : patra.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
