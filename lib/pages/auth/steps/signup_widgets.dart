import 'package:flutter/material.dart';

import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';

/// The sign-up journey as the user sees it, numbered as one flow:
///   1 account (email + password) -> 2 verify email -> 3..9 profile steps.
class SignupSteps {
  static const int total = 9;
  static const int createAccount = 1;
  static const int verifyEmail = 2;

  /// Profile steps (username ... bio) start after account + verification.
  static const int firstProfileStep = 3;
}

/// Widest the sign-up and login forms get on tablets and the web.
const double kAuthMaxWidth = 480;

/// Centres [child] and caps its width at [kAuthMaxWidth].
class AuthWidth extends StatelessWidget {
  final Widget child;

  const AuthWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: kAuthMaxWidth),
        child: child,
      ),
    );
  }
}

/// Progress bar + "Step x of y" shown at the top of every sign-up screen,
/// with an optional action on the right ("Sign out").
class SignupProgressHeader extends StatelessWidget {
  final int step; // 1-based
  final int totalSteps;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SignupProgressHeader({
    super.key,
    required this.step,
    this.totalSteps = SignupSteps.total,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AuthWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, AppSpacing.md, AppSpacing.screen, 0),
        child: Column(
          children: [
            Semantics(
              label: 'Step $step of $totalSteps',
              child: Row(
                children: [
                  for (var i = 0; i < totalSteps; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppDurations.normal,
                        margin: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxs),
                        height: 4,
                        decoration: BoxDecoration(
                          color:
                              i < step ? colors.primary : colors.outlineVariant,
                          borderRadius: AppRadius.pillAll,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: AppSizes.minTapTarget,
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        'Step $step of $totalSteps',
                        style: context.text.labelMedium
                            ?.copyWith(color: context.patra.textSecondary),
                      ),
                    ),
                  ),
                  if (actionLabel != null && onAction != null)
                    AppButton.text(
                      label: actionLabel!,
                      size: AppButtonSize.small,
                      onPressed: onAction,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page body: [child] scrolls when it doesn't fit (small phones, keyboard)
/// while [actions] stay pinned at the bottom, so the main button is always
/// visible.
class SignupStepBody extends StatelessWidget {
  final Widget child;
  final Widget? actions;

  const SignupStepBody({super.key, required this.child, this.actions});

  @override
  Widget build(BuildContext context) {
    return AuthWidth(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
              child: child,
            ),
          ),
          if (actions != null)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: actions,
            ),
        ],
      ),
    );
  }
}

/// Back arrow at the top of every step. A 48px target, aligned with the
/// text below it.
class SignupBackButton extends StatelessWidget {
  /// Null disables it (e.g. while saving).
  final VoidCallback? onPressed;

  const SignupBackButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Transform.translate(
        // Line the icon up with the heading instead of the tap area.
        offset: const Offset(-AppSpacing.md, 0),
        child: IconButton(
          onPressed: onPressed,
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
    );
  }
}

/// Step title + subtitle with the same typography on every screen.
class SignupHeading extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Highlights the subtitle, e.g. "3/10 selected".
  final bool emphasizeSubtitle;

  const SignupHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.emphasizeSubtitle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: context.text.headlineMedium),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: emphasizeSubtitle,
            child: Text(
              subtitle!,
              style: context.text.bodyLarge?.copyWith(
                color: emphasizeSubtitle
                    ? context.colors.primary
                    : context.patra.textSecondary,
                fontWeight: emphasizeSubtitle ? FontWeight.w600 : null,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A short note with an icon, e.g. "You must be 18 or older".
class SignupNote extends StatelessWidget {
  final IconData icon;
  final String text;

  /// Soft pink box instead of plain text, for tips.
  final bool boxed;

  const SignupNote({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.boxed = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = boxed ? colors.onPrimaryContainer : context.patra.textSecondary;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: boxed ? colors.primary : fg),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child:
              Text(text, style: context.text.bodyMedium?.copyWith(color: fg)),
        ),
      ],
    );
    if (!boxed) return row;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: AppRadius.mdAll,
      ),
      child: row,
    );
  }
}

/// Main call-to-action. Disabled when [onPressed] is null.
class SignupPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;

  const SignupPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton(
      label: label,
      icon: icon,
      isLoading: isLoading,
      expand: true,
      onPressed: onPressed,
    );
  }
}

/// Secondary action next to the primary button (e.g. "Skip").
class SignupSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const SignupSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return AppButton.secondary(
      label: label,
      expand: true,
      onPressed: onPressed,
    );
  }
}

/// Primary button, optionally with a secondary one on the left, plus the
/// bottom spacing every step uses.
class SignupActions extends StatelessWidget {
  final Widget primary;
  final Widget? secondary;

  const SignupActions({super.key, required this.primary, this.secondary});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.lg),
      child: secondary == null
          ? primary
          : Row(
              children: [
                Expanded(child: secondary!),
                const SizedBox(width: AppSpacing.md),
                Expanded(flex: 2, child: primary),
              ],
            ),
    );
  }
}

/// A row of choice chips with even spacing.
class SignupChipWrap extends StatelessWidget {
  final List<Widget> children;

  const SignupChipWrap({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: children,
    );
  }
}

/// A form-level error (connection, too many attempts) shown above the
/// buttons and read out when it appears.
class AuthErrorBanner extends StatelessWidget {
  final String message;

  const AuthErrorBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: AppRadius.mdAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 20, color: colors.onErrorContainer),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium
                    ?.copyWith(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
