import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/match_notification.dart';
import '../utils/firestore_logger.dart';

class MatchNotificationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Match notifications are created by LikeService together with the match.

  // Get unread match notifications for user
  static Stream<List<MatchNotification>> getUnreadNotifications(String userId) {
    return _firestore
        .collection('match_notifications')
        .where('toUserId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .loggedSnapshots()
        .map((snapshot) {
      final notifications = snapshot.docs
          .map((doc) => MatchNotification.fromFirestore(doc))
          .toList();

      // Sort by createdAt in memory to avoid index requirement
      notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notifications;
    });
  }

  // Mark notification as read
  static Future<void> markAsRead(String notificationId) async {
    try {
      await _firestore
          .collection('match_notifications')
          .doc(notificationId)
          .loggedUpdate({'isRead': true});
    } catch (e) {
      print('❌ Error marking notification as read: $e');
    }
  }

  // Get all notifications for user
  static Stream<List<MatchNotification>> getAllNotifications(String userId) {
    return _firestore
        .collection('match_notifications')
        .where('toUserId', isEqualTo: userId)
        .loggedSnapshots()
        .map((snapshot) {
      final notifications = snapshot.docs
          .map((doc) => MatchNotification.fromFirestore(doc))
          .toList();

      // Sort by createdAt in memory and limit to 50
      notifications.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return notifications.take(50).toList();
    });
  }
}
