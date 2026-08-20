import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/match.dart';
import '../models/like_request.dart';
import 'match_notification_service.dart';

class MatchesService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Create a match when a user accepts a like request
  static Future<bool> createMatch(LikeRequest request) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        print('❌ No current user found');
        return false;
      }

      print(
          '🔄 Creating match between ${request.fromUserId} and ${currentUser.uid}');

      // Get current user data
      final currentUserDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!currentUserDoc.exists) {
        print('❌ Current user document not found');
        return false;
      }

      final currentUserData = currentUserDoc.data()!;
      final currentUserInfo = {
        'name': currentUserData['username'] ?? 'Unknown User',
        'age': currentUserData['age'] ??
            _calculateAge(currentUserData['dateOfBirth']),
        'photo': currentUserData['photoUrl'] ??
            (currentUserData['photoUrls'] as List?)?.first ??
            'https://via.placeholder.com/400x600?text=No+Image',
        'bio': currentUserData['bio'] ?? 'No bio available',
        'email': currentUserData['email'] ?? '',
        'interests': currentUserData['interests'] ?? [],
        'location': currentUserData['location'] ?? 'Unknown location',
      };

      // Get user info from LikeRequest
      final requesterUserInfo = {
        'name': request.fromUserName,
        'age': request.fromUserAge,
        'photo': request.fromUserPhoto,
        'bio': request.fromUserBio,
        'email': request.fullUserData?['email'] ?? '',
        'interests': request.fullUserData?['interests'] ?? [],
        'location': request.fullUserData?['location'] ?? 'Unknown location',
      };

      // Create match document
      final matchData = {
        'users': [request.fromUserId, currentUser.uid], // For index-efficient queries
        'user1Id': request.fromUserId, // Person who sent the like
        'user2Id': currentUser.uid, // Person who accepted
        'matchedAt': FieldValue.serverTimestamp(),
        'user1Data': requesterUserInfo,
        'user2Data': currentUserInfo,
        'isActive': true,
        'lastMessage': null,
        'lastMessageAt': null,
      };

      // Use batch to ensure atomicity
      final batch = _firestore.batch();

      // Create the match
      final matchRef = _firestore.collection('matches').doc();
      batch.set(matchRef, matchData);

      // Remove the like request
      final requestQuery = await _firestore
          .collection('like_requests')
          .where('fromUserId', isEqualTo: request.fromUserId)
          .where('toUserId', isEqualTo: currentUser.uid)
          .get();

      for (final doc in requestQuery.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();

      print('✅ Match created successfully with ID: ${matchRef.id}');

      // Send match notifications to both users
      await MatchNotificationService.sendMatchNotification(
        matchRef.id,
        request.fromUserId,
        currentUser.uid,
        requesterUserInfo,
        currentUserInfo,
      );

      return true;
    } catch (e) {
      print('❌ Error creating match: $e');
      return false;
    }
  }

  // Get matches for current user
  static Stream<List<Match>> getUserMatches() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('matches')
        .where('isActive', isEqualTo: true)
        .where('users', arrayContains: currentUser.uid)
        .snapshots()
        .map((snapshot) {
      final validMatches = <Match>[];
      final seenMatchIds = <String>{};

      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          final user1Id = data['user1Id'];
          final user2Id = data['user2Id'];

          // Prevent duplicates
          if (seenMatchIds.contains(doc.id)) {
            continue;
          }

          // Validate user data exists and is complete
          final user1Data = data['user1Data'] as Map<String, dynamic>?;
          final user2Data = data['user2Data'] as Map<String, dynamic>?;

          if (_isValidUserData(user1Data) && _isValidUserData(user2Data)) {
            final match = Match.fromFirestore(doc);
            validMatches.add(match);
            seenMatchIds.add(doc.id);
          } else {
            print('⚠️ Skipping invalid match ${doc.id} with incomplete user data');
          }
        } catch (e) {
          print('❌ Error parsing match ${doc.id}: $e');
        }
      }

      // Sort by last message time or match time
      validMatches.sort((a, b) {
        final aTime = a.lastMessageAt ?? a.matchedAt;
        final bTime = b.lastMessageAt ?? b.matchedAt;
        return bTime.compareTo(aTime);
      });

      print('📋 Found ${validMatches.length} valid matches for user');
      return validMatches;
    });
  }

  // Helper method to validate user data
  static bool _isValidUserData(Map<String, dynamic>? userData) {
    if (userData == null || userData.isEmpty) {
      return false;
    }
    
    final name = userData['name'];
    final photo = userData['photo'];
    
    // Ensure we have at least name and photo
    return name != null && 
           name.toString().isNotEmpty && 
           name.toString() != 'Unknown User' &&
           photo != null && 
           photo.toString().isNotEmpty;
  }

  // Update last message in match
  static Future<void> updateLastMessage(String matchId, String message) async {
    try {
      await _firestore.collection('matches').doc(matchId).update({
        'lastMessage': message,
        'lastMessageAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('❌ Error updating last message: $e');
    }
  }

  // Delete/deactivate a match
  static Future<bool> deleteMatch(String matchId) async {
    try {
      await _firestore.collection('matches').doc(matchId).update({
        'isActive': false,
      });
      return true;
    } catch (e) {
      print('❌ Error deleting match: $e');
      return false;
    }
  }

  // Clean up invalid matches for current user and migrate old schemas
  static Future<void> cleanupInvalidMatches() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      print('🧹 Starting cleanup and migration of invalid matches...');

      final snapshot = await _firestore
          .collection('matches')
          .where('isActive', isEqualTo: true)
          .get();

      final batch = _firestore.batch();
      int cleanedCount = 0;
      int migratedCount = 0;

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final user1Id = data['user1Id'];
        final user2Id = data['user2Id'];

        // Check if current user is involved in this match
        if (user1Id == currentUser.uid || user2Id == currentUser.uid) {
          final user1Data = data['user1Data'] as Map<String, dynamic>?;
          final user2Data = data['user2Data'] as Map<String, dynamic>?;

          // If user data is invalid, deactivate the match
          if (!_isValidUserData(user1Data) || !_isValidUserData(user2Data)) {
            batch.update(doc.reference, {'isActive': false});
            cleanedCount++;
            print('🗑️ Marked invalid match ${doc.id} as inactive');
          } else {
            // Migrated schema logic: Ensure users array exists
            final usersList = data['users'] as List?;
            if (usersList == null || usersList.length < 2) {
              batch.update(doc.reference, {
                'users': [user1Id, user2Id]
              });
              migratedCount++;
              print('📦 Migrated match ${doc.id} schema to include users list');
            }
          }
        }
      }

      if (cleanedCount > 0 || migratedCount > 0) {
        await batch.commit();
        print('✅ Completed database operations: Cleaned: $cleanedCount, Migrated: $migratedCount');
      } else {
        print('✨ No invalid matches found and all schemas are up to date!');
      }
    } catch (e) {
      print('❌ Error cleaning up invalid matches: $e');
    }
  }

  static int? _calculateAge(dynamic dateOfBirth) {
    if (dateOfBirth == null) return null;

    DateTime? dob;
    if (dateOfBirth is Timestamp) {
      dob = dateOfBirth.toDate();
    } else if (dateOfBirth is String) {
      dob = DateTime.tryParse(dateOfBirth);
    }

    if (dob == null) return null;

    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }
}
