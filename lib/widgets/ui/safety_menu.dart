import 'package:flutter/material.dart';

import '../../services/matches_service.dart';
import '../../services/safety_service.dart';
import '../../theme/theme.dart';
import 'app_button.dart';
import 'app_feedback.dart';
import 'app_text_field.dart';

/// Report, block and unmatch: confirmations, service calls and feedback.
///
/// Use these anywhere another person appears (swipe card, profile, story,
/// likes list, chat), so a user can report someone before matching them.
/// Each method shows its own result message and returns true when the
/// action went through, so the caller can close the screen or drop the
/// person from a list.
abstract final class SafetyActions {
  static Future<bool> unmatch(
    BuildContext context, {
    required String matchId,
    required String userName,
  }) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Unmatch $userName?',
      message: "You won't be able to message each other any more. "
          "This can't be undone.",
      confirmLabel: 'Unmatch',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return false;

    final ok = await MatchesService.unmatch(matchId);
    if (!context.mounted) return ok;
    if (ok) {
      AppSnackbar.show(context, 'You unmatched $userName.');
    } else {
      AppSnackbar.error(context, "Couldn't unmatch. Try again.");
    }
    return ok;
  }

  static Future<bool> block(
    BuildContext context, {
    required String userId,
    required String userName,
    String? matchId,
  }) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Block $userName?',
      message: "They won't be able to see or message you, and you won't "
          'see them anywhere in Patra. They are not told.',
      confirmLabel: 'Block',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return false;
    return _doBlock(context,
        userId: userId, userName: userName, matchId: matchId);
  }

  static Future<bool> _doBlock(
    BuildContext context, {
    required String userId,
    required String userName,
    String? matchId,
  }) async {
    final ok = await SafetyService.blockUser(userId, matchId: matchId);
    if (!context.mounted) return ok;
    if (ok) {
      AppSnackbar.show(context, 'You blocked $userName.');
    } else {
      AppSnackbar.error(context, "Couldn't block. Try again.");
    }
    return ok;
  }

  /// Reason, then optional details (required for "Other"), then an offer
  /// to also block. Returns true if the person ended up blocked.
  static Future<bool> report(
    BuildContext context, {
    required String userId,
    required String userName,
    String? matchId,
  }) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReportReasonSheet(userName: userName),
    );
    if (reason == null || !context.mounted) return false;

    final details = await showDialog<String>(
      context: context,
      builder: (_) => _ReportDetailsDialog(reason: reason),
    );
    if (details == null || !context.mounted) return false;

    final ok = await SafetyService.reportUser(
      reportedUserId: userId,
      reason: reason,
      details: details,
      matchId: matchId,
    );
    if (!context.mounted) return false;
    if (!ok) {
      AppSnackbar.error(context, "Couldn't send your report. Try again.");
      return false;
    }

    final alsoBlock = await showAppConfirmDialog(
      context,
      title: 'Thanks for telling us',
      message: 'Our team will review your report. $userName is not told '
          'who reported them.\n\nDo you also want to block $userName?',
      confirmLabel: 'Block',
      cancelLabel: 'Not now',
      destructive: true,
    );
    if (!alsoBlock || !context.mounted) {
      if (context.mounted) AppSnackbar.success(context, 'Report sent.');
      return false;
    }
    return _doBlock(context,
        userId: userId, userName: userName, matchId: matchId);
  }
}

/// The choices in the ⋯ menu for another person.
enum SafetyAction { viewProfile, report, block, unmatch }

/// Opens the ⋯ menu as a bottom sheet and runs what the user picks:
/// View profile (only with [onViewProfile]), Report, Block, Unmatch (for a
/// match) and Cancel. Returns true when the person was removed (blocked or
/// unmatched), so the caller can close the screen or drop them from a list.
Future<bool> showSafetyMenu(
  BuildContext context, {
  required String userId,
  required String userName,
  String? matchId,
  bool canUnmatch = true,
  Future<void> Function()? onViewProfile,
}) async {
  final action = await showAppActionSheet<SafetyAction>(
    context,
    title: userName,
    options: safetyMenuOptions(
      showViewProfile: onViewProfile != null,
      showUnmatch: matchId != null && canUnmatch,
    ),
  );
  if (action == null || !context.mounted) return false;
  switch (action) {
    case SafetyAction.viewProfile:
      await onViewProfile!();
      return false;
    case SafetyAction.report:
      return SafetyActions.report(context,
          userId: userId, userName: userName, matchId: matchId);
    case SafetyAction.block:
      return SafetyActions.block(context,
          userId: userId, userName: userName, matchId: matchId);
    case SafetyAction.unmatch:
      return SafetyActions.unmatch(context,
          matchId: matchId!, userName: userName);
  }
}

/// The options [showSafetyMenu] offers, in order.
List<AppSheetOption<SafetyAction>> safetyMenuOptions({
  bool showViewProfile = false,
  bool showUnmatch = false,
}) =>
    [
      if (showViewProfile)
        const AppSheetOption(
          value: SafetyAction.viewProfile,
          icon: Icons.person_outline_rounded,
          label: 'View profile',
        ),
      const AppSheetOption(
        value: SafetyAction.report,
        icon: Icons.flag_outlined,
        label: 'Report',
      ),
      const AppSheetOption(
        value: SafetyAction.block,
        icon: Icons.block_rounded,
        label: 'Block',
        destructive: true,
      ),
      if (showUnmatch)
        const AppSheetOption(
          value: SafetyAction.unmatch,
          icon: Icons.heart_broken_outlined,
          label: 'Unmatch',
          destructive: true,
        ),
    ];

/// The ⋯ button that opens Report / Block / Unmatch / Cancel for a person
/// (see [showSafetyMenu]).
///
/// [onRemoved] runs after a successful unmatch or block (including "block"
/// at the end of a report). Use it to close the screen or drop the person
/// from a list.
class SafetyMenuButton extends StatelessWidget {
  final String userId;

  /// Display name as shown in the UI, e.g. "Riya".
  final String userName;

  /// Set when the two people are matched: enables Unmatch and ends the
  /// match on block.
  final String? matchId;

  final bool canUnmatch;
  final VoidCallback? onRemoved;

  /// Icon colour. Use white on photos.
  final Color? iconColor;

  const SafetyMenuButton({
    super.key,
    required this.userId,
    required this.userName,
    this.matchId,
    this.canUnmatch = true,
    this.onRemoved,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Safety options for $userName',
      icon: Icon(Icons.more_vert_rounded,
          color: iconColor ?? context.patra.textSecondary),
      onPressed: () async {
        final removed = await showSafetyMenu(
          context,
          userId: userId,
          userName: userName,
          matchId: matchId,
          canUnmatch: canUnmatch,
        );
        if (removed) onRemoved?.call();
      },
    );
  }
}

class _ReportReasonSheet extends StatelessWidget {
  final String userName;

  const _ReportReasonSheet({required this.userName});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
            child: Semantics(
              header: true,
              child: Text('Report $userName', style: context.text.titleLarge),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
            child: Text(
              "What's wrong? Your report is private.",
              style: context.text.bodyMedium
                  ?.copyWith(color: context.patra.textSecondary),
            ),
          ),
          for (final reason in SafetyService.reportReasons)
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              title: Text(reason),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.pop(context, reason),
            ),
        ],
      ),
    );
  }
}

/// Returns the details text ('' if left empty), or null if cancelled.
class _ReportDetailsDialog extends StatefulWidget {
  final String reason;

  const _ReportDetailsDialog({required this.reason});

  @override
  State<_ReportDetailsDialog> createState() => _ReportDetailsDialogState();
}

class _ReportDetailsDialogState extends State<_ReportDetailsDialog> {
  final _controller = TextEditingController();

  bool get _detailsRequired => widget.reason == 'Other';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = !_detailsRequired || _controller.text.trim().isNotEmpty;
    return AlertDialog(
      title: Text(widget.reason),
      scrollable: true,
      content: AppTextField(
        controller: _controller,
        autofocus: true,
        hint: _detailsRequired
            ? 'Tell us what happened'
            : 'Add details (optional)',
        minLines: 3,
        maxLines: 6,
        maxLength: 500,
        showCounter: true,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        AppButton.text(
          label: 'Cancel',
          size: AppButtonSize.small,
          onPressed: () => Navigator.pop(context),
        ),
        AppButton(
          label: 'Send report',
          size: AppButtonSize.small,
          onPressed: canSend
              ? () => Navigator.pop(context, _controller.text.trim())
              : null,
        ),
      ],
    );
  }
}
