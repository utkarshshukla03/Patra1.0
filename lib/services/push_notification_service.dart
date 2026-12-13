import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../utils/firestore_logger.dart';

/// The kinds of push notification someone can turn on or off.
/// Keep the keys in sync with functions/notifications.js.
enum PushTopic {
  matches('matches'),
  messages('messages'),
  likes('likes');

  const PushTopic(this.key);

  /// Field name in users/{uid}/private/notifications.
  final String key;
}

/// Which push notifications someone wants. Everything is on until they
/// turn it off.
@immutable
class NotificationPrefs {
  final bool matches;
  final bool messages;
  final bool likes;

  const NotificationPrefs({
    this.matches = true,
    this.messages = true,
    this.likes = true,
  });

  factory NotificationPrefs.fromMap(Map<String, dynamic>? data) =>
      NotificationPrefs(
        matches: data?[PushTopic.matches.key] != false,
        messages: data?[PushTopic.messages.key] != false,
        likes: data?[PushTopic.likes.key] != false,
      );

  bool allows(PushTopic topic) => switch (topic) {
        PushTopic.matches => matches,
        PushTopic.messages => messages,
        PushTopic.likes => likes,
      };

  NotificationPrefs withTopic(PushTopic topic, bool on) => NotificationPrefs(
        matches: topic == PushTopic.matches ? on : matches,
        messages: topic == PushTopic.messages ? on : messages,
        likes: topic == PushTopic.likes ? on : likes,
      );

  @override
  bool operator ==(Object other) =>
      other is NotificationPrefs &&
      other.matches == matches &&
      other.messages == messages &&
      other.likes == likes;

  @override
  int get hashCode => Object.hash(matches, messages, likes);
}

/// What a push notification is about, from its data payload (set by
/// functions/notifications.js).
@immutable
class PushPayload {
  final PushTopic? topic;
  final String? matchId;
  final String? otherUserId;
  final String otherUserName;
  final String otherUserPhoto;

  const PushPayload({
    this.topic,
    this.matchId,
    this.otherUserId,
    this.otherUserName = '',
    this.otherUserPhoto = '',
  });

  factory PushPayload.fromData(Map<String, dynamic> data) => PushPayload(
        topic: PushTopic.values
            .where((t) => t.key == data['topic'])
            .firstOrNull,
        matchId: _nonEmpty(data['matchId']),
        otherUserId: _nonEmpty(data['otherUserId']),
        otherUserName: data['otherUserName'] as String? ?? '',
        otherUserPhoto: data['otherUserPhoto'] as String? ?? '',
      );

  static String? _nonEmpty(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  /// Whether it can open a chat.
  bool get hasChat => matchId != null && otherUserId != null;
}

/// Push notifications through Firebase Cloud Messaging.
///
/// The device's token and the person's choices are kept in
/// users/{uid}/private/notifications (owner-only):
///   {tokens: [..], matches: bool, messages: bool, likes: bool}
/// The `sendPush*` Cloud Functions read them to send (or not).
class PushNotificationService {
  static FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  static FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  static DocumentReference<Map<String, dynamic>> settingsDoc(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('private')
          .doc('notifications');

  /// Push isn't set up for the web build (it needs a VAPID key and a
  /// service worker).
  static bool get supported => !kIsWeb;

  static StreamSubscription<String>? _tokenRefresh;
  static String? _token;

  /// Asks for permission (once; the system remembers the answer) and
  /// saves this device's token for [uid]. Safe to call on every launch.
  static Future<void> register(String uid) async {
    if (!supported) return;
    try {
      final settings = await _messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      // Shown in the app instead (see PushNotificationHandler).
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: false,
        badge: true,
        sound: false,
      );

      final token = await _messaging.getToken();
      if (token != null) await _saveToken(uid, token);

      await _tokenRefresh?.cancel();
      _tokenRefresh = _messaging.onTokenRefresh.listen((token) {
        final old = _token;
        _saveToken(uid, token, replacing: old);
      });
    } catch (e) {
      // No APNs token yet (simulator, or push not set up), or offline.
      debugPrint('Push registration skipped: $e');
    }
  }

  static Future<void> _saveToken(
    String uid,
    String token, {
    String? replacing,
  }) async {
    _token = token;
    await settingsDoc(uid).loggedSet({
      'tokens': FieldValue.arrayUnion([token]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (replacing != null && replacing != token) {
      await settingsDoc(uid).loggedUpdate({
        'tokens': FieldValue.arrayRemove([replacing]),
      });
    }
  }

  /// Stops sending this person's notifications to this device. Call it
  /// before signing out, while still signed in.
  static Future<void> unregister() async {
    if (!supported) return;
    await _tokenRefresh?.cancel();
    _tokenRefresh = null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    try {
      final token = _token ?? await _messaging.getToken();
      if (uid != null && token != null) {
        await settingsDoc(uid).loggedUpdate({
          'tokens': FieldValue.arrayRemove([token]),
        });
      }
    } catch (e) {
      // Already gone (account deleted) or offline.
      debugPrint('Push token not removed from settings: $e');
    }
    try {
      // The old token stops working, whoever signs in next.
      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('Push token not deleted: $e');
    }
    _token = null;
  }

  /// The person's choices, kept up to date.
  static Stream<NotificationPrefs> watchPrefs(String uid) => settingsDoc(uid)
      .loggedSnapshots()
      .map((doc) => NotificationPrefs.fromMap(doc.data()));

  static Future<void> setTopic(String uid, PushTopic topic, bool on) =>
      settingsDoc(uid).loggedSet({
        topic.key: on,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
}
