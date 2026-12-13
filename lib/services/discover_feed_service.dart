import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/story.dart';
import '../models/story_map.dart';
import '../models/user.dart' as user_model;
import '../utils/firestore_logger.dart';
import 'boost_service.dart';
import 'like_service.dart';
import 'matches_service.dart';
import 'safety_service.dart';

/// A profile shown on the Discover tab, with where the current user stands.
class DiscoverProfile {
  final user_model.User user;
  final bool boosted;
  bool liked;
  final bool matched;

  DiscoverProfile({
    required this.user,
    required this.boosted,
    required this.liked,
    required this.matched,
  });
}

class DiscoverFeed {
  final List<DiscoverProfile> boosted;
  final List<DiscoverProfile> newOnCampus;

  /// People the current user blocked or was blocked by; their stories are
  /// hidden too.
  final Set<String> blockedIds;

  const DiscoverFeed({
    required this.boosted,
    required this.newOnCampus,
    required this.blockedIds,
  });
}

/// Loads the Discover tab: boosted profiles and recently joined profiles.
///
/// Leaves out the current user, anyone blocked either way, and anyone the
/// user passed on. Liked/matched people stay, marked as such.
class DiscoverFeedService {
  DiscoverFeedService._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static const int _maxBoosted = 10;
  static const int _maxNew = 12;

  static Future<DiscoverFeed> load() async {
    final me = _auth.currentUser?.uid;
    if (me == null) {
      return const DiscoverFeed(boosted: [], newOnCampus: [], blockedIds: {});
    }

    final users = _firestore.collection('users');
    final results = await Future.wait<Object>([
      LikeService.getSwipesByType(),
      MatchesService.getMatchedUserIds(),
      SafetyService.getBlockedUserIds(),
      // Single-field queries: no composite index needed.
      BoostService.fetchBoosted(),
      users.orderBy('createdAt', descending: true).limit(60).loggedGet(),
    ]);

    final swipes = results[0] as ({Set<String> liked, Set<String> passed});
    final matched = results[1] as Set<String>;
    final blocked = results[2] as Set<String>;
    final boostedSnap = results[3] as QuerySnapshot<Map<String, dynamic>>;
    final newestSnap = results[4] as QuerySnapshot<Map<String, dynamic>>;

    final hidden = {me, ...blocked, ...swipes.passed};
    final now = DateTime.now();

    DiscoverProfile? toProfile(
      QueryDocumentSnapshot<Map<String, dynamic>> doc, {
      required bool boosted,
    }) {
      final data = doc.data();
      if (hidden.contains(doc.id) || data['isProfileComplete'] != true) {
        return null;
      }
      final user = user_model.User.fromMap(data, id: doc.id);
      if (user.primaryPhotoUrl.isEmpty) return null;
      return DiscoverProfile(
        user: user,
        boosted: boosted,
        liked: swipes.liked.contains(doc.id),
        matched: matched.contains(doc.id),
      );
    }

    final boosted = <DiscoverProfile?>[
      for (final doc in boostedSnap.docs)
        if (BoostService.isBoosted(doc.data(), now))
          toProfile(doc, boosted: true),
    ].whereType<DiscoverProfile>().take(_maxBoosted).toList();

    final boostedIds = {for (final p in boosted) p.user.uid};
    final newOnCampus = [
      for (final doc in newestSnap.docs)
        if (!boostedIds.contains(doc.id)) toProfile(doc, boosted: false),
    ].whereType<DiscoverProfile>().take(_maxNew).toList();

    return DiscoverFeed(
      boosted: boosted,
      newOnCampus: newOnCampus,
      blockedIds: blocked,
    );
  }

  /// Converts a Firestore story into the model the viewer and map use.
  /// [seen] holds the ids of stories the viewer has already watched
  /// ([StoryService.viewedStoryIds]).
  static UserStory toUserStory(
    Story story, {
    Set<String> seen = const {},
  }) =>
      UserStory(
        id: story.id,
        userId: story.userId,
        username: story.username,
        userPhoto: story.userPhoto ?? '',
        storyImage: story.storyImage,
        storyText: story.storyText,
        timestamp: story.timestamp,
        location: LocationPoint(
          latitude: story.location.latitude,
          longitude: story.location.longitude,
          locationName: story.location.locationName,
        ),
        isViewed: seen.contains(story.id),
      );

  /// Groups stories by author, each author's stories oldest first (the
  /// order they are watched in). Authors with something not in [seen]
  /// come first, newest first; fully watched ones go last.
  static List<List<UserStory>> storiesByAuthor(
    List<Story> stories, {
    Set<String> seen = const {},
  }) {
    final byUser = <String, List<UserStory>>{};
    for (final story in stories) {
      byUser
          .putIfAbsent(story.userId, () => [])
          .add(toUserStory(story, seen: seen));
    }
    final groups = [
      for (final group in byUser.values) group.reversed.toList(),
    ];
    // Stable: keeps newest-first within each half.
    return [
      ...groups.where((g) => g.any((s) => !s.isViewed)),
      ...groups.where((g) => g.every((s) => s.isViewed)),
    ];
  }

  /// Index of the first story in [group] that hasn't been watched, so the
  /// viewer resumes where the person left off.
  static int firstUnseen(List<UserStory> group) {
    final i = group.indexWhere((s) => !s.isViewed);
    return i < 0 ? 0 : i;
  }

  /// One heat point per spot: stories within ~100 m share a point.
  static List<HeatPoint> heatPoints(List<Story> stories) {
    final bySpot = <String, List<UserStory>>{};
    for (final story in stories) {
      if (!story.location.hasCoordinates) continue;
      final key = '${story.location.latitude.toStringAsFixed(3)},'
          '${story.location.longitude.toStringAsFixed(3)}';
      bySpot.putIfAbsent(key, () => []).add(toUserStory(story));
    }
    return [
      for (final group in bySpot.values)
        HeatPoint(
          location: group.first.location,
          storyCount: group.length,
          stories: group,
        ),
    ];
  }
}
