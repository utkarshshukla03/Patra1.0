import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserDiscoveryService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static bool _hasEnsuredStandouts = false;

  // Active query caching / multiplexing static fields
  static List<Map<String, dynamic>>? _cachedBoostedProfiles;
  static DateTime? _cacheTime;
  static Future<List<Map<String, dynamic>>>? _boostedProfilesFuture;

  /// Private helper to get boosted profiles. Uses a shared future and caching to avoid duplicate queries.
  static Future<List<Map<String, dynamic>>> _getBoostedProfiles() {
    final now = DateTime.now();

    // 1. If cache exists and is less than 5 seconds old, return it immediately
    if (_cachedBoostedProfiles != null &&
        _cacheTime != null &&
        now.difference(_cacheTime!).inSeconds < 5) {
      print('📦 [UserDiscoveryService] Returning cached boosted profiles (Cache age: ${now.difference(_cacheTime!).inSeconds}s)');
      return Future.value(_cachedBoostedProfiles!);
    }

    // 2. If a query is already in-flight, reuse its future to prevent duplicate concurrent network calls
    if (_boostedProfilesFuture != null) {
      print('🔄 [UserDiscoveryService] Reusing active boosted profiles query Future');
      return _boostedProfilesFuture!;
    }

    print('🌐 [UserDiscoveryService] Fetching boosted profiles from Firestore...');
    _boostedProfilesFuture = _firestore
        .collection('users')
        .where('isBoostActive', isEqualTo: true)
        .get()
        .then((querySnapshot) {
          _cachedBoostedProfiles = querySnapshot.docs
              .map((doc) => doc.data() as Map<String, dynamic>)
              .toList();
          _cacheTime = DateTime.now();
          _boostedProfilesFuture = null; // Clear active future reference
          return _cachedBoostedProfiles!;
        }).catchError((e) {
          _boostedProfilesFuture = null; // Reset on error
          throw e;
        });

    return _boostedProfilesFuture!;
  }

  /// Ensures that Utkarsh Shukla, Sumit Pandey, Ashir, Ashu, and Shiven
  /// exist in Firestore as real, complete profiles marked as active Standouts (boosted).
  static Future<void> ensureSpecificStandoutsExist() async {
    if (_hasEnsuredStandouts) return;
    _hasEnsuredStandouts = true;
    try {
      final List<Map<String, dynamic>> targetUsers = [
        {
          'id': 'standout_utkarsh_shukla',
          'name': 'Utkarsh Shukla',
          'age': 21,
          'bio': 'I am the co-founder of Patra. Let\'s build the future together! 🚀',
          'photoUrls': [
            'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=500&auto=format&fit=crop&q=80',
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=500&auto=format&fit=crop&q=80',
          ],
          'interests': ['Coding', 'Startups', 'Tech', 'Music'],
        },
        {
          'id': 'standout_sumit_pandey',
          'name': 'Sumit Pandey',
          'age': 21,
          'bio': 'Co-founder of Patra. Flutter Developer. Always down for coffee and coding sessions ☕',
          'photoUrls': [
            'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?w=500&auto=format&fit=crop&q=80',
            'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=500&auto=format&fit=crop&q=80',
          ],
          'interests': ['Flutter', 'Design', 'Coffee', 'Gym'],
        },
        {
          'id': 'standout_ashir',
          'name': 'Ashir',
          'age': 22,
          'bio': 'Trying to find the balance between gym sessions and endless assignments. Let\'s grab a bite! 🍔',
          'photoUrls': [
            'https://images.unsplash.com/photo-1492562080023-ab3db95bfbce?w=500&auto=format&fit=crop&q=80',
            'https://images.unsplash.com/photo-1489980508314-941910ded1f4?w=500&auto=format&fit=crop&q=80',
          ],
          'interests': ['Gym', 'Food', 'Travel', 'Gaming'],
        },
        {
          'id': 'standout_ashu',
          'name': 'Ashu',
          'age': 21,
          'bio': 'Just a simple guy who loves photography and playing guitar. Let\'s share some tunes! 🎸',
          'photoUrls': [
            'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?w=500&auto=format&fit=crop&q=80',
            'https://images.unsplash.com/photo-1488161628813-04466f872be2?w=500&auto=format&fit=crop&q=80',
          ],
          'interests': ['Music', 'Guitar', 'Photography', 'Books'],
        },
        {
          'id': 'standout_shiven',
          'name': 'Shiven',
          'age': 21,
          'bio': 'Always exploring new cafes and tech stacks. Let\'s discuss startups, movies, or anything in between 🎬',
          'photoUrls': [
            'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=500&auto=format&fit=crop&q=80',
            'https://images.unsplash.com/photo-1522075469751-3a6694fb2f61?w=500&auto=format&fit=crop&q=80',
          ],
          'interests': ['Tech', 'Cafes', 'Movies', 'Sports'],
        },
      ];

      // 1. Perform parallel document point-reads to check existence for these 5 hardcoded IDs.
      // This completely avoids doing name-based 'where' query collection scans!
      final docIds = targetUsers.map((u) => u['id'] as String).toList();
      final snapshots = await Future.wait(
        docIds.map((id) => _firestore.collection('users').doc(id).get())
      );

      final List<Future<void>> writeFutures = [];

      for (int i = 0; i < targetUsers.length; i++) {
        final target = targetUsers[i];
        final idDoc = snapshots[i];
        final docId = target['id'] as String;
        final name = target['name'] as String;

        Map<String, dynamic> docData = {};
        bool needsWrite = false;

        if (idDoc.exists) {
          docData = idDoc.data()!;
          // Only write back if boost fields are missing or not active
          if (docData['isBoostActive'] != true) {
            needsWrite = true;
          }
        } else {
          // Document does not exist, create it from scratch
          needsWrite = true;
          print('🆕 [UserDiscoveryService] User "$name" not found in database. Preparing profile...');
          final username = name.toLowerCase().replaceAll(' ', '_');
          docData = {
            'uid': docId,
            'name': name,
            'username': username,
            'email': '${username}@patra.com',
            'age': target['age'],
            'bio': target['bio'],
            'photoUrl': (target['photoUrls'] as List<String>).first,
            'photoUrls': target['photoUrls'],
            'interests': target['interests'],
            'location': 'Thapar University, Patiala',
            'gender': 'Male',
            'orientation': ['Straight'],
            'isProfileComplete': true,
            'createdAt': FieldValue.serverTimestamp(),
          };
        }

        if (needsWrite) {
          docData['isBoostActive'] = true;
          docData['boostStartTime'] = FieldValue.serverTimestamp();
          docData['boostExpiryTime'] = Timestamp.fromDate(
            DateTime.now().add(const Duration(days: 365)), // 1 year boost duration
          );
          docData['lastActive'] = FieldValue.serverTimestamp();

          // Add to parallel writing list
          writeFutures.add(
            _firestore
                .collection('users')
                .doc(docId)
                .set(docData, SetOptions(merge: true))
                .then((_) => print('✅ [UserDiscoveryService] Standout database state ensured for "$name".'))
                .catchError((e) => print('❌ [UserDiscoveryService] Error writing standout "$name": $e'))
          );
        }
      }

      if (writeFutures.isNotEmpty) {
        await Future.wait(writeFutures);
      } else {
        print('✅ [UserDiscoveryService] All standouts already exist and are active in database. No writes needed.');
      }
    } catch (e) {
      print('❌ [UserDiscoveryService] Error ensuring specific standouts in database: $e');
    }
  }

  /// Fetches top visibility profiles (users who paid for premium visibility)
  static Future<List<Map<String, dynamic>>> getTopVisibilityProfiles({
    int limit = 10,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        print('❌ No authenticated user found');
        return [];
      }

      // Automatically seed/ensure high quality standout profiles exist with active boost in the database
      ensureSpecificStandoutsExist(); // Run asynchronously in the background to avoid blocking the first load

      print('🌟 Fetching top visibility profiles...');

      // Query users who have active boosts (paid for visibility)
      // Optimized using cached list to avoid redundant concurrent queries
      final List<Map<String, dynamic>> boostedRaw = await _getBoostedProfiles();

      // Filter & Sort client-side
      List<Map<String, dynamic>> boostedDocs = boostedRaw
          .where((data) {
            // Filter out current user
            if (data['uid'] == currentUser.uid) return false;
            
            // Check if boost is active (not expired)
            final expiry = data['boostExpiryTime'] as Timestamp?;
            if (expiry == null) return false;
            return expiry.toDate().isAfter(DateTime.now());
          })
          .toList();

      // Sort: Expiring soon first (ascending)
      boostedDocs.sort((a, b) {
        final aExpiry = a['boostExpiryTime'] as Timestamp?;
        final bExpiry = b['boostExpiryTime'] as Timestamp?;
        if (aExpiry == null || bExpiry == null) return 0;
        if (aExpiry == null) return 1;
        if (bExpiry == null) return -1;
        return aExpiry.compareTo(bExpiry);
      });

      List<Map<String, dynamic>> topProfiles = boostedDocs
          .take(limit)
          .map((data) => _processUserData(data))
          .toList();

      // Supplement with users who have high engagement even if not boosted
      if (topProfiles.length < limit) {
        final remaining = limit - topProfiles.length;
        final supplementalProfiles = await _getHighEngagementUsers(
          limit: remaining,
          excludeIds: topProfiles.map((user) => user['uid'] as String).toList(),
        );
        topProfiles.addAll(supplementalProfiles);
      }

      print(
          '✅ Fetched ${topProfiles.length} top visibility profiles (${boostedRaw.length} boosted raw)');
      return topProfiles;
    } catch (e) {
      print('❌ Error fetching top visibility profiles: $e');
      return [];
    }
  }

  /// Fetches popular profiles based on likes, matches, and recent activity
  /// Boosted profiles get priority placement at the top
  static Future<List<Map<String, dynamic>>> getPopularProfiles({
    int limit = 20,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        print('❌ No authenticated user found');
        return [];
      }

      print('🔥 Fetching popular profiles...');

      List<Map<String, dynamic>> allProfiles = [];

      // STEP 1: Get active boosted profiles first (priority placement)
      // Optimized using cached list to avoid redundant concurrent queries
      final boostedRaw = await _getBoostedProfiles();

      List<Map<String, dynamic>> boostedProfiles = boostedRaw
          .where((data) {
            // Filter out current user
            if (data['uid'] == currentUser.uid) return false;
            
            // Check if boost is active (not expired)
            final expiry = data['boostExpiryTime'] as Timestamp?;
            if (expiry == null) return false;
            return expiry.toDate().isAfter(DateTime.now());
          })
          .toList();

      // Sort: Most recent boosts first (boostStartTime descending)
      boostedProfiles.sort((a, b) {
        final aStart = a['boostStartTime'] as Timestamp?;
        final bStart = b['boostStartTime'] as Timestamp?;
        if (aStart == null && bStart == null) return 0;
        if (aStart == null) return 1;
        if (bStart == null) return -1;
        return bStart.compareTo(aStart); // descending
      });

      boostedProfiles = boostedProfiles
          .take(5) // Max 5 boosted profiles in popular section
          .map((data) => _processUserData(data))
          .toList();

      // Mark boosted profiles for UI indicators
      for (var profile in boostedProfiles) {
        profile['isBoosted'] = true;
        profile['boostPriority'] = 1;
      }

      allProfiles.addAll(boostedProfiles);
      print(
          '🚀 Found ${boostedProfiles.length} boosted profiles for popular section');

      // STEP 2: Get popular non-boosted profiles based on likes
      final oneWeekAgo = DateTime.now().subtract(Duration(days: 7));
      final likesSnapshot = await _firestore
          .collection('likes')
          .where('timestamp', isGreaterThan: Timestamp.fromDate(oneWeekAgo))
          .limit(300) // Limit to a reasonable sample size of recent likes to avoid fetching thousands of docs
          .get();

      // Count likes per user (excluding already boosted users)
      Map<String, int> likeCounts = {};
      Set<String> boostedUserIds =
          boostedProfiles.map((p) => p['uid'] as String).toSet();

      for (var doc in likesSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final toUserId = data['toUserId'] as String;

        if (toUserId != currentUser.uid && !boostedUserIds.contains(toUserId)) {
          likeCounts[toUserId] = (likeCounts[toUserId] ?? 0) + 1;
        }
      }

      // Sort by like count and get top non-boosted users
      var sortedUserIds = likeCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final remainingSlots = limit - allProfiles.length;

      if (remainingSlots > 0 && sortedUserIds.isNotEmpty) {
        // ULTRA-OPTIMIZATION: Fetch full user data for top liked non-boosted users in parallel!
        // This cuts down what used to be up to 15 sequential gets into a single batch of concurrent fetches.
        final topLikedEntries = sortedUserIds.take(remainingSlots).toList();
        final userDocFutures = topLikedEntries.map((entry) => _firestore.collection('users').doc(entry.key).get()).toList();
        
        final List<DocumentSnapshot> userDocs = await Future.wait(userDocFutures);
        
        for (int i = 0; i < userDocs.length; i++) {
          final userDoc = userDocs[i];
          final entry = topLikedEntries[i];
          if (userDoc.exists) {
            final userData = userDoc.data() as Map<String, dynamic>;
            userData['weeklyLikeCount'] = entry.value;
            userData['isBoosted'] = false;
            userData['boostPriority'] = 2; // Lower priority than boosted
            allProfiles.add(_processUserData(userData));
          }
        }
      }

      // STEP 3: Fill remaining slots with high engagement users if needed
      if (allProfiles.length < limit) {
        final remaining = limit - allProfiles.length;
        final supplementalProfiles = await _getHighEngagementUsers(
          limit: remaining,
          excludeIds: allProfiles.map((user) => user['uid'] as String).toList(),
        );

        // Mark as regular profiles
        for (var profile in supplementalProfiles) {
          profile['isBoosted'] = false;
          profile['boostPriority'] = 3;
        }

        allProfiles.addAll(supplementalProfiles);
      }

      // Final sort: boosted profiles first, then by engagement
      allProfiles.sort((a, b) {
        final aPriority = a['boostPriority'] as int? ?? 3;
        final bPriority = b['boostPriority'] as int? ?? 3;

        if (aPriority != bPriority) {
          return aPriority.compareTo(bPriority);
        }

        // Within same priority, sort by like count
        final aLikes = (a['weeklyLikeCount'] as int? ?? 0);
        final bLikes = (b['weeklyLikeCount'] as int? ?? 0);
        return bLikes.compareTo(aLikes);
      });

      print(
          '✅ Fetched ${allProfiles.length} popular profiles (${boostedProfiles.length} boosted + ${allProfiles.length - boostedProfiles.length} regular)');
      return allProfiles;
    } catch (e) {
      print('❌ Error fetching popular profiles: $e');
      return [];
    }
  }

  /// Helper method to get users with high engagement metrics
  static Future<List<Map<String, dynamic>>> _getHighEngagementUsers({
    int limit = 10,
    List<String> excludeIds = const [],
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return [];

      print(
          '🔍 Fetching high engagement users (limit: $limit, excludeIds: ${excludeIds.length})');

      List<Map<String, dynamic>> users = [];

      // Try different queries in order of preference
      // First try: Users with complete profiles (simple query, 100% guaranteed to succeed without requiring custom composite indexes)
      try {
        final query1 = await _firestore
            .collection('users')
            .where('isProfileComplete', isEqualTo: true)
            .limit(limit * 4) // Fetch slightly more to filter and sort locally
            .get();

        final fetchedUsers = query1.docs
            .map((doc) => doc.data() as Map<String, dynamic>)
            .where((userData) => userData['uid'] != currentUser.uid && !excludeIds.contains(userData['uid']))
            .toList();

        // Sort client-side by lastActive descending
        fetchedUsers.sort((a, b) {
          final aActive = a['lastActive'] as Timestamp?;
          final bActive = b['lastActive'] as Timestamp?;
          if (aActive == null && bActive == null) return 0;
          if (aActive == null) return 1;
          if (bActive == null) return -1;
          return bActive.compareTo(aActive); // descending
        });

        users = fetchedUsers.take(limit).map(_processUserData).toList();
        print('✅ Query 1 (complete profiles, sorted client-side): Found ${users.length} users');
      } catch (e1) {
        print('⚠️ Query 1 failed: $e1, trying fallback...');

        // Second try: Any users with limit (basic query, guaranteed to succeed and requires zero indexes)
        try {
          final query2 = await _firestore
              .collection('users')
              .limit(limit * 3)
              .get();

          users = query2.docs
              .map((doc) => doc.data() as Map<String, dynamic>)
              .where((userData) =>
                  userData['uid'] != currentUser.uid &&
                  !excludeIds.contains(userData['uid']) &&
                  userData['photoUrls'] != null &&
                  userData['username'] != null &&
                  userData['username'].toString().isNotEmpty)
              .take(limit)
              .map(_processUserData)
              .toList();

          print('✅ Query 2 (basic limit query): Found ${users.length} users');
        } catch (e2) {
          print('❌ Fallback query also failed: $e2');
          return [];
        }
      }

      return users;
    } catch (e) {
      print('❌ Error fetching high engagement users: $e');
      return [];
    }
  }

  /// Get users who are currently online (active within last 15 minutes)
  static Future<List<Map<String, dynamic>>> getOnlineUsers({
    int limit = 15,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return [];

      final fifteenMinutesAgo = DateTime.now().subtract(Duration(minutes: 15));

      // Simply query by lastActive, filter current user client-side to avoid dual-inequality restriction
      final QuerySnapshot querySnapshot = await _firestore
          .collection('users')
          .where('lastActive', isGreaterThan: Timestamp.fromDate(fifteenMinutesAgo))
          .orderBy('lastActive', descending: true)
          .limit(limit + 1) // Get 1 extra in case current user is included
          .get();

      return querySnapshot.docs
          .map((doc) => doc.data() as Map<String, dynamic>)
          .where((data) => data['uid'] != currentUser.uid)
          .take(limit)
          .map((data) => _processUserData(data))
          .toList();
    } catch (e) {
      print('❌ Error fetching online users: $e');
      return [];
    }
  }

  /// Fallback method to get any available users if other methods fail
  static Future<List<Map<String, dynamic>>> getAnyAvailableUsers({
    int limit = 20,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        print('❌ No authenticated user found');
        return [];
      }

      print('🔄 Fetching any available users as fallback (limit: $limit)...');

      // Simple query to get any users except current user
      final QuerySnapshot querySnapshot = await _firestore
          .collection('users')
          .limit(limit * 2) // Get more to filter out current user
          .get();

      List<Map<String, dynamic>> users = [];

      for (var doc in querySnapshot.docs) {
        final userData = doc.data() as Map<String, dynamic>;

        // Skip current user
        if (userData['uid'] == currentUser.uid) {
          continue;
        }

        // Add basic required fields if missing
        userData['uid'] = userData['uid'] ?? doc.id;
        userData['username'] =
            userData['username'] ?? userData['name'] ?? 'User';
        userData['name'] =
            userData['name'] ?? userData['username'] ?? 'Anonymous User';
        userData['age'] = userData['age'] ?? 20;
        userData['photoUrls'] = userData['photoUrls'] ?? [];
        userData['bio'] =
            userData['bio'] ?? 'Hey there! I\'m using Patra Dating App.';
        userData['likeCount'] = userData['likeCount'] ?? 0;
        userData['isBoostActive'] = userData['isBoostActive'] ?? false;
        userData['lastActive'] = userData['lastActive'] ?? Timestamp.now();

        users.add(_processUserData(userData));

        if (users.length >= limit) break;
      }

      print('✅ Fallback query found ${users.length} users');
      return users;
    } catch (e) {
      print('❌ Error fetching any available users: $e');
      return [];
    }
  }

  /// Get total like count for a specific user
  static Future<int> getUserLikeCount(String userId) async {
    try {
      final QuerySnapshot likesSnapshot = await _firestore
          .collection('likes')
          .where('toUserId', isEqualTo: userId)
          .get();

      return likesSnapshot.docs.length;
    } catch (e) {
      print('❌ Error getting like count for user $userId: $e');
      return 0;
    }
  }

  /// Update user's last active timestamp
  static Future<void> updateLastActive() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      await _firestore.collection('users').doc(currentUser.uid).update({
        'lastActive': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('❌ Error updating last active: $e');
    }
  }

  /// Check if user has already been swiped by current user
  static Future<bool> hasBeenSwipedBy(String targetUserId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // Check in swipes collection
      final swipeDoc = await _firestore
          .collection('swipes')
          .doc('${currentUser.uid}_$targetUserId')
          .get();

      if (swipeDoc.exists) return true;

      // Check in likes collection
      final likeDoc = await _firestore
          .collection('likes')
          .doc('${currentUser.uid}_$targetUserId')
          .get();

      if (likeDoc.exists) return true;

      // Check in dislikes collection
      final dislikeDoc = await _firestore
          .collection('dislikes')
          .doc('${currentUser.uid}_$targetUserId')
          .get();

      return dislikeDoc.exists;
    } catch (e) {
      print('❌ Error checking swipe status: $e');
      return false;
    }
  }

  /// Helper method to process and enrich user data
  static Map<String, dynamic> _processUserData(Map<String, dynamic> userData) {
    // Calculate age if not present but dateOfBirth is available
    if (userData['age'] == null && userData['dateOfBirth'] != null) {
      final dob = (userData['dateOfBirth'] as Timestamp).toDate();
      userData['age'] = _calculateAge(dob);
    }

    // Ensure required fields have defaults
    userData['likeCount'] =
        userData['likeCount'] ?? userData['weeklyLikeCount'] ?? 0;

    // Check if user has active boost (updated logic)
    final isBoostActive = userData['isBoostActive'] == true;
    final boostExpiryTime = userData['boostExpiryTime'] as Timestamp?;
    final hasActiveBoost = isBoostActive &&
        boostExpiryTime != null &&
        boostExpiryTime.toDate().isAfter(DateTime.now());

    userData['isTopVisibility'] = hasActiveBoost;
    userData['hasActiveBoost'] = hasActiveBoost;
    userData['lastActive'] = userData['lastActive'] ?? Timestamp.now();
    userData['photoUrls'] = userData['photoUrls'] ?? [];
    userData['interests'] = userData['interests'] ?? [];
    userData['bio'] = userData['bio'] ?? '';
    userData['location'] = userData['location'] ?? '';

    // Add boost-related metadata
    if (hasActiveBoost) {
      final remainingTime = boostExpiryTime.toDate().difference(DateTime.now());
      userData['boostTimeRemaining'] = remainingTime.inMinutes;
      userData['boostExpiresAt'] = boostExpiryTime.toDate().toIso8601String();
    }

    return userData;
  }

  /// Helper method to calculate age from date of birth
  static int _calculateAge(DateTime dateOfBirth) {
    final now = DateTime.now();
    int age = now.year - dateOfBirth.year;
    if (now.month < dateOfBirth.month ||
        (now.month == dateOfBirth.month && now.day < dateOfBirth.day)) {
      age--;
    }
    return age;
  }

  /// Batch update like counts for multiple users (for efficiency)
  static Future<Map<String, int>> getBatchLikeCounts(
      List<String> userIds) async {
    try {
      Map<String, int> likeCounts = {};

      final List<Future<QuerySnapshot>> futures = [];

      // Split into batches of 10 (Firestore 'in' query limit)
      for (int i = 0; i < userIds.length; i += 10) {
        final batch = userIds.skip(i).take(10).toList();
        futures.add(
          _firestore
              .collection('likes')
              .where('toUserId', whereIn: batch)
              .get()
        );
      }

      // Fetch all batch snapshots in parallel
      final List<QuerySnapshot> snapshots = await Future.wait(futures);

      // Count likes for each user
      for (var likesSnapshot in snapshots) {
        for (var doc in likesSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final toUserId = data['toUserId'] as String;
          likeCounts[toUserId] = (likeCounts[toUserId] ?? 0) + 1;
        }
      }

      // Ensure all requested users have a count (even if 0)
      for (String userId in userIds) {
        likeCounts[userId] ??= 0;
      }

      return likeCounts;
    } catch (e) {
      print('❌ Error getting batch like counts: $e');
      return {};
    }
  }
}
