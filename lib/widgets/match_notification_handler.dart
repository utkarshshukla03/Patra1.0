import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/match_notification_service.dart';
import '../models/match_notification.dart';
import 'match_animation_overlay.dart';

/// Shows the "It's a match" animation for unread match notifications.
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
  OverlayEntry? _overlayEntry;
  String? _showingNotificationId;
  List<MatchNotification> _pending = [];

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
      onError: (error) => print('❌ Match notification stream error: $error'),
    );
  }

  void _showNextIfIdle() {
    if (!mounted || _overlayEntry != null || _pending.isEmpty) return;
    final notification = _pending.first;
    _showingNotificationId = notification.id;

    _overlayEntry = OverlayEntry(
      builder: (context) => MatchAnimationOverlay(
        currentUserData: notification.toUserData,
        matchedUserData: notification.fromUserData,
        onComplete: () => _onAnimationComplete(notification.id),
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _onAnimationComplete(String notificationId) {
    // Ignore late callbacks from an overlay that was already replaced.
    if (notificationId != _showingNotificationId) return;
    _overlayEntry?.remove();
    _overlayEntry = null;
    _showingNotificationId = null;
    _pending.removeWhere((n) => n.id == notificationId);
    MatchNotificationService.markAsRead(notificationId);
    _showNextIfIdle();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
