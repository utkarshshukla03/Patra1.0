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
