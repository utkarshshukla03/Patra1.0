import 'package:flutter/material.dart';

import '../../theme/theme.dart';
import 'app_skeleton.dart';

/// A rounded photo with a loading skeleton, an error fallback, an optional
/// bottom scrim for text and corner slots for badges or buttons. The base
/// for swipe cards, Discover tiles and story previews.
///
/// ```dart
/// AppPhotoCard(
///   imageUrl: user.primaryPhotoUrl,
///   semanticLabel: 'Riya, 21',
///   topLeft: const AppBadge.boosted(),
///   bottom: Text('Riya, 21', style: ...),
///   onTap: () => openProfile(user),
/// )
/// ```
class AppPhotoCard extends StatelessWidget {
  final String imageUrl;

  /// Screen-reader description, e.g. "Riya, 21, Computer Science".
  final String semanticLabel;
  final Widget? topLeft;
  final Widget? topRight;

  /// Content over the bottom scrim (name, age, actions). Use white text.
  final Widget? bottom;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;

  /// Gold border marking a boosted profile.
  final bool highlighted;
  final double? width;
  final double? height;

  const AppPhotoCard({
    super.key,
    required this.imageUrl,
    required this.semanticLabel,
    this.topLeft,
    this.topRight,
    this.bottom,
    this.onTap,
    this.borderRadius = AppRadius.lgAll,
    this.highlighted = false,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;

    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          border:
              highlighted ? Border.all(color: patra.boost, width: 2.5) : null,
          boxShadow: Theme.of(context).brightness == Brightness.light
              ? AppShadows.card
              : null,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Material(
            color: colors.surfaceContainerHigh,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(child: AppNetworkPhoto(url: imageUrl)),
                  if (bottom != null)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: const Alignment(0, 0.05),
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, patra.photoScrim],
                          ),
                        ),
                      ),
                    ),
                  if (topLeft != null)
                    Positioned(
                      top: AppSpacing.md,
                      left: AppSpacing.md,
                      child: topLeft!,
                    ),
                  if (topRight != null)
                    Positioned(
                      top: AppSpacing.sm,
                      right: AppSpacing.sm,
                      child: topRight!,
                    ),
                  if (bottom != null)
                    Positioned(
                      left: AppSpacing.lg,
                      right: AppSpacing.lg,
                      bottom: AppSpacing.lg,
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(color: Colors.white),
                        child: bottom!,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A network photo that fills its box, with a skeleton while it loads and
/// a person placeholder when the URL is empty or fails.
class AppNetworkPhoto extends StatelessWidget {
  final String url;

  const AppNetworkPhoto({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const _PhotoFallback();
    return Image.network(
      url,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const AppSkeleton(borderRadius: BorderRadius.zero),
      errorBuilder: (_, __, ___) => const _PhotoFallback(),
    );
  }
}

class _PhotoFallback extends StatelessWidget {
  const _PhotoFallback();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Icon(
          Icons.person_rounded,
          size: 64,
          color: colors.onPrimaryContainer.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
