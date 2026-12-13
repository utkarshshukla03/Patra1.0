import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../pages/chat_thread_page.dart';
import '../services/push_notification_service.dart';
import 'ui/ui.dart';

/// What to do with a push notification.
enum PushAction {
  /// Nothing: the app already shows it.
  none,

  /// A banner inside the app (it arrived while the app was open).
  banner,

  /// Open the chat it's about.
  openChat,

  /// Go to Messages, where new likes are listed.
  openMessages,
}

/// Decides what a push notification does. [tapped] is true when the
/// person tapped it in the system tray, false when it arrived while the
/// app was open.
PushAction pushActionFor(
  PushPayload payload, {
  required bool tapped,
  String? openChatMatchId,
}) {
  final topic = payload.topic;
  if (topic == null) return PushAction.none;
  if (tapped) {
    if (topic != PushTopic.likes && payload.hasChat) return PushAction.openChat;
    return PushAction.openMessages;
  }
  return switch (topic) {
    // The "It's a match!" screen already shows (MatchNotificationHandler).
    PushTopic.matches => PushAction.none,
    // Already reading that chat.
    PushTopic.messages when payload.matchId == openChatMatchId =>
      PushAction.none,
    _ => PushAction.banner,
  };
}

/// Registers this device for push notifications and handles them: a
/// banner while the app is open, and tapping one opens the chat (or
/// Messages, for likes).
///
/// Mount it in the signed-in part of the app, like
/// MatchNotificationHandler, so it registers the right person.
class PushNotificationHandler extends StatefulWidget {
  final Widget child;

  /// Switches to the Messages tab.
  final VoidCallback onOpenMessages;

  const PushNotificationHandler({
    super.key,
    required this.child,
    required this.onOpenMessages,
  });

  @override
  State<PushNotificationHandler> createState() =>
      _PushNotificationHandlerState();
}

class _PushNotificationHandlerState extends State<PushNotificationHandler> {
  final _subscriptions = <StreamSubscription<RemoteMessage>>[];

  @override
  void initState() {
    super.initState();
    if (!PushNotificationService.supported) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      PushNotificationService.register(uid);
      _subscriptions
        ..add(FirebaseMessaging.onMessage
            .listen((m) => _handle(m, tapped: false)))
        ..add(FirebaseMessaging.onMessageOpenedApp
            .listen((m) => _handle(m, tapped: true)));
      // Opened from a notification while the app wasn't running.
      FirebaseMessaging.instance.getInitialMessage().then((m) {
        if (m != null) _handle(m, tapped: true);
      });
    } catch (e) {
      debugPrint('Push notifications unavailable: $e'); // e.g. in tests
    }
  }

  @override
  void dispose() {
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    super.dispose();
  }

  void _handle(RemoteMessage message, {required bool tapped}) {
    if (!mounted) return;
    final payload = PushPayload.fromData(message.data);
    final action = pushActionFor(
      payload,
      tapped: tapped,
      openChatMatchId: ChatThreadPage.openMatchId,
    );
    switch (action) {
      case PushAction.none:
        break;
      case PushAction.banner:
        final text = [
          message.notification?.title,
          message.notification?.body,
        ].whereType<String>().where((s) => s.isNotEmpty).join(': ');
        if (text.isEmpty) return;
        AppSnackbar.show(
          context,
          text,
          actionLabel: 'View',
          onAction: () => _open(payload),
          duration: const Duration(seconds: 4),
        );
      case PushAction.openChat:
      case PushAction.openMessages:
        _open(payload);
    }
  }

  void _open(PushPayload payload) {
    if (!mounted) return;
    widget.onOpenMessages();
    if (payload.topic == PushTopic.likes || !payload.hasChat) return;
    if (ChatThreadPage.openMatchId == payload.matchId) return;
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(
      builder: (_) => ChatThreadPage(
        matchId: payload.matchId!,
        otherUserId: payload.otherUserId!,
        otherUserName: payload.otherUserName,
        otherUserPhoto: payload.otherUserPhoto,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
