import 'package:flutter/material.dart';

/// The sign-up journey as the user sees it, numbered as one flow:
///   1 account (email + password) -> 2 verify code -> 3..9 profile steps.
class SignupSteps {
  static const int total = 9;
  static const int createAccount = 1;
  static const int verifyEmail = 2;

  /// Profile steps (username ... bio) start after account + verification.
  static const int firstProfileStep = 3;
}

/// Progress bar + "Step x of y" shown at the top of every sign-up screen.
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(25, 16, 25, 8),
      child: Column(
        children: [
          Semantics(
            label: 'Step $step of $totalSteps',
            child: Row(
              children: List.generate(totalSteps, (index) {
                final isDone = index < step;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDone
                          ? (index == step - 1
                              ? Colors.pink
                              : Colors.pink.withOpacity(0.7))
                          : Colors.grey.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ExcludeSemantics(
                child: Text(
                  'Step $step of $totalSteps',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey[600],
                    backgroundColor: Colors.grey.withOpacity(0.1),
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(actionLabel!),
                )
              else
                const SizedBox(height: 32),
            ],
          ),
        ],
      ),
    );
  }
}

/// Page body: [child] scrolls when it doesn't fit (small phones, keyboard)
/// while [actions] stay pinned at the bottom, so the main button is always
/// visible. When the content is short it fills the space above the actions.
class SignupStepBody extends StatelessWidget {
  final Widget child;
  final Widget? actions;

  const SignupStepBody({super.key, required this.child, this.actions});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 25),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(child: child),
              ),
            ),
          ),
        ),
        if (actions != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: actions,
          ),
      ],
    );
  }
}

/// Back arrow used at the top of every step.
class SignupBackButton extends StatelessWidget {
  final VoidCallback onPressed;

  const SignupBackButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'Back',
        padding: EdgeInsets.zero,
        alignment: Alignment.centerLeft,
        icon: Icon(Icons.arrow_back_ios, color: Colors.grey[600], size: 24),
      ),
    );
  }
}

/// Step title + subtitle with the same typography on every screen.
class SignupHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Color? subtitleColor;

  const SignupHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
            height: 1.25,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 12),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 16,
              color: subtitleColor ?? Colors.grey[600],
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}

/// Main call-to-action (pink gradient). Disabled when [onPressed] is null.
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
    final enabled = onPressed != null && !isLoading;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: enabled
                  ? [Colors.pink, Colors.pink.shade700]
                  : [Colors.grey.shade300, Colors.grey.shade400],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: Colors.pink.withOpacity(0.3),
                      spreadRadius: 1,
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 56,
              child: Center(
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : ExcludeSemantics(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              style: TextStyle(
                                color:
                                    enabled ? Colors.white : Colors.grey[600],
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (icon != null) ...[
                              const SizedBox(width: 8),
                              Icon(icon,
                                  size: 20,
                                  color: enabled
                                      ? Colors.white
                                      : Colors.grey[600]),
                            ],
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
    return SizedBox(
      height: 56,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.grey[700],
          side: BorderSide(color: Colors.grey.withOpacity(0.4)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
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
      padding: const EdgeInsets.only(top: 12, bottom: 20),
      child: secondary == null
          ? SizedBox(width: double.infinity, child: primary)
          : Row(
              children: [
                Expanded(child: secondary!),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: primary),
              ],
            ),
    );
  }
}
