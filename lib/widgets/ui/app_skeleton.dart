import 'package:flutter/material.dart';

import '../../theme/theme.dart';

/// Placeholder block that pulses while content loads. Use it in the shape
/// of the content on its way, instead of a lone spinner. The pulse stops
/// when the system asks for reduced motion.
///
/// Skeletons are hidden from screen readers; wrap a group in
/// [AppSkeletonGroup] so the loading state is announced once.
class AppSkeleton extends StatefulWidget {
  final double? width;
  final double? height;
  final BorderRadius borderRadius;

  const AppSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius = AppRadius.smAll,
  });

  /// One line of text.
  const AppSkeleton.line({super.key, this.width, this.height = 14})
      : borderRadius = AppRadius.pillAll;

  /// Avatar.
  AppSkeleton.circle({super.key, required double diameter})
      : width = diameter,
        height = diameter,
        borderRadius = BorderRadius.circular(diameter / 2);

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
    upperBound: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 0.7;
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: _controller,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHighest,
            borderRadius: widget.borderRadius,
          ),
        ),
      ),
    );
  }
}

/// Announces "[label]" once for a group of skeletons.
class AppSkeletonGroup extends StatelessWidget {
  final String label;
  final Widget child;

  const AppSkeletonGroup({
    super.key,
    this.label = 'Loading',
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(label: label, liveRegion: true, child: child);
  }
}

/// Skeleton for a list row: avatar plus two lines (chats, likes).
class AppSkeletonListTile extends StatelessWidget {
  const AppSkeletonListTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screen,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          AppSkeleton.circle(diameter: AppSizes.avatarMd * 2),
          const SizedBox(width: AppSpacing.lg),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton.line(width: 140),
                SizedBox(height: AppSpacing.sm),
                AppSkeleton.line(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A column of [AppSkeletonListTile]s, announced as one loading state.
class AppSkeletonList extends StatelessWidget {
  final int itemCount;
  final String label;

  const AppSkeletonList({
    super.key,
    this.itemCount = 6,
    this.label = 'Loading',
  });

  @override
  Widget build(BuildContext context) {
    return AppSkeletonGroup(
      label: label,
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        itemBuilder: (_, __) => const AppSkeletonListTile(),
      ),
    );
  }
}
