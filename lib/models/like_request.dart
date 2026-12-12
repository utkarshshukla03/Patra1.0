import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/profile_utils.dart';

enum RequestType {
  like,
  superlike,
}

class LikeRequest {
  final String id;
  final String fromUserId;
  final String fromUserName;
  final String fromUserPhoto;
  final int? fromUserAge;
  final String fromUserBio;
  final RequestType type;
  final DateTime timestamp;
  final bool isRead;
  final Map<String, dynamic>? fullUserData; // Public snapshot of the sender

  LikeRequest({
    required this.id,
    required this.fromUserId,
    required this.fromUserName,
    required this.fromUserPhoto,
    required this.fromUserAge,
    required this.fromUserBio,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.fullUserData,
  });

  // Factory from a like / super like document
  factory LikeRequest.fromFirestore(Map<String, dynamic> data, String id) {
    final Map<String, dynamic> snapshot =
        Map<String, dynamic>.from(data['fromUserData'] ?? {});
    final age = snapshot['age'];
    return LikeRequest(
      id: id,
      fromUserId: data['fromUserId'] ?? '',
      fromUserName: ProfileUtils.snapshotName(snapshot),
      fromUserPhoto: ProfileUtils.snapshotPhoto(snapshot),
      fromUserAge: age is num ? age.toInt() : null,
      fromUserBio: snapshot['bio'] ?? '',
      type:
          data['type'] == 'superlike' ? RequestType.superlike : RequestType.like,
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      isRead: data['isRead'] ?? false,
      fullUserData: snapshot,
    );
  }
}
