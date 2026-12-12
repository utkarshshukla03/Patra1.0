import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../utils/profile_utils.dart';
import 'ui/ui.dart';
import 'user_avatar.dart';

/// What the user chose on the match screen.
enum MatchCelebrationAction { sendMessage, keepSwiping }

/// Shows the "It's a match!" screen and waits for the user to choose.
/// Back counts as "Keep swiping".
Future<MatchCelebrationAction> showMatchCelebration(
  BuildContext context, {
  required Map<String, dynamic> currentUserData,
  required Map<String, dynamic> matchedUserData,
}) async {
  final result = await Navigator.of(context, rootNavigator: true).push(
    MatchCelebration.route(
      context,
      currentUserData: currentUserData,
      matchedUserData: matchedUserData,
    ),
  );
  return result ?? MatchCelebrationAction.keepSwiping;
}

/// Full-screen "It's a match!" moment: both photos, who matched, and the
/// next step (send a message, or keep swiping).
///
/// It stays until the user chooses, so there's time to read it with a
/// screen reader or large text. With reduce motion on, it appears without
/// the entrance animation.
class MatchCelebration extends StatefulWidget {
  /// The signed-in user's profile snapshot ({name, photo}).
  final Map<String, dynamic> currentUserData;

  /// The other person's profile snapshot ({name, photo}).
  final Map<String, dynamic> matchedUserData;
  final VoidCallback onSendMessage;
  final VoidCallback onKeepSwiping;

  const MatchCelebration({
    super.key,
    required this.currentUserData,
    required this.matchedUserData,
    required this.onSendMessage,
    required this.onKeepSwiping,
  });

  /// A route for [Navigator.push], completing with the user's choice (null
  /// if it's removed without one). Keep it to remove the screen yourself,
  /// for example on sign-out.
  static RawDialogRoute<MatchCelebrationAction> route(
    BuildContext context, {
    required Map<String, dynamic> currentUserData,
    required Map<String, dynamic> matchedUserData,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RawDialogRoute<MatchCelebrationAction>(
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      transitionDuration: reduceMotion ? Duration.zero : AppDurations.normal,
      transitionBuilder: (context, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
      pageBuilder: (context, _, __) => MatchCelebration(
        currentUserData: currentUserData,
        matchedUserData: matchedUserData,
        onSendMessage: () =>
            Navigator.of(context).pop(MatchCelebrationAction.sendMessage),
        onKeepSwiping: () =>
            Navigator.of(context).pop(MatchCelebrationAction.keepSwiping),
      ),
    );
  }

  @override
  State<MatchCelebration> createState() => _MatchCelebrationState();
}

class _MatchCelebrationState extends State<MatchCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else if (!_entrance.isAnimating && _entrance.value == 0) {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end, Curve curve) =>
      CurvedAnimation(
        parent: _entrance,
        curve: Interval(begin, end, curve: curve),
      );

  @override
  Widget build(BuildContext context) {
    final rawName = ProfileUtils.snapshotName(widget.matchedUserData);
    final name = rawName == 'Unknown' ? null : rawName;
    final subtitle = name == null
        ? 'You both liked each other.'
        : 'You and $name liked each other.';

    final avatars = _interval(0, 0.6, Curves.easeOutBack);
    final heart = _interval(0.35, 0.8, Curves.easeOutBack);
    final text = _interval(0.5, 1, Curves.easeOut);

    // White buttons with brand text on the brand background.
    final buttonTheme = context.theme.copyWith(
      colorScheme: context.colors.copyWith(
        primary: Colors.white,
        onPrimary: AppColors.brand,
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.brandDeep, AppColors.brand],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: ExcludeSemantics(child: _FloatingHearts(_entrance)),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                    vertical: AppSpacing.xl,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - AppSpacing.xl * 2,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ExcludeSemantics(
                              child: _Avatars(
                                myPhoto: ProfileUtils.snapshotPhoto(
                                    widget.currentUserData),
                                theirPhoto: ProfileUtils.snapshotPhoto(
                                    widget.matchedUserData),
                                slide: avatars,
                                heart: heart,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxl),
                            FadeTransition(
                              opacity: text,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    header: true,
                                    namesRoute: true,
                                    child: Text(
                                      'It\'s a match!',
                                      textAlign: TextAlign.center,
                                      style:
                                          context.text.displaySmall?.copyWith(
                                        color: Colors.white,
                                        fontSize: 40,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    subtitle,
                                    textAlign: TextAlign.center,
                                    style: context.text.bodyLarge?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxl),
                            Theme(
                              data: buttonTheme,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AppButton(
                                    label: 'Send a message',
                                    icon: Icons.chat_bubble_rounded,
                                    expand: true,
                                    onPressed: widget.onSendMessage,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  AppButton.text(
                                    label: 'Keep swiping',
                                    expand: true,
                                    onPressed: widget.onKeepSwiping,
                                  ),
                                ],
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
          ],
        ),
      ),
    );
  }
}

/// Both photos sliding in from the sides and overlapping, with a heart
/// between them.
class _Avatars extends StatelessWidget {
  static const double _radius = 56;
  static const double _ring = 4;
  static const double _overlap = 28;
  static const double _heartSize = 52;

  final String myPhoto;
  final String theirPhoto;
  final Animation<double> slide;
  final Animation<double> heart;

  const _Avatars({
    required this.myPhoto,
    required this.theirPhoto,
    required this.slide,
    required this.heart,
  });

  @override
  Widget build(BuildContext context) {
    const diameter = (_radius + _ring) * 2;
    return Center(
      child: SizedBox(
        width: diameter * 2 - _overlap,
        height: diameter,
        child: AnimatedBuilder(
          animation: Listenable.merge([slide, heart]),
          builder: (context, _) {
            final t = slide.value;
            final away = (1 - t) * 60;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: _photo(myPhoto, dx: -away, turns: -0.02 * t),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: _photo(theirPhoto, dx: away, turns: 0.02 * t),
                ),
                Center(
                  child: Transform.scale(
                    scale: heart.value,
                    child: Container(
                      width: _heartSize,
                      height: _heartSize,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.floating,
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: AppColors.brandBright,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _photo(String url, {required double dx, required double turns}) {
    return Opacity(
      opacity: slide.value.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(dx, 0),
        child: Transform.rotate(
          angle: turns * 2 * 3.141592653589793,
          child: Container(
            padding: const EdgeInsets.all(_ring),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: AppShadows.floating,
            ),
            child: UserAvatar(photoUrl: url, radius: _radius),
          ),
        ),
      ),
    );
  }
}

/// Soft hearts that drift up once during the entrance, then stay put.
class _FloatingHearts extends StatelessWidget {
  final Animation<double> progress;

  const _FloatingHearts(this.progress);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        return AnimatedBuilder(
          animation: progress,
          builder: (context, _) {
            final t = Curves.easeOut.transform(progress.value);
            return Stack(
              children: [
                for (var i = 0; i < 10; i++)
                  Positioned(
                    left: w * (((i * 37) % 100) / 100) - 12,
                    top: h * (0.08 + 0.09 * i) + (1 - t) * h * 0.25,
                    child: Icon(
                      Icons.favorite_rounded,
                      size: 18.0 + (i * 7) % 16,
                      color: Colors.white.withValues(alpha: 0.12 * t),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
