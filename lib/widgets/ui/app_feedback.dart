import 'package:flutter/material.dart';

import '../../theme/theme.dart';
import 'app_button.dart';

enum AppSnackTone { info, success, error }

/// Short messages at the bottom of the screen.
///
/// Keep them for results the user can't otherwise see ("Report sent",
/// "Couldn't send message"). Don't confirm every like: the card leaving the
/// deck already says it.
abstract final class AppSnackbar {
  static void show(
    BuildContext context,
    String message, {
    AppSnackTone tone = AppSnackTone.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) {
    final colors = context.colors;
    final patra = context.patra;
    final (Color? bg, IconData? icon) = switch (tone) {
      AppSnackTone.info => (null, null),
      AppSnackTone.success => (patra.success, Icons.check_circle_rounded),
      AppSnackTone.error => (colors.error, Icons.error_rounded),
    };
    // Success and error colours are light in dark mode: pick a readable
    // text colour for the background.
    final fg = bg == null ? null : onColor(bg);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: bg,
        duration: duration,
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Text(message, style: TextStyle(color: fg)),
            ),
          ],
        ),
        action: actionLabel == null || onAction == null
            ? null
            : SnackBarAction(
                label: actionLabel,
                textColor: fg,
                onPressed: onAction,
              ),
      ));
  }

  static void success(BuildContext context, String message) =>
      show(context, message, tone: AppSnackTone.success);

  static void error(BuildContext context, String message) =>
      show(context, message, tone: AppSnackTone.error);
}

/// Asks the user to confirm an action. Returns true only if they confirm.
/// Set [destructive] for actions that can't be undone (unmatch, block,
/// delete); the confirm button turns red.
Future<bool> showAppConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = context.colors;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: context.patra.textSecondary,
            ),
            child: Text(cancelLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: destructive ? colors.error : colors.primary,
            ),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// One choice in [showAppActionSheet].
class AppSheetOption<T> {
  final T value;
  final IconData icon;
  final String label;

  /// Red, for actions that remove or can't be undone (block, delete).
  final bool destructive;

  /// The current choice, for sheets that pick a setting: shows a check.
  final bool selected;

  const AppSheetOption({
    required this.value,
    required this.icon,
    required this.label,
    this.destructive = false,
    this.selected = false,
  });
}

/// A bottom sheet of choices with a title and a Cancel button. Returns the
/// chosen option's value, or null for Cancel or a swipe down.
Future<T?> showAppActionSheet<T>(
  BuildContext context, {
  required String title,
  required List<AppSheetOption<T>> options,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    // Size to the options, and scroll at large text sizes.
    isScrollControlled: true,
    builder: (_) => AppActionSheet<T>(title: title, options: options),
  );
}

/// The sheet behind [showAppActionSheet]. Pops the chosen value, or null
/// for Cancel.
class AppActionSheet<T> extends StatelessWidget {
  final String title;
  final List<AppSheetOption<T>> options;

  const AppActionSheet({super.key, required this.title, required this.options});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: context.text.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          for (final option in options)
            Builder(builder: (context) {
              final color =
                  option.destructive ? colors.error : colors.onSurface;
              return ListTile(
                minTileHeight: AppSizes.minTapTarget + AppSpacing.sm,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
                leading: Icon(option.icon, color: color),
                title: Text(option.label, style: TextStyle(color: color)),
                selected: option.selected,
                trailing: option.selected
                    ? Icon(Icons.check_rounded, color: colors.primary)
                    : null,
                onTap: () => Navigator.pop(context, option.value),
              );
            }),
          const Divider(height: AppSpacing.lg),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
            child: AppButton.secondary(
              label: 'Cancel',
              expand: true,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}
