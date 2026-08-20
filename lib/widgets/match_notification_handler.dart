import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/match_notification_service.dart';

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
  @override
  void initState() {
    super.initState();
    _listenForMatchNotifications();
  }

  void _listenForMatchNotifications() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    // Simply mark match notifications as read without showing animation
    MatchNotificationService.getUnreadNotifications(currentUser.uid).listen(
      (notifications) {
        for (var notification in notifications) {
          // Automatically mark all match notifications as read
          MatchNotificationService.markAsRead(notification.id);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
