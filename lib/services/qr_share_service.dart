import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/profile_utils.dart';
import 'like_service.dart';
import 'matches_service.dart';
import '../utils/firestore_logger.dart';

/// Profile sharing via QR code (`patra_user:<uid>`).
///
/// A scan sends a normal like, so it shows up in the other person's Requests
/// tab and becomes a match if they like back.
class QRShareService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String qrPrefix = 'patra_user:';

  /// Send a like to the user from a scanned QR code.
  static Future<bool> sendLikeRequest(String targetUserId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || targetUserId == currentUser.uid) return false;
    if (!await canSendRequest(targetUserId)) return false;
    return LikeService.sendLike(targetUserId);
  }

  /// Public info for the QR card. Photo is '' when the user has none.
  static Future<Map<String, dynamic>?> getUserInfo(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).loggedGet();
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

  /// False if the target doesn't exist, was already liked/passed, or is
  /// already a match.
  static Future<bool> canSendRequest(String targetUserId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final target =
          await _firestore.collection('users').doc(targetUserId).loggedGet();
      if (!target.exists) return false;
      if (await LikeService.hasAlreadySwiped(targetUserId)) return false;

      final matched = await MatchesService.getMatchedUserIds();
      return !matched.contains(targetUserId);
    } catch (e) {
      print('❌ Error checking request eligibility: $e');
      return false;
    }
  }
}
