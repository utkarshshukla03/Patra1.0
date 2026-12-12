import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_message.dart';
import '../utils/firestore_logger.dart';

class ChatService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const int maxMessageLength = 2000;

  // Send a message in a chat. The message and the match's lastMessage are
  // written in one batch so they can't get out of sync.
  static Future<bool> sendMessage({
    required String matchId,
    required String receiverId,
    required String message,
    String senderName = '',
    MessageType type = MessageType.text,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final content = message.trim();
      if (content.isEmpty || content.length > maxMessageLength) return false;

      final matchRef = _firestore.collection('matches').doc(matchId);
      final messageRef = matchRef.collection('messages').doc();

      final batch = _firestore.batch();
      batch.set(messageRef, {
        'matchId': matchId,
        'senderId': currentUser.uid,
        'receiverId': receiverId,
        'senderName': senderName.isNotEmpty
            ? senderName
            : (currentUser.displayName ?? ''),
        'content': content,
        'type': type.toString().split('.').last, // Convert enum to string
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
      });
      batch.update(matchRef, {
        'lastMessage': content,
        'lastMessageAt': FieldValue.serverTimestamp(),
      });
      await batch.loggedCommit('sendMessage');
      return true;
    } catch (e) {
      print('❌ Error sending message: $e');
      return false;
    }
  }

  // Get real-time messages for a match
  static Stream<List<ChatMessage>> getMessages(String matchId) {
    return _firestore
        .collection('matches')
        .doc(matchId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .loggedSnapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return ChatMessage(
          id: doc.id,
          senderId: data['senderId'] ?? '',
          senderName: data['senderName'] ?? 'Unknown',
          content: data['content'] ?? '',
          type: _parseMessageType(data['type']),
          timestamp:
              (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
          isRead: data['isRead'] ?? false,
        );
      }).toList();
    });
  }

  // Mark messages as read
  static Future<void> markMessagesAsRead(
      String matchId, String currentUserId) async {
    try {
      // Get unread messages for the current user in this match
      final unreadMessages = await _firestore
          .collection('matches')
          .doc(matchId)
          .collection('messages')
          .where('receiverId', isEqualTo: currentUserId)
          .where('isRead', isEqualTo: false)
          .loggedGet();

      // Mark them as read using batch
      final batch = _firestore.batch();
      for (final doc in unreadMessages.docs) {
        batch.update(doc.reference, {'isRead': true});
      }

      if (unreadMessages.docs.isNotEmpty) {
        await batch.loggedCommit('markMessagesRead');
        print('✅ Marked ${unreadMessages.docs.length} messages as read');
      }
    } catch (e) {
      print('❌ Error marking messages as read: $e');
    }
  }

  // Get unread message count for a match
  static Stream<int> getUnreadMessageCount(
      String matchId, String currentUserId) {
    return _firestore
        .collection('matches')
        .doc(matchId)
        .collection('messages')
        .where('receiverId', isEqualTo: currentUserId)
        .where('isRead', isEqualTo: false)
        .loggedSnapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  // Send typing indicator
  static Future<void> sendTypingIndicator(
      String matchId, String receiverId, bool isTyping) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final typingData = {
        'matchId': matchId,
        'userId': currentUser.uid,
        'receiverId': receiverId,
        'isTyping': isTyping,
        'timestamp': FieldValue.serverTimestamp(),
      };

      await _firestore
          .collection('matches')
          .doc(matchId)
          .collection('typing_indicators')
          .doc(currentUser.uid)
          .loggedSet(typingData);
    } catch (e) {
      print('❌ Error sending typing indicator: $e');
    }
  }

  // Listen to typing indicators
  static Stream<bool> getTypingIndicator(String matchId, String otherUserId) {
    return _firestore
        .collection('matches')
        .doc(matchId)
        .collection('typing_indicators')
        .doc(otherUserId)
        .loggedSnapshots()
        .map((doc) {
      if (!doc.exists) return false;
      final data = doc.data()!;

      // Check if the typing indicator is recent (within last 3 seconds)
      final timestamp = data['timestamp'] as Timestamp?;
      if (timestamp != null) {
        final timeDiff = DateTime.now().difference(timestamp.toDate());
        if (timeDiff.inSeconds > 3) {
          return false; // Too old, consider not typing
        }
      }

      return data['isTyping'] ?? false;
    });
  }

  // Helper method to parse message type
  static MessageType _parseMessageType(String? typeString) {
    switch (typeString) {
      case 'image':
        return MessageType.image;
      case 'voice':
        return MessageType.voice;
      default:
        return MessageType.text;
    }
  }
}
