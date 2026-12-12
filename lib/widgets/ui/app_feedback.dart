import 'package:flutter/material.dart';

import '../../theme/theme.dart';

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
    final fg = tone == AppSnackTone.info ? null : Colors.white;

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
