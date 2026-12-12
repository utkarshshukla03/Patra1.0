import 'package:flutter/material.dart';

import '../../theme/theme.dart';
import 'app_button.dart';

/// Empty state: an icon, a title, a line of explanation and, ideally, an
/// action that gets the user out of it ("Start swiping", "Edit filters").
/// An empty screen should always offer a next step.
///
/// Centred when its parent gives it a fixed height, and scrolls if the
/// content doesn't fit (small phones, large text).
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  /// Icon colour. Defaults to the brand colour.
  final Color? iconColor;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final content = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg + 4),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon,
                size: 40, color: iconColor ?? colors.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleLarge,
          ),
          if (message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium
                  ?.copyWith(color: context.patra.textSecondary),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.xl),
            AppButton(label: actionLabel!, onPressed: onAction),
          ],
          if (secondaryActionLabel != null && onSecondaryAction != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton.text(
              label: secondaryActionLabel!,
              onPressed: onSecondaryAction,
            ),
          ],
        ],
      ),
    );

    final padded = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: content,
    );

    return LayoutBuilder(builder: (context, constraints) {
      if (!constraints.hasBoundedHeight) return Center(child: padded);
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.maxHeight,
            minWidth: constraints.maxWidth,
          ),
          child: Center(child: padded),
        ),
      );
    });
  }
}

/// Error state with a retry button. Show friendly copy here and log the
/// exception, never the raw `$e`.
class AppErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final String title;

  const AppErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Something went wrong',
  });

  /// For when the network is the likely cause.
  const AppErrorState.offline({
    super.key,
    this.onRetry,
    this.message = 'Check your connection and try again.',
  }) : title = "Can't connect";

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.wifi_off_rounded,
      iconColor: context.colors.error,
      title: title,
      message: message,
      actionLabel: onRetry == null ? null : 'Try again',
      onAction: onRetry,
    );
  }
}

/// Section title with an optional subtitle, a leading icon and a trailing
/// action ("See all").
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.screen,
      AppSpacing.xl,
      AppSpacing.screen,
      AppSpacing.md,
    ),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Semantics(
              header: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleLarge),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: context.text.bodyMedium
                          ?.copyWith(color: context.patra.textSecondary),
                    ),
                ],
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            // Large text shouldn't let the action squeeze the title out.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.4,
              ),
              child: AppButton.text(
                label: actionLabel!,
                onPressed: onAction,
                size: AppButtonSize.small,
              ),
            ),
        ],
      ),
    );
  }
}
