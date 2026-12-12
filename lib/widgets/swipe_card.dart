import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../models/user.dart' as user_model;
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import 'ui/ui.dart';

/// One profile in the swipe deck.
///
/// - Tap the left or right half of the photo to step through photos; the
///   dashes at the top show which photo is on screen.
/// - Tap the name area, or the arrow button, to open the full profile.
/// - While dragging, a LIKE / NOPE / SUPER LIKE stamp fades in with the drag.
/// - The ⋯ menu (front card only) reports or blocks without matching.
///
/// Give it `key: ValueKey(user.uid)` so the photo position resets per person.
class SwipeCard extends StatefulWidget {
  final user_model.User user;
  final bool boosted;

  /// Only the front card shows the safety menu and takes taps.
  final bool isFront;

  /// Drag progress from the swiper: 100 = at the swipe threshold.
  /// Positive x is right (like), negative y is up (super like).
  final int horizontalPercent;
  final int verticalPercent;

  final VoidCallback onOpenProfile;

  /// Called after this person was blocked (from the ⋯ menu).
  final VoidCallback onRemoved;

  const SwipeCard({
    super.key,
    required this.user,
    required this.onOpenProfile,
    required this.onRemoved,
    this.boosted = false,
    this.isFront = false,
    this.horizontalPercent = 0,
    this.verticalPercent = 0,
  });

  /// Photos to show, primary first, skipping empty URLs. May be empty.
  static List<String> photosOf(user_model.User user) {
    final urls = [
      ...?user.photoUrls,
      if (user.photoUrls == null || user.photoUrls!.isEmpty)
        user.primaryPhotoUrl,
    ];
    return [
      for (final url in urls)
        if (url.trim().isNotEmpty) url
    ];
  }

  @override
  State<SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<SwipeCard> {
  int _photoIndex = 0;

  List<String> get _photos => SwipeCard.photosOf(widget.user);

  void _showPhoto(int delta) {
    final photos = _photos;
    final next = _photoIndex + delta;
    if (next < 0 || next >= photos.length) {
      // At the first or last photo: a small bump says "no more".
      HapticFeedback.lightImpact();
      return;
    }
    setState(() => _photoIndex = next);
    // Warm the cache for the photo after this one.
    if (next + 1 < photos.length) {
      precacheImage(NetworkImage(photos[next + 1]), context,
          onError: (_, __) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final photos = _photos;
    final index = photos.isEmpty ? 0 : _photoIndex.clamp(0, photos.length - 1);
    final name = TextUtils.formatUsername(user.username);
    final age = user.ageLabel;
    final title = age.isEmpty ? name : '$name, $age';
    final interests = user.interests ?? const <String>[];
    final bio = user.bio?.trim() ?? '';
    final location = user.location?.trim() ?? '';
    final patra = context.patra;

    final semanticsLabel = [
      title,
      'verified student',
      if (widget.boosted) 'boosted',
      if (location.isNotEmpty) location,
      if (bio.isNotEmpty) bio,
      if (photos.length > 1) 'photo ${index + 1} of ${photos.length}',
    ].join('. ');

    return Semantics(
      container: true,
      label: semanticsLabel,
      customSemanticsActions: widget.isFront
          ? {
              const CustomSemanticsAction(label: 'View full profile'):
                  widget.onOpenProfile,
              if (photos.length > 1) ...{
                const CustomSemanticsAction(label: 'Next photo'): () =>
                    _showPhoto(1),
                const CustomSemanticsAction(label: 'Previous photo'): () =>
                    _showPhoto(-1),
              },
            }
          : null,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: AppRadius.xlAll,
          boxShadow: AppShadows.card,
        ),
        child: ClipRRect(
          borderRadius: AppRadius.xlAll,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: AppNetworkPhoto(
                  key: ValueKey(photos.isEmpty ? '' : photos[index]),
                  url: photos.isEmpty ? '' : photos[index],
                ),
              ),

              // Tap zones: left half = previous photo, right half = next.
              // With one photo, tapping it opens the profile.
              if (widget.isFront)
                ExcludeSemantics(
                  child: photos.length > 1
                      ? Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _showPhoto(-1),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _showPhoto(1),
                              ),
                            ),
                          ],
                        )
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onOpenProfile,
                        ),
                ),

              // Bottom scrim so the white text reads on any photo.
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: const Alignment(0, 0.15),
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, patra.photoScrim],
                    ),
                  ),
                ),
              ),

              // Top scrim, keeps the dashes and ⋯ visible on bright photos.
              const IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: 96,
                    width: double.infinity,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x66000000), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              if (photos.length > 1)
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  child: ExcludeSemantics(
                    child: _PhotoDashes(count: photos.length, current: index),
                  ),
                ),

              if (widget.boosted)
                const Positioned(
                  top: AppSpacing.xl,
                  left: AppSpacing.md,
                  child: AppBadge.boosted(),
                ),

              if (widget.isFront)
                Positioned(
                  top: AppSpacing.md,
                  right: AppSpacing.xs,
                  child: SafetyMenuButton(
                    userId: user.uid,
                    userName: name,
                    iconColor: Colors.white,
                    onRemoved: widget.onRemoved,
                  ),
                ),

              // Name, details and the open-profile button.
              Positioned(
                left: AppSpacing.lg,
                right: AppSpacing.sm,
                bottom: AppSpacing.lg,
                child: ExcludeSemantics(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.isFront ? widget.onOpenProfile : null,
                    child: _CardDetails(
                      title: title,
                      location: location,
                      bio: bio,
                      interests: interests,
                      onOpenProfile:
                          widget.isFront ? widget.onOpenProfile : null,
                    ),
                  ),
                ),
              ),

              _SwipeStamps(
                horizontalPercent: widget.horizontalPercent,
                verticalPercent: widget.verticalPercent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardDetails extends StatelessWidget {
  final String title;
  final String location;
  final String bio;
  final List<String> interests;
  final VoidCallback? onOpenProfile;

  const _CardDetails({
    required this.title,
    required this.location,
    required this.bio,
    required this.interests,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    const white = Colors.white;
    const shadow = [Shadow(color: Color(0x66000000), blurRadius: 8)];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.headlineSmall?.copyWith(
                        color: white,
                        fontSize: 28,
                        shadows: shadow,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  // Every account is a verified college email.
                  const VerifiedMark(size: 22, color: white),
                ],
              ),
              if (location.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 16, color: white),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium
                            ?.copyWith(color: white, shadows: shadow),
                      ),
                    ),
                  ],
                ),
              ],
              if (bio.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: white.withValues(alpha: 0.92),
                    shadows: shadow,
                  ),
                ),
              ],
              if (interests.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs + 2,
                  runSpacing: AppSpacing.xs + 2,
                  children: [
                    for (final interest in interests.take(3))
                      AppTag(label: interest, onPhoto: true),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (onOpenProfile != null)
          IconButton(
            tooltip: 'View full profile',
            onPressed: onOpenProfile,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              foregroundColor: white,
            ),
            icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 28),
          ),
      ],
    );
  }
}

class _PhotoDashes extends StatelessWidget {
  final int count;
  final int current;

  const _PhotoDashes({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: i == current
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.4),
                borderRadius: AppRadius.pillAll,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// LIKE / NOPE / SUPER LIKE labels that fade in as the card is dragged.
class _SwipeStamps extends StatelessWidget {
  final int horizontalPercent;
  final int verticalPercent;

  const _SwipeStamps({
    required this.horizontalPercent,
    required this.verticalPercent,
  });

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    final h = horizontalPercent / 100;
    final v = verticalPercent / 100;
    final up = v < 0 && v.abs() > h.abs();

    double fade(double progress) => (progress.clamp(0.0, 1.0) - 0.15) / 0.85;

    final likeOpacity = up ? 0.0 : fade(h).clamp(0.0, 1.0);
    final nopeOpacity = up ? 0.0 : fade(-h).clamp(0.0, 1.0);
    final superOpacity = up ? fade(-v).clamp(0.0, 1.0) : 0.0;

    if (likeOpacity == 0 && nopeOpacity == 0 && superOpacity == 0) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Positioned(
              top: AppSpacing.xxxl,
              left: AppSpacing.xl,
              child: _Stamp(
                label: 'LIKE',
                color: patra.like,
                angle: -0.25,
                opacity: likeOpacity,
              ),
            ),
            Positioned(
              top: AppSpacing.xxxl,
              right: AppSpacing.xl,
              child: _Stamp(
                label: 'NOPE',
                color: patra.pass,
                angle: 0.25,
                opacity: nopeOpacity,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 160,
              child: Center(
                child: _Stamp(
                  label: 'SUPER LIKE',
                  color: patra.superLike,
                  angle: -0.1,
                  opacity: superOpacity,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  final String label;
  final Color color;
  final double angle;
  final double opacity;

  const _Stamp({
    required this.label,
    required this.color,
    required this.angle,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    return Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: angle,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: color,
            borderRadius: AppRadius.smAll,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Text(
            label,
            style: context.text.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
        ),
      ),
    );
  }
}
