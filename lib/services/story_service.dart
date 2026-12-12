import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../models/story.dart';
import '../models/user.dart' as custom_models;
import 'cloudinary_service.dart';
import '../utils/firestore_logger.dart';

class StoryService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Collection reference for stories
  static CollectionReference get _storiesCollection =>
      _firestore.collection('stories');

  /// Create and upload a new story
  static Future<Story> createStory({
    required XFile imageFile,
    required custom_models.User currentUser,
    required String caption,
    required String locationName,
    double? latitude,
    double? longitude,
  }) async {
    try {
      // Generate unique story ID
      final storyId = _storiesCollection.doc().id;

      // Upload image to Cloudinary with organized folder structure
      final imageUrl = await _uploadStoryImage(
        imageFile,
        userId: currentUser.uid,
        storyId: storyId,
      );

      // Location is optional. When shared it is rounded to ~100 m so a
      // story never reveals someone's exact position.
      final hasLocation = latitude != null && longitude != null;
      final location = StoryLocation(
        latitude: hasLocation ? _roundCoordinate(latitude) : 0,
        longitude: hasLocation ? _roundCoordinate(longitude) : 0,
        locationName: hasLocation && locationName.isNotEmpty
            ? locationName
            : (hasLocation ? 'Nearby' : ''),
        hasCoordinates: hasLocation,
      );

      // Create story object
      final photo = currentUser.primaryPhotoUrl;
      final story = Story(
        id: storyId,
        userId: currentUser.uid,
        username: currentUser.username,
        userPhoto: photo.isNotEmpty ? photo : null,
        storyImage: imageUrl,
        storyText: caption,
        timestamp: DateTime.now(),
        location: location,
        isViewed: false,
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
        viewedBy: [],
      );

      // Save to Firestore
      await _storiesCollection.doc(storyId).loggedSet(story.toMap());

      return story;
    } catch (e) {
      throw Exception('Failed to create story: $e');
    }
  }

  /// Upload story image with organized folder structure
  static Future<String> _uploadStoryImage(
    XFile imageFile, {
    required String userId,
    required String storyId,
  }) async {
    try {
      // Create organized folder structure: stories/userId/timestamp_storyId
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final url = await CloudinaryService().uploadImageFromXFile(
        imageFile,
        folder: 'stories/$userId',
        publicId: '${timestamp}_$storyId',
      );
      if (url == null) throw Exception('Upload failed');
      return url;
    } catch (e) {
      throw Exception('Failed to upload story image: $e');
    }
  }

  static double _roundCoordinate(double value) =>
      (value * 1000).roundToDouble() / 1000;

  /// Only stories that haven't expired (single-field index on expiresAt).
  static Query get _unexpiredStories => _storiesCollection
      .where('expiresAt', isGreaterThan: Timestamp.now());

  /// Get all active stories (not expired)
  static Stream<List<Story>> getActiveStories() {
    return _unexpiredStories.loggedSnapshots().map((snapshot) {
      final stories = snapshot.docs
          .map((doc) => Story.fromFirestore(doc))
          .where((story) => story.isActive && !story.isExpired)
          .toList();

      // Sort client-side by timestamp descending
      stories.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return stories;
    });
  }

  /// Get stories by user ID - simplified version (no index required)
  static Stream<List<Story>> getStoriesByUser(String userId) {
    // Simple query without orderBy to avoid composite index requirement
    return _storiesCollection
        .where('userId', isEqualTo: userId)
        .loggedSnapshots()
        .map((snapshot) {
      final stories = snapshot.docs
          .map((doc) => Story.fromFirestore(doc))
          .where((story) => story.isActive && !story.isExpired)
          .toList();

      // Sort client-side by timestamp descending
      stories.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return stories;
    });
  }

  /// Get stories for map display: unexpired stories that shared a location.
  static Stream<List<Story>> getStoriesForMap() {
    return _unexpiredStories.loggedSnapshots().map((snapshot) {
      final stories = snapshot.docs
          .map((doc) => Story.fromFirestore(doc))
          .where((story) =>
              story.isActive &&
              !story.isExpired &&
              story.location.hasCoordinates)
          .toList();

      // Sort client-side by timestamp descending
      stories.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return stories;
    });
  }

  /// Mark story as viewed by current user
  static Future<void> markStoryAsViewed(String storyId) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId == null) return;

      await _storiesCollection.doc(storyId).loggedUpdate({
        'viewedBy': FieldValue.arrayUnion([currentUserId]),
        'isViewed': true,
      });
    } catch (e) {
      print('Error marking story as viewed: $e');
    }
  }

  /// Delete a story (only by owner) with proper validation
  static Future<bool> deleteStory(String storyId, String userId) async {
    try {
      final currentUserId = _auth.currentUser?.uid;
      if (currentUserId != userId) {
        throw Exception('Unauthorized: Cannot delete other user\'s story');
      }

      // Get story data before deletion
      final storyDoc = await _storiesCollection.doc(storyId).loggedGet();
      if (storyDoc.exists) {
        // Delete from Firestore
        await _storiesCollection.doc(storyId).loggedDelete();
        print('Story deleted successfully: $storyId');
        return true;
      }
      return false;
    } catch (e) {
      print('Error deleting story: $e');
      return false;
    }
  }

  // Expired stories are never returned by the queries above. Deleting them
  // (and their Cloudinary images) is a server-side job: enable a Firestore
  // TTL policy on `stories.expiresAt` and a Cloud Function for the images.

  /// Get story analytics for a user
  static Future<Map<String, dynamic>> getStoryAnalytics(String userId) async {
    try {
      final userStoriesQuery =
          await _storiesCollection.where('userId', isEqualTo: userId).loggedGet();

      int totalStories = userStoriesQuery.docs.length;
      int totalViews = 0;
      int activeStories = 0;

      for (final doc in userStoriesQuery.docs) {
        final story = Story.fromFirestore(doc);
        totalViews += story.viewedBy.length;
        if (story.isActive) activeStories++;
      }

      return {
        'totalStories': totalStories,
        'totalViews': totalViews,
        'activeStories': activeStories,
        'averageViewsPerStory':
            totalStories > 0 ? totalViews / totalStories : 0,
      };
    } catch (e) {
      print('Error getting story analytics: $e');
      return {
        'totalStories': 0,
        'totalViews': 0,
        'activeStories': 0,
        'averageViewsPerStory': 0,
      };
    }
  }
}
