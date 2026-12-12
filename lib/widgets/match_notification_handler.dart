import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/match_notification.dart';
import '../pages/chat_thread_page.dart';
import '../services/match_notification_service.dart';
import '../utils/profile_utils.dart';
import 'match_animation_overlay.dart';

/// Shows the "It's a match!" screen for unread match notifications, one at
/// a time, and opens the chat if the user chooses "Send a message".
///
/// Mount this inside the signed-in part of the app (it is created and
/// disposed together with the main navigation), so it always listens for the
/// right user.
class MatchNotificationHandler extends StatefulWidget {
  final Widget child;

  const MatchNotificationHandler({
    super.key,
    required this.child,
  });

  @override
  State<MatchNotificationHandler> createState() =>
      _MatchNotificationHandlerState();
}

class _MatchNotificationHandlerState extends State<MatchNotificationHandler> {
  StreamSubscription<List<MatchNotification>>? _subscription;
  List<MatchNotification> _pending = [];

  /// True from showing a match until the user is back (including time
  /// spent in the chat they opened from it), so matches don't stack.
  bool _busy = false;
  Route<MatchCelebrationAction>? _route;
  NavigatorState? _navigator;

  @override
  void initState() {
    super.initState();
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    _subscription =
        MatchNotificationService.getUnreadNotifications(currentUser.uid).listen(
      (notifications) {
        _pending = notifications;
        _showNextIfIdle();
      },
      onError: (error) => debugPrint('Match notification stream error: $error'),
    );
  }

  Future<void> _showNextIfIdle() async {
    if (!mounted || _busy || _pending.isEmpty) return;
    _busy = true;
    final notification = _pending.first;
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = MatchCelebration.route(
      context,
      currentUserData: notification.toUserData,
      matchedUserData: notification.fromUserData,
    );
    _navigator = navigator;
    _route = route;

    final action = await navigator.push(route);
    _route = null;
    // Removed on sign-out: leave it unread so it shows next time.
    if (!mounted) return;

    _pending.removeWhere((n) => n.id == notification.id);
    MatchNotificationService.markAsRead(notification.id);

    if (action == MatchCelebrationAction.sendMessage &&
        notification.matchId.isNotEmpty) {
      await navigator.push(MaterialPageRoute(
        builder: (_) => ChatThreadPage(
          matchId: notification.matchId,
          otherUserId: notification.fromUserId,
          otherUserName: ProfileUtils.snapshotName(notification.fromUserData),
          otherUserPhoto: ProfileUtils.snapshotPhoto(notification.fromUserData),
        ),
      ));
      if (!mounted) return;
    }

    _busy = false;
    _showNextIfIdle();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    // Don't leave the match screen over the login page after sign-out. The
    // navigator can't change while the tree is being torn down, so wait a
    // frame.
    final route = _route;
    final navigator = _navigator;
    if (route != null && navigator != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (route.isActive && navigator.mounted) navigator.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
