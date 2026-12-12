import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'matches_service.dart';
import '../utils/firestore_logger.dart';

/// Block and report. A block hides both people from each other everywhere
/// (feed, requests) and ends any match between them.
class SafetyService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const List<String> reportReasons = [
    'Fake profile',
    'Inappropriate photos',
    'Harassment or bullying',
    'Spam or scam',
    'Underage',
    'Other',
  ];

  static final StreamController<String> _blocked =
      StreamController<String>.broadcast();

  /// Ids of people the current user just blocked, so open lists (likes,
  /// Discover) can drop them without reloading.
  static Stream<String> get blockedUserIds => _blocked.stream;

  static CollectionReference<Map<String, dynamic>> get _blocks =>
      _firestore.collection('blocks');

  static Future<bool> blockUser(String otherUserId, {String? matchId}) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null || otherUserId == currentUser.uid) return false;

      await _blocks.doc('${currentUser.uid}_$otherUserId').loggedSet({
        'blockerId': currentUser.uid,
        'blockedId': otherUserId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (matchId != null) {
        await MatchesService.unmatch(matchId);
      }
      _blocked.add(otherUserId);
      return true;
    } catch (e) {
      print('❌ Error blocking user: $e');
      return false;
    }
  }

  static Future<bool> reportUser({
    required String reportedUserId,
    required String reason,
    String details = '',
    String? matchId,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      await _firestore.collection('reports').loggedAdd({
        'reporterId': currentUser.uid,
        'reportedUserId': reportedUserId,
        'reason': reason,
        'details': details.trim(),
        'matchId': matchId,
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'open',
      });
      return true;
    } catch (e) {
      print('❌ Error reporting user: $e');
      return false;
    }
  }

  /// Removes a block the current user made. They can see each other again
  /// in the feed; a match ended by the block stays ended.
  static Future<bool> unblockUser(String otherUserId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;
      await _blocks.doc('${currentUser.uid}_$otherUserId').loggedDelete();
      return true;
    } catch (e) {
      print('❌ Error unblocking user: $e');
      return false;
    }
  }

  /// People the current user blocked (not people who blocked them), newest
  /// first, with the name and photo from their profile when it still
  /// exists.
  static Future<List<BlockedUser>> getUsersIBlocked() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return [];

    final snapshot = await _blocks
        .where('blockerId', isEqualTo: currentUser.uid)
        .loggedGet();
    final blocks = snapshot.docs.toList()
      ..sort((a, b) {
        final at = a.data()['createdAt'];
        final bt = b.data()['createdAt'];
        if (at is! Timestamp || bt is! Timestamp) return 0;
        return bt.compareTo(at);
      });

    return Future.wait(blocks.map((doc) async {
      final id = doc.data()['blockedId'] as String;
      String name = '';
      String photoUrl = '';
      try {
        final profile =
            await _firestore.collection('users').doc(id).loggedGet();
        final data = profile.data();
        if (data != null) {
          name = (data['username'] as String?) ?? '';
          final photos = data['photoUrls'];
          photoUrl = photos is List && photos.isNotEmpty
              ? photos.first.toString()
              : (data['photoUrl'] as String?) ?? '';
        }
      } catch (_) {
        // Show the block without a name rather than hiding it.
      }
      return BlockedUser(userId: id, username: name, photoUrl: photoUrl);
    }));
  }

  /// Everyone the current user blocked or was blocked by.
  static Future<Set<String>> getBlockedUserIds() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return {};
    final me = currentUser.uid;

    final results = await Future.wait([
      _blocks.where('blockerId', isEqualTo: me).loggedGet(),
      _blocks.where('blockedId', isEqualTo: me).loggedGet(),
    ]);
    return {
      for (final doc in results[0].docs) doc.data()['blockedId'] as String,
      for (final doc in results[1].docs) doc.data()['blockerId'] as String,
    };
  }
}

/// Someone the current user blocked. [username] and [photoUrl] are empty
/// when their profile no longer exists.
class BlockedUser {
  final String userId;
  final String username;
  final String photoUrl;

  const BlockedUser({
    required this.userId,
    required this.username,
    required this.photoUrl,
  });
}
