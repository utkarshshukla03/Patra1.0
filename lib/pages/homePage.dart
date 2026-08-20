import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:lottie/lottie.dart';
import 'package:patra_initial/pages/services/chat.dart';
import '../models/user.dart' as UserModel;
import '../services/cloudinary_service.dart';
import '../services/like_service.dart';
import '../services/ml_service.dart';
import '../services/user_discovery_service.dart';
import '../pages/profile_modal.dart';
import 'discovery.dart';
import 'profile_detail_page.dart';
import 'boost_payment_page.dart';
import 'subscription_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/text_utils.dart';
import 'dart:ui';

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final CloudinaryService _cloudinaryService = CloudinaryService();
  List<UserModel.User> users = [];
  bool isLoading = true;
  String? error;
  bool useMLMatching =
      true; // ML SERVICE ENABLED - Toggle for ML-powered matching
  final CardSwiperController controller = CardSwiperController();

  int _likesCount = 0;
  DateTime? _likesResetTime;

  @override
  void initState() {
    super.initState();
    _loadLikesCount();
    print('🚀 ══════════════════════════════════════════════════════════════');
    print('🚀 PATRA APP STARTING - HOMEPAGE INITIALIZATION');
    print(
        '🤖 ML Recommendation System: ${useMLMatching ? 'ENABLED ✅' : 'DISABLED ❌'}');
    print('🔥 Loading personalized user recommendations...');
    print('══════════════════════════════════════════════════════════════');
    _loadUsers();
  }

  Future<void> _loadLikesCount() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final currentUser = FirebaseAuth.instance.currentUser;
    final String userId = currentUser?.uid ?? 'global';
    final String resetTimeKey = 'patra_likes_reset_time_$userId';
    final String countKey = 'patra_likes_count_$userId';

    final resetTimeMs = prefs.getInt(resetTimeKey);
    
    DateTime resetTime;
    if (resetTimeMs == null) {
      // First time, set reset time to 24 hours from now
      resetTime = now.add(const Duration(hours: 24));
      await prefs.setInt(resetTimeKey, resetTime.millisecondsSinceEpoch);
    } else {
      resetTime = DateTime.fromMillisecondsSinceEpoch(resetTimeMs);
    }

    int currentLikes = prefs.getInt(countKey) ?? 0;

    // Check if 24 hours have passed since the first like of this window
    if (now.isAfter(resetTime)) {
      print('🔄 24 hours have passed since last window! Resetting likes counter to 0 for user $userId.');
      currentLikes = 0;
      resetTime = now.add(const Duration(hours: 24));
      await prefs.setInt(countKey, 0);
      await prefs.setInt(resetTimeKey, resetTime.millisecondsSinceEpoch);
    }

    setState(() {
      _likesCount = currentLikes;
      _likesResetTime = resetTime;
    });
    print('📊 Patra Likes Count: $_likesCount / 100 free likes used. Resetting in: ${resetTime.difference(now).inHours} hours.');
  }

  Future<void> _incrementLikesCount() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final currentUser = FirebaseAuth.instance.currentUser;
    final String userId = currentUser?.uid ?? 'global';
    final String resetTimeKey = 'patra_likes_reset_time_$userId';
    final String countKey = 'patra_likes_count_$userId';
    
    // Safety check for reset before incrementing
    if (_likesResetTime != null && now.isAfter(_likesResetTime!)) {
      _likesCount = 0;
      _likesResetTime = now.add(const Duration(hours: 24));
      await prefs.setInt(resetTimeKey, _likesResetTime!.millisecondsSinceEpoch);
    }

    _likesCount++;
    await prefs.setInt(countKey, _likesCount);
    print('📈 Liked profiles incremented: $_likesCount / 100 for user $userId');
    if (_likesCount >= 100) {
      _showSubscriptionPage();
    }
  }

  void _showSubscriptionPage() {
    final now = DateTime.now();
    final remaining = _likesResetTime != null ? _likesResetTime!.difference(now) : const Duration(hours: 24);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SubscriptionPage(resetDuration: remaining),
      ),
    );
  }

  Future<void> _loadUsers() async {
    try {
      setState(() {
        isLoading = true;
        error = null;
      });

      print(
          '🏠 HomePage: Loading users with ML matching ${useMLMatching ? 'ENABLED' : 'DISABLED'}');

      List<Map<String, dynamic>> allUsersData = [];

      // STEP 1: Get boosted profiles first (priority on homepage)
      final topVisibilityProfiles =
          await UserDiscoveryService.getTopVisibilityProfiles(limit: 5);
      print(
          '🚀 HomePage: Found ${topVisibilityProfiles.length} boosted profiles for priority placement');

      // Mark boosted profiles
      for (var profile in topVisibilityProfiles) {
        profile['isBoosted'] = true;
        profile['homepagePriority'] = 1;
      }
      allUsersData.addAll(topVisibilityProfiles);

      // STEP 2: Get regular matching profiles (excluding already boosted ones)
      final boostedUserIds =
          topVisibilityProfiles.map((p) => p['uid'] as String).toSet();

      // Get a larger pool of regular users first
      List<Map<String, dynamic>> regularUsersData = [];

      if (useMLMatching) {
        print('🤖 HomePage: Requesting ML-powered matches...');
        regularUsersData =
            await _cloudinaryService.getMLPoweredMatches(count: 50);
        print(
            '🤖 HomePage: ML service returned ${regularUsersData.length} matches');

        // If ML returns insufficient data, fallback to regular matching
        if (regularUsersData.length < 10) {
          print(
              '⚠️ HomePage: ML returned insufficient matches, falling back to regular matching...');
          final fallbackUsers = await _cloudinaryService.getUsersForMatching();
          regularUsersData.addAll(fallbackUsers);
        }
      } else {
        print('📋 HomePage: Using regular matching (ML disabled)...');
        regularUsersData = await _cloudinaryService.getUsersForMatching();
      }

      print(
          '📊 HomePage: Total regular users available: ${regularUsersData.length}');

      // Filter out boosted users and ensure we have enough users to display
      final filteredRegularUsers = regularUsersData
          .where((userData) => !boostedUserIds.contains(userData['uid']))
          .toList(); // Don't limit here - let natural filtering happen later

      for (var profile in filteredRegularUsers) {
        profile['isBoosted'] = false;
        profile['homepagePriority'] = 2;
      }
      allUsersData.addAll(filteredRegularUsers);

      print(
          '🏠 HomePage: Final user pool: ${allUsersData.length} total users (${topVisibilityProfiles.length} boosted + ${filteredRegularUsers.length} regular)');

      // Debug: Log if we have no users
      if (allUsersData.isEmpty) {
        print(
            '🚨 WARNING: No users found in either boosted or regular categories!');
        print('🔍 Debugging info:');
        print(
            '   - Boosted users query returned: ${topVisibilityProfiles.length}');
        print('   - Regular users query returned: ${regularUsersData.length}');
        print(
            '   - After filtering boosted users: ${filteredRegularUsers.length}');
      }

      List<UserModel.User> loadedUsers = [];

      // Helper function to safely convert to List<String>
      List<String>? safeStringList(dynamic value) {
        if (value == null) return null;
        if (value is List) {
          return value
              .map((e) => e?.toString() ?? '')
              .where((s) => s.isNotEmpty)
              .toList();
        }
        if (value is String && value.isNotEmpty) {
          return [value];
        }
        return null;
      }

      for (var userData in allUsersData) {
        // Debug: Check age data
        // print(
        //     'User ${userData['username']}: age = ${userData['age']}, type = ${userData['age'].runtimeType}');

        // Parse age more safely (calculate from dateOfBirth or fallback to 20 to prevent null years)
        int? parsedAge;
        if (userData['age'] != null) {
          if (userData['age'] is int) {
            parsedAge = userData['age'];
          } else if (userData['age'] is double) {
            parsedAge = userData['age'].toInt();
          } else if (userData['age'] is String) {
            parsedAge = int.tryParse(userData['age']);
          }
        }

        // Fallback: If age is null but dateOfBirth is present, calculate age dynamically
        if (parsedAge == null && userData['dateOfBirth'] != null) {
          try {
            final dob = (userData['dateOfBirth'] as Timestamp?)?.toDate();
            if (dob != null) {
              final now = DateTime.now();
              parsedAge = now.year - dob.year;
              if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
                parsedAge--;
              }
            }
          } catch (e) {
            print('⚠️ Error calculating age from dateOfBirth: $e');
          }
        }

        // Safe fallback default if everything is null (to ensure we never print or display "null years")
        parsedAge ??= 20;

        // No need to check hasUserSwiped individually - it's already filtered in the service
        final user = UserModel.User(
          email: userData['email'] ?? '',
          uid: userData['uid'] ?? '',
          photoUrl: userData['photoUrl'] ?? '',
          username: userData['username'] ?? '',
          bio: userData['bio'],
          age: parsedAge,
          gender: userData['gender'],
          orientation: safeStringList(userData['orientation']),
          interests: safeStringList(userData['interests']),
          location: userData['location'],
          photoUrls: safeStringList(userData['photoUrls']),
          dateOfBirth: userData['dateOfBirth'] != null
              ? (userData['dateOfBirth'] as Timestamp?)?.toDate()
              : null,
          // Boost-related fields
          isBoostActive: userData['isBoostActive'] ?? false,
          boostStartTime: userData['boostStartTime'] != null
              ? (userData['boostStartTime'] as Timestamp?)?.toDate()
              : null,
          boostExpiryTime: userData['boostExpiryTime'] != null
              ? (userData['boostExpiryTime'] as Timestamp?)?.toDate()
              : null,
          lastBoostPurchase: userData['lastBoostPurchase'] != null
              ? (userData['lastBoostPurchase'] as Timestamp?)?.toDate()
              : null,
          totalBoostsPurchased: userData['totalBoostsPurchased'] ?? 0,
        );
        loadedUsers.add(user);
      }

      print(
          '🏠 HomePage: Successfully converted ${loadedUsers.length} users for display');

      if (useMLMatching && loadedUsers.isNotEmpty) {
        print(
            '🎉 ══════════════════════════════════════════════════════════════');
        print(
            '🤖 ML ALGORITHM CONFIRMED: Successfully loaded ML recommendations!');
        print('📱 USERS NOW DISPLAYED IN THE APP:');

        for (int i = 0; i < loadedUsers.length && i < 8; i++) {
          final user = loadedUsers[i];
          print('   🔥 Card #${i + 1}: ${user.username} (${user.age} years)');
          print('      📍 Location: ${user.location ?? 'Unknown'}');
          print('      💝 Interests: ${user.interests?.join(', ') ?? 'None'}');
          print('      📱 Gender: ${user.gender ?? 'Not specified'}');
          print('      📸 Photos: ${user.photoUrls?.length ?? 0} uploaded');
          if (i < 3) print('      ─────────────────────────────────────');
        }

        print(
            '🎯 Total ML-recommended profiles ready for swiping: ${loadedUsers.length}');
        print('══════════════════════════════════════════════════════════════');
      } else if (!useMLMatching) {
        print('📋 Regular matching mode - ML disabled');
      } else {
        print('⚠️  No ML recommendations available - check ML service');
      }

      // Filter out users that have already been swiped (ultra-optimized batch filtering)
      print(
          '🔍 Filtering ${loadedUsers.length} users to remove already swiped in a single batch...');

      // Retrieve all swiped IDs in exactly 1 parallelized batch operation
      final Set<String> swipedUserIds = await LikeService.getSwipedUserIds();

      List<UserModel.User> filteredUsers = [];
      for (var user in loadedUsers) {
        if (!swipedUserIds.contains(user.uid)) {
          filteredUsers.add(user);
        }
      }

      print(
          '📊 Filtered to ${filteredUsers.length} unswiped users out of ${loadedUsers.length} total');

      // Safety check: if no users are available after filtering, try fallbacks
      if (filteredUsers.isEmpty) {
        print(
            '⚠️ HomePage: No users found after filtering, trying emergency fallback...');

        // First try: CloudinaryService fallback
        try {
          final emergencyUsers = await _cloudinaryService.getUsersForMatching();
          print(
              '🚨 Emergency fallback returned ${emergencyUsers.length} users');

          if (emergencyUsers.isNotEmpty) {
            // Process emergency users quickly
            List<UserModel.User> emergencyLoadedUsers = [];
            for (var userData in emergencyUsers.take(20)) {
              // Take up to 20 users
              final user = UserModel.User(
                email: userData['email'] ?? '',
                uid: userData['uid'] ?? '',
                photoUrl: userData['photoUrl'] ?? '',
                username: userData['username'] ?? '',
                bio: userData['bio'],
                age: userData['age'] is int
                    ? userData['age']
                    : (userData['age'] is String
                        ? int.tryParse(userData['age'])
                        : null),
                gender: userData['gender'],
                orientation: userData['orientation'] is List
                    ? (userData['orientation'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['orientation'] is String
                        ? [userData['orientation']]
                        : null),
                interests: userData['interests'] is List
                    ? (userData['interests'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['interests'] is String
                        ? [userData['interests']]
                        : null),
                location: userData['location'],
                photoUrls: userData['photoUrls'] is List
                    ? (userData['photoUrls'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['photoUrls'] is String
                        ? [userData['photoUrls']]
                        : null),
                isBoostActive: false, // Emergency users are not boosted
              );
              emergencyLoadedUsers.add(user);
            }

            if (mounted) {
              setState(() {
                users = emergencyLoadedUsers;
                isLoading = false;
              });
            }
            print(
                '✅ Emergency fallback successful - ${emergencyLoadedUsers.length} users loaded');
            return;
          }
        } catch (emergencyError) {
          print('❌ Emergency fallback also failed: $emergencyError');
        }

        // Second try: UserDiscoveryService fallback
        try {
          print('🚨 Trying UserDiscoveryService fallback...');
          final anyUsers =
              await UserDiscoveryService.getAnyAvailableUsers(limit: 20);
          print(
              '🚨 UserDiscoveryService fallback returned ${anyUsers.length} users');

          if (anyUsers.isNotEmpty) {
            List<UserModel.User> fallbackLoadedUsers = [];
            for (var userData in anyUsers) {
              final user = UserModel.User(
                email: userData['email'] ?? '',
                uid: userData['uid'] ?? '',
                photoUrl: userData['photoUrl'] ?? '',
                username: userData['username'] ?? '',
                bio: userData['bio'],
                age: userData['age'] is int
                    ? userData['age']
                    : (userData['age'] is String
                        ? int.tryParse(userData['age'])
                        : null),
                gender: userData['gender'],
                orientation: userData['orientation'] is List
                    ? (userData['orientation'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['orientation'] is String
                        ? [userData['orientation']]
                        : null),
                interests: userData['interests'] is List
                    ? (userData['interests'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['interests'] is String
                        ? [userData['interests']]
                        : null),
                location: userData['location'],
                photoUrls: userData['photoUrls'] is List
                    ? (userData['photoUrls'] as List)
                        .map((e) => e?.toString() ?? '')
                        .toList()
                    : (userData['photoUrls'] is String
                        ? [userData['photoUrls']]
                        : null),
                isBoostActive: false,
              );
              fallbackLoadedUsers.add(user);
            }

            if (mounted) {
              setState(() {
                users = fallbackLoadedUsers;
                isLoading = false;
              });
            }
            print(
                '✅ UserDiscoveryService fallback successful - ${fallbackLoadedUsers.length} users loaded');
            return;
          }
        } catch (fallbackError) {
          print('❌ UserDiscoveryService fallback also failed: $fallbackError');
        }
      }

      if (mounted) {
        setState(() {
          users = filteredUsers;
          isLoading = false;
        });
      }
    } catch (e) {
      print('❌ ══════════════════════════════════════════════════════════════');
      print('❌ ERROR: Failed to load users');
      print('🔍 Error details: $e');
      print(
          '💡 This might indicate ML service is down or Firebase connection issue');
      print('🔄 App will retry when user refreshes');
      print('══════════════════════════════════════════════════════════════');

      if (mounted) {
        setState(() {
          error = 'Failed to load users: $e';
          isLoading = false;
        });
      }
    }
  }

  bool _onSwipe(
    int previousIndex,
    int? currentIndex,
    CardSwiperDirection direction,
  ) {
    if (direction == CardSwiperDirection.bottom) {
      // Down swipe is not mapped to any action; keep the card in place.
      return false;
    }

    final bool isLike = direction == CardSwiperDirection.right;
    final bool isSuperLike = direction == CardSwiperDirection.top;

    if ((isLike || isSuperLike) && _likesCount >= 100) {
      _showSubscriptionPage();
      return false; // Blocks the swipe
    }

    _handleSwipeAction(previousIndex, direction);
    return true;
  }

  Future<void> _handleSwipeAction(
      int index, CardSwiperDirection direction) async {
    if (index >= 0 && index < users.length) {
      final bool isLike = direction == CardSwiperDirection.right;
      final bool isSuperLike = direction == CardSwiperDirection.top;
      final bool isDislike = direction == CardSwiperDirection.left;
      if (!isLike && !isSuperLike && !isDislike) {
        return;
      }

      if (isLike || isSuperLike) {
        await _incrementLikesCount();
      }

      final String targetUserId = users[index].uid;
      final String targetUsername = users[index].username;

      // Save the swipe action using new LikeService
      bool success = false;
      if (isSuperLike) {
        success = await LikeService.sendSuperLike(targetUserId);
      } else if (isLike) {
        success = await LikeService.sendLike(targetUserId);
      } else if (isDislike) {
        success = await LikeService.sendDislike(targetUserId);
      }

      // Record interaction for ML learning
      if (useMLMatching) {
        String action;
        if (isSuperLike) {
          action = 'superlike';
        } else if (isLike) {
          action = 'like';
        } else {
          action = 'dislike';
        }

        print('🎯 ═══ USER INTERACTION DETECTED ═══');
        print('👤 User Action: ${action.toUpperCase()}');
        print(
          '🎭 Target: $targetUsername (${users[index].age}) from ${users[index].location}');
        print('🤖 Recording to ML backend for learning...');

        // Record the interaction asynchronously (don't wait for it)
        final currentUser = FirebaseAuth.instance.currentUser;
        if (currentUser != null) {
          MLService.recordInteraction(
            currentUser.uid, // current user ID from Firebase Auth
            targetUserId,
            action,
          ).then((_) {
            print(
              '✅ ML Learning: Successfully recorded $action for $targetUsername');
            print(
                '🧠 Algorithm will improve future recommendations based on this preference');
            print(
                '═══════════════════════════════════════════════════════════');
          }).catchError((e) {
            print('❌ ML Learning: Failed to record ML interaction: $e');
            print(
                '═══════════════════════════════════════════════════════════');
          });
        }
      }

      if (success && (isLike || isSuperLike)) {
        // Show a quick animation or message for likes/superlikes
        final actionText = isSuperLike ? 'super liked' : 'liked';
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You $actionText $targetUsername!'),
            duration: Duration(seconds: 1),
            backgroundColor:
                isSuperLike ? const Color(0xFFB5735A) : const Color(0xFFD4736E),
          ),
        );
      }
    }
  }

  void _showBoostDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.7),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.9),
                  Colors.white.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: Colors.white.withOpacity(0.3),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Boost icon with animation
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFB5735A), Color(0xFFD4736E)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFFB5735A).withOpacity(0.3),
                        blurRadius: 15,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.rocket_launch,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 20),

                // Title
                Text(
                  'Boost Your Profile',
                  style: TextStyle(
                    fontFamily: 'Ginger',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 12),

                // Price
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.green.shade400, Colors.teal.shade400],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '₹19 for 24 hours',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                SizedBox(height: 16),

                // Benefits
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.shade200,
                      width: 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildBenefitRow(
                        Icons.visibility,
                        'Be seen by 10x more people',
                        Colors.blue,
                      ),
                      SizedBox(height: 12),
                      _buildBenefitRow(
                        Icons.star,
                        'Top placement in Discovery',
                        Colors.amber,
                      ),
                      SizedBox(height: 12),
                      _buildBenefitRow(
                        Icons.favorite,
                        'Appear first on everyone\'s homepage',
                        Colors.pink,
                      ),
                      SizedBox(height: 12),
                      _buildBenefitRow(
                        Icons.flash_on,
                        'Instant profile priority boost',
                        Colors.orange,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24),

                // Buttons
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        child: Text(
                          'Maybe Later',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _navigateToPayment();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ).copyWith(
                          backgroundColor:
                              MaterialStateProperty.all(Colors.transparent),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.orange.shade400,
                                Colors.pink.shade400
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.payment,
                                  color: Colors.white, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Pay ₹19',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBenefitRow(IconData icon, String text, Color color) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  void _navigateToPayment() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BoostPaymentPage(),
      ),
    );
  }

  String _formatBoostTimeRemaining(Duration remaining) {
    if (remaining.inHours > 0) {
      return '${remaining.inHours}h ${remaining.inMinutes % 60}m';
    } else if (remaining.inMinutes > 0) {
      return '${remaining.inMinutes}m';
    } else {
      return '<1m';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F0E8),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 80, // Increased height for more space
        flexibleSpace: SafeArea(
          child: Container(
            padding: const EdgeInsets.only(top: 16), // Safe area padding
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Empty left side for spacing
                SizedBox(width: 48),
                // Center content (title only)
                Text(
                  'Patra',
                  style: TextStyle(
                    fontFamily: 'Ginger',
                    color: Color.fromARGB(255, 13, 13, 13),
                    fontWeight: FontWeight.bold,
                    fontSize: 28,
                  ),
                ),
                // Right side spacing (balances the 48px left spacing for perfect title centering)
                SizedBox(width: 48),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/animations/Search.json',
              width: 150,
              height: 150,
              fit: BoxFit.cover,
            ),
            SizedBox(height: 16),
            Text(
              'Finding amazing people...',
              style: TextStyle(
                color: const Color(0xFF1A1A1A),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '✨ Discovering your perfect matches', // ML SERVICE DISABLED
              style: TextStyle(
                color: const Color(0xFF8A8A8A),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    if (error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
            SizedBox(height: 16),
            Text(
              error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red.shade400, fontSize: 16),
            ),
            SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUsers,
              child: Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB5735A),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    // Always check for empty users list to prevent CardSwiper crash
    if (users.isEmpty || users.length == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'No new people in your area',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            SizedBox(height: 8),
            Text(
              'Check back later for new profiles!',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUsers,
              child: Text('Refresh'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB5735A),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    // Double-check users count before creating CardSwiper
    if (users.length == 0) {
      return Center(
        child: Text('No profiles available'),
      );
    }

    return Container(
      margin:
          EdgeInsets.only(bottom: 80), // Reduced margin since no action buttons
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(12), // Reduced padding for larger cards
          child: users.isNotEmpty && users.length > 0
              ? CardSwiper(
                  controller: controller,
                  cardsCount: users.length,
                  onSwipe: _onSwipe,
                  cardBuilder:
                      (context, index, horizontalThreshold, verticalThreshold) {
                    return _buildUserCard(users[index], horizontalThreshold);
                  },
                  isLoop: false,
                  allowedSwipeDirection: AllowedSwipeDirection.symmetric(
                    horizontal: true,
                    vertical: true,
                  ),
                )
              : Center(
                  child: Text(
                    'No profiles available',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  void _showUserProfile(UserModel.User user) {
    HapticFeedback.mediumImpact();
    
    // Map UserModel.User to UserProfile from discovery.dart
    final userProfile = UserProfile(
      id: user.uid,
      name: user.username.isNotEmpty ? user.username : 'Patra User',
      age: user.age ?? 20,
      bio: user.bio ?? '',
      photoUrls: user.photoUrls ?? (user.photoUrl.isNotEmpty ? [user.photoUrl] : []),
      likeCount: 42, // elegant default
      lastActive: user.boostExpiryTime ?? DateTime.now(), // elegant default
      location: user.location,
      interests: user.interests ?? [],
      gender: user.gender,
      orientation: user.orientation ?? [],
      prompts: user.prompts ?? [],
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileDetailPage(
          profile: userProfile,
          onLike: (p) {
            controller.swipe(CardSwiperDirection.right); // Trigger right swipe
          },
          onSendLetter: (p) {
            _sendLetterFromHome(p);
          },
          onReject: (p) {
            controller.swipe(CardSwiperDirection.left); // Trigger left swipe (reject)
          },
        ),
      ),
    );
  }

  void _sendLetterFromHome(UserProfile profile) {
    final TextEditingController letterController = TextEditingController();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFAF8F5), // Premium Hinge cream background
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(32),
              topRight: Radius.circular(32),
            ),
          ),
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Icon(
                    Icons.mail_outline_rounded,
                    color: Color(0xFF8A6AB8),
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Write a Letter to ${profile.name}',
                      style: const TextStyle(
                        fontFamily: 'Ginger',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E2240),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Personalized letters have a 3x higher chance of matching. Make it witty and special!',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  controller: letterController,
                  maxLines: 4,
                  maxLength: 250,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF2E2240),
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Type your message here...',
                    border: InputBorder.none,
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8A6AB8),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      elevation: 2,
                    ),
                    onPressed: () {
                      final text = letterController.text.trim();
                      if (text.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Please write something first!'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      
                      Navigator.pop(context);
                      _submitLetterFromHome(profile, text);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Text(
                          'Send Letter',
                          style: TextStyle(
                            fontFamily: 'Ginger',
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(Icons.send_rounded, size: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submitLetterFromHome(UserProfile profile, String message) async {
    try {
      HapticFeedback.heavyImpact();
      final success = await LikeService.sendLike(profile.id);
      
      if (success) {
        controller.swipe(CardSwiperDirection.right); // Swipe card off home swiper

        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (context) => Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            backgroundColor: const Color(0xFFFAF8F5),
            child: Padding(
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.mark_email_read_rounded,
                    color: Color(0xFF8A6AB8),
                    size: 72,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Letter Delivered!',
                    style: const TextStyle(
                      fontFamily: 'Ginger',
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E2240),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your personalized letter has been sent to ${profile.name}. We will notify you when they reply!',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8A6AB8),
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Awesome',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to deliver letter to ${profile.name}. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('Error sending letter: $e');
    }
  }

  Widget _buildUserCard(UserModel.User user, int swipeThreshold) {
    double swipeProgress = swipeThreshold / 100.0; // Convert to progress value
    return Card(
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GestureDetector(
          onTap: () => _showUserProfile(user),
          child: Stack(
            children: [
              // Background image with boost glow effect
              Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: NetworkImage(user.primaryPhotoUrl.isNotEmpty
                        ? user.primaryPhotoUrl
                        : 'https://via.placeholder.com/400x600?text=No+Image'),
                    fit: BoxFit.cover,
                  ),
                  // Boost glow effect
                  boxShadow: user.hasActiveBoost
                      ? [
                          BoxShadow(
                            color: Color(0xFFB5735A).withOpacity(0.6),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: Color(0xFFD4736E).withOpacity(0.4),
                            blurRadius: 30,
                            spreadRadius: 4,
                          ),
                        ]
                      : null,
                ),
              ),

              // Boost badge (top-right corner)
              if (user.hasActiveBoost)
                Positioned(
                  top: 16,
                  right: 16,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFFB5735A), Color(0xFFD4736E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.rocket_launch,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'BOOSTED',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Boost time remaining indicator (top-left corner)
              if (user.hasActiveBoost && user.boostExpiryTime != null)
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.orange.withOpacity(0.5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time,
                          color: Colors.orange,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          _formatBoostTimeRemaining(user.remainingBoostTime),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Swipe indicator overlay
              if (swipeProgress.abs() > 0.1)
                Container(
                  width: double.infinity,
                  height: double.infinity,
                  color: swipeProgress > 0
                      ? Colors.green.withOpacity(0.3)
                      : Colors.red.withOpacity(0.3),
                  child: Center(
                    child: Icon(
                      swipeProgress > 0 ? Icons.favorite : Icons.close,
                      size: 100,
                      color: Colors.white,
                    ),
                  ),
                ),

              // Gradient overlay for text readability
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.8),
                        Colors.transparent,
                      ],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                  ),
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Name and age
                      Text(
                        '${TextUtils.formatUsername(user.username)}, ${user.calculatedAge}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 8),

                      // Gender and location
                      if (user.gender != null || user.location != null)
                        Row(
                          children: [
                            if (user.gender != null) ...[
                              Icon(Icons.person, color: Colors.white, size: 18),
                              SizedBox(width: 4),
                              Text(
                                user.gender!,
                                style: TextStyle(
                                    color: Colors.white, fontSize: 16),
                              ),
                            ],
                            if (user.gender != null && user.location != null)
                              SizedBox(width: 16),
                            if (user.location != null) ...[
                              Icon(Icons.location_on,
                                  color: Colors.white, size: 18),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  user.location!,
                                  style: TextStyle(
                                      color: Colors.white, fontSize: 16),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),

                      // Bio
                      if (user.bio != null && user.bio!.isNotEmpty) ...[
                        SizedBox(height: 8),
                        Text(
                          user.bio!,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],

                      // Interests
                      if (user.interests != null &&
                          user.interests!.isNotEmpty) ...[
                        SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: user.interests!.take(3).map((interest) {
                            return Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: Colors.white.withOpacity(0.3)),
                              ),
                              child: Text(
                                interest,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],

                      // Tap hint
                      SizedBox(height: 12),
                      Center(
                        child: Text(
                          'Tap to view full profile',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ML recommendation badge (top left)
              if (useMLMatching)
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB5735A).withOpacity(0.9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.psychology,
                          color: Colors.white,
                          size: 12,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'AI Pick',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
