import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/profile_utils.dart';
import 'like_service.dart';
import '../utils/firestore_logger.dart';

/// Where the signed-in user stands with someone they scanned.
enum ConnectionKind {
  /// Nothing yet: they can like them.
  none,

  /// Passed on them in the deck. They've now met in person, so they can
  /// still like them.
  passed,

  /// Already liked or super liked them; waiting for a like back.
  liked,

  /// Matched and the match is active.
  matched,

  /// Were matched, but one of them unmatched.
  unmatched,
}

/// Result of [QRShareService.connectionTo].
class ScanConnection {
  final ConnectionKind kind;

  /// The match, for [ConnectionKind.matched] and [ConnectionKind.unmatched].
  final String? matchId;

  const ScanConnection(this.kind, {this.matchId});

  static const none = ScanConnection(ConnectionKind.none);

  bool get canLike =>
      kind == ConnectionKind.none || kind == ConnectionKind.passed;
}

/// Profile sharing via QR code (`patra_user:<uid>`).
///
/// A scan opens the person's profile. Liking them there sends a normal
/// like, so it shows up in their Requests tab and becomes a match if they
/// like back.
class QRShareService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String qrPrefix = 'patra_user:';

  /// Send a like to the user from a scanned QR code.
  static Future<bool> sendLikeRequest(String targetUserId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || targetUserId == currentUser.uid) return false;
    final connection = await connectionTo(targetUserId);
    if (!connection.canLike) return false;
    return LikeService.sendLike(targetUserId);
  }

  /// Whether the signed-in user has matched, liked or passed on [userId].
  /// Falls back to [ScanConnection.none] if it can't be checked, so the
  /// user can still try to like them.
  static Future<ScanConnection> connectionTo(String userId) async {
    final me = _auth.currentUser?.uid;
    if (me == null || userId == me) return ScanConnection.none;
    try {
      final matches = _firestore.collection('matches');
      final swipeId = '${me}_$userId';
      final results = await Future.wait([
        matches
            .where('user1Id', isEqualTo: me)
            .where('user2Id', isEqualTo: userId)
            .loggedGet(),
        matches
            .where('user1Id', isEqualTo: userId)
            .where('user2Id', isEqualTo: me)
            .loggedGet(),
        _firestore.collection('likes').doc(swipeId).loggedGet(),
        _firestore.collection('super_likes').doc(swipeId).loggedGet(),
        _firestore.collection('dislikes').doc(swipeId).loggedGet(),
      ]);

      final matchDocs = [
        ...(results[0] as QuerySnapshot<Map<String, dynamic>>).docs,
        ...(results[1] as QuerySnapshot<Map<String, dynamic>>).docs,
      ];
      if (matchDocs.isNotEmpty) {
        // Prefer an active match if the pair has more than one (legacy).
        final active =
            matchDocs.where((d) => d.data()['isActive'] != false).firstOrNull;
        return active != null
            ? ScanConnection(ConnectionKind.matched, matchId: active.id)
            : ScanConnection(ConnectionKind.unmatched,
                matchId: matchDocs.first.id);
      }

      bool exists(int i) =>
          (results[i] as DocumentSnapshot<Map<String, dynamic>>).exists;
      if (exists(2) || exists(3)) {
        return const ScanConnection(ConnectionKind.liked);
      }
      if (exists(4)) return const ScanConnection(ConnectionKind.passed);
      return ScanConnection.none;
    } catch (e) {
      print('❌ Error checking connection: $e');
      return ScanConnection.none;
    }
  }

  /// Public info for the QR card. Photo is '' when the user has none.
  static Future<Map<String, dynamic>?> getUserInfo(String userId) async {
    try {
      final userDoc =
          await _firestore.collection('users').doc(userId).loggedGet();
      if (!userDoc.exists) return null;
      return {
        'uid': userId,
        ...ProfileUtils.publicSnapshot(userDoc.data()!),
      };
    } catch (e) {
      print('❌ Error getting user info: $e');
      return null;
    }
  }
}
