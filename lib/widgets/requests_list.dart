import 'package:flutter/material.dart';

import '../models/like_request.dart';
import '../theme/theme.dart';
import 'patra_nav_bar.dart';
import 'request_card.dart';
import 'ui/ui.dart';

/// People who liked the current user and are waiting for an answer.
///
/// The list comes straight from `RequestsService.watchPendingRequests`:
/// once someone is liked back, passed or blocked, the stream drops them, so
/// this widget keeps no copy of its own.
class RequestsList extends StatelessWidget {
  final List<LikeRequest> requests;

  /// Like back. Resolves to true when it went through.
  final Future<bool> Function(LikeRequest request) onAccept;

  /// Pass. Resolves to true when it went through.
  final Future<bool> Function(LikeRequest request) onDismiss;

  /// Switches to the swipe deck, offered when the list is empty.
  final VoidCallback? onStartSwiping;

  const RequestsList({
    super.key,
    required this.requests,
    required this.onAccept,
    required this.onDismiss,
    this.onStartSwiping,
  });

  @override
  Widget build(BuildContext context) {
    if (requests.isEmpty) {
      return AppEmptyState(
        icon: Icons.favorite_border_rounded,
        title: 'No likes yet',
        message: 'When someone likes you, they show up here. Like them back '
            'and it’s a match.',
        actionLabel: onStartSwiping == null ? null : 'Start swiping',
        onAction: onStartSwiping,
      );
    }

    return ListView.separated(
      padding: EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: PatraNavBar.clearance(context),
      ),
      itemCount: requests.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final request = requests[index];
        return RequestCard(
          key: ValueKey(request.fromUserId),
          request: request,
          onAccept: () => onAccept(request),
          onDismiss: () => onDismiss(request),
        );
      },
    );
  }
}
