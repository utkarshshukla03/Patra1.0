import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../services/push_notification_service.dart';
import '../theme/theme.dart';
import '../widgets/ui/ui.dart';
import 'settings_page.dart' show SettingsGroup;

/// Turn each kind of push notification on or off.
class NotificationSettingsPage extends StatefulWidget {
  /// The saved choices. Defaults to [PushNotificationService.watchPrefs].
  final Stream<NotificationPrefs>? prefs;

  /// Saves one choice. Defaults to [PushNotificationService.setTopic].
  final Future<void> Function(PushTopic topic, bool on)? setTopic;

  /// Whether the phone lets Patra show notifications at all. Defaults to
  /// asking Firebase Messaging.
  final Future<bool> Function()? systemAllowed;

  const NotificationSettingsPage({
    super.key,
    this.prefs,
    this.setTopic,
    this.systemAllowed,
  });

  static const topics = [
    (
      topic: PushTopic.matches,
      icon: Icons.favorite_rounded,
      title: 'New matches',
      subtitle: 'When someone you liked likes you back',
    ),
    (
      topic: PushTopic.messages,
      icon: Icons.chat_bubble_rounded,
      title: 'Messages',
      subtitle: 'When a match sends you a message',
    ),
    (
      topic: PushTopic.likes,
      icon: Icons.thumb_up_alt_rounded,
      title: 'Likes',
      subtitle: 'When someone likes or super likes you',
    ),
  ];

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  StreamSubscription<NotificationPrefs>? _sub;
  NotificationPrefs? _saved;
  bool _failed = false;
  bool _systemAllowed = true;

  /// Choices being saved, shown before the save finishes.
  final _pending = <PushTopic, bool>{};

  String? get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    final uid = _uid;
    final prefs = widget.prefs ??
        (uid == null ? null : PushNotificationService.watchPrefs(uid));
    if (prefs == null) {
      _failed = true;
    } else {
      _sub = prefs.listen(
        (p) => setState(() {
          _saved = p;
          _failed = false;
        }),
        onError: (_) {
          if (mounted) setState(() => _failed = _saved == null);
        },
      );
    }
    _checkSystem();
  }

  Future<void> _checkSystem() async {
    try {
      final allowed = await (widget.systemAllowed ?? _askSystem)();
      if (mounted) setState(() => _systemAllowed = allowed);
    } catch (_) {
      // Unknown: don't warn.
    }
  }

  static Future<bool> _askSystem() async {
    if (!PushNotificationService.supported) return true;
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    return settings.authorizationStatus != AuthorizationStatus.denied;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _set(PushTopic topic, bool on) async {
    setState(() => _pending[topic] = on);
    try {
      final uid = _uid;
      final save = widget.setTopic ??
          (uid == null
              ? null
              : (PushTopic t, bool v) =>
                  PushNotificationService.setTopic(uid, t, v));
      if (save == null) throw StateError('Not signed in');
      await save(topic, on);
      if (!mounted) return;
      setState(() {
        _saved = (_saved ?? const NotificationPrefs()).withTopic(topic, on);
        _pending.remove(topic);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _pending.remove(topic));
      AppSnackbar.error(context, "Couldn't save that. Try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: SafeArea(
        top: false,
        child: _failed
            ? AppErrorState(
                title: "Couldn't load your settings",
                message: 'Check your connection and try again.',
              )
            : saved == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screen,
                      AppSpacing.sm,
                      AppSpacing.screen,
                      AppSpacing.xxl,
                    ),
                    children: [
                      if (!_systemAllowed) _buildSystemOff(context),
                      SettingsGroup(
                        title: 'Send me a notification for',
                        children: [
                          for (final t in NotificationSettingsPage.topics)
                            SwitchListTile(
                              secondary: Icon(t.icon,
                                  color: context.colors.onSurfaceVariant),
                              title: Text(t.title),
                              subtitle: Text(t.subtitle),
                              value: _pending[t.topic] ?? saved.allows(t.topic),
                              onChanged: _pending.containsKey(t.topic)
                                  ? null
                                  : (on) => _set(t.topic, on),
                            ),
                        ],
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildSystemOff(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: AppRadius.lgAll,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.notifications_off_outlined,
                color: colors.onSurfaceVariant),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                "Notifications are turned off for Patra in your phone's "
                'settings. Turn them on there to get these.',
                style: context.text.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
