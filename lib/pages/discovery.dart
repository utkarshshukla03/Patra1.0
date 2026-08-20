import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/story_map.dart';
import '../widgets/snapchat_world_map.dart';
import '../widgets/story_viewer.dart';
import '../services/story_service.dart';
import '../services/user_discovery_service.dart';
import '../services/like_service.dart';
import 'subscription_page.dart';
import 'profile_detail_page.dart';

// User Profile models for discovery
class UserProfile {
  final String id;
  final String name;
  final int age;
  final String? bio;
  final List<String> photoUrls;
  final bool isTopVisibility;
  final int likeCount;
  final DateTime lastActive;
  final String? location;
  final List<String> interests;
  final String? gender;
  final List<String> orientation;
  // Boost-related fields
  final bool isBoosted;
  final DateTime? boostExpiryTime;
  final int? boostTimeRemaining; // in minutes
  final List<Map<String, String>> prompts;

  UserProfile({
    required this.id,
    required this.name,
    required this.age,
    this.bio,
    this.photoUrls = const [],
    this.isTopVisibility = false,
    this.likeCount = 0,
    required this.lastActive,
    this.location,
    this.interests = const [],
    this.gender,
    this.orientation = const [],
    this.isBoosted = false,
    this.boostExpiryTime,
    this.boostTimeRemaining,
    this.prompts = const [],
  });

  // Helper getters
  String get primaryPhotoUrl {
    if (photoUrls.isNotEmpty) {
      return photoUrls.first;
    }
    return 'https://via.placeholder.com/400x600?text=No+Image';
  }

  int get calculatedAge => age;
}

class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({super.key});

  @override
  State<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends State<DiscoveryPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin<DiscoveryPage> {
  late AnimationController _mapController;
  late Animation<double> _mapAnimation;
  late PageController _pageController;

  List<HeatPoint> _heatPoints = [];
  bool _isLoading = true;
  int _currentPageIndex = 0; // 0 = Top Profiles, 1 = Map

  // Sample data for top profiles
  List<UserProfile> _topProfiles = [];
  List<UserProfile> _popularProfiles = [];
  List<UserProfile> _standoutProfiles = [];

  // Custom Hinge Prompts for gorgeous card display
  final List<Map<String, String>> _hingePrompts = [
    {
      'question': 'I won\'t shut up about',
      'answer': 'How movies are the best thing to exist'
    },
    {
      'question': 'Most spontaneous thing I\'ve done',
      'answer': 'Booking a flight to Goa 2 hours before departure'
    },
    {
      'question': 'First round is on me if',
      'answer': 'You can beat me in Mario Kart or chess'
    },
    {
      'question': 'The secret to getting on my good side',
      'answer': 'Bringing me hot chocolate during late-night study sessions'
    },
    {
      'question': 'A life goal of mine',
      'answer': 'To pet every single street dog in Patiala'
    },
    {
      'question': 'Simple things I love',
      'answer': 'Late night drives around campus and roadside tea'
    },
    {
      'question': 'We\'ll get along if',
      'answer': 'You think pineapple belongs on pizza too'
    },
    {
      'question': 'Dating me is like',
      'answer': 'Finding an extra French fry at the bottom of the bag'
    },
    {
      'question': 'My absolute happiest moment',
      'answer': 'Watching the sunset from the roof of the hostel'
    },
    {
      'question': 'Best advice I can give',
      'answer': 'Never buy a textbook before the first week of class'
    },
  ];

  // Real premium Unsplash portrait photos of students for standouts card display
  final List<String> _fallbackPhotos = [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?q=80&w=500',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?q=80&w=500',
    'https://images.unsplash.com/photo-1517841905240-472988babdf9?q=80&w=500',
    'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?q=80&w=500',
    'https://images.unsplash.com/photo-1494790108377-be9c29b29330?q=80&w=500',
    'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?q=80&w=500',
    'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?q=80&w=500',
    'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?q=80&w=500',
    'https://images.unsplash.com/photo-1529626455594-4ff0802cfb7e?q=80&w=500',
    'https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?q=80&w=500',
  ];

  @override
  void initState() {
    super.initState();

    _mapController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _mapAnimation = CurvedAnimation(
      parent: _mapController,
      curve: Curves.easeOutCubic,
    );

    _pageController = PageController();
    _loadTopProfiles();
    _loadMapData();
  }

  Future<void> _loadTopProfiles() async {
    setState(() => _isLoading = true);

    try {
      print('🔄 Loading top visibility and popular profiles from database...');

      // Fetch real data from Firebase in parallel to avoid sequential blocking
      final results = await Future.wait([
        UserDiscoveryService.getTopVisibilityProfiles(limit: 8),
        UserDiscoveryService.getPopularProfiles(limit: 15),
      ]);
      final topVisibilityData = results[0];
      final popularProfilesData = results[1];

      // If both queries return empty, try fallback method
      if (topVisibilityData.isEmpty && popularProfilesData.isEmpty) {
        print('⚠️ Primary queries returned empty, trying fallback...');
        final fallbackData =
            await UserDiscoveryService.getAnyAvailableUsers(limit: 20);

        if (fallbackData.isNotEmpty) {
          // Split fallback data between top and popular profiles
          _topProfiles = fallbackData
              .take(8)
              .map((userData) => _convertToUserProfile(userData, {}))
              .toList();
          _popularProfiles = fallbackData
              .skip(8)
              .take(15)
              .map((userData) => _convertToUserProfile(userData, {}))
              .toList();
          print(
              '✅ Using fallback data: ${_topProfiles.length} top + ${_popularProfiles.length} popular profiles');
        } else {
          print('⚠️ Even fallback returned empty, using sample data');
          _loadSampleData();
        }
      } else {
        // Get like counts for all users
        final allUserIds = [
          ...topVisibilityData.map((user) => user['uid'] as String),
          ...popularProfilesData.map((user) => user['uid'] as String),
        ];

        final likeCounts =
            await UserDiscoveryService.getBatchLikeCounts(allUserIds);

        // Convert to UserProfile objects
        _topProfiles = topVisibilityData
            .map((userData) => _convertToUserProfile(userData, likeCounts))
            .toList();
        _popularProfiles = popularProfilesData
            .map((userData) => _convertToUserProfile(userData, likeCounts))
            .toList();

        print(
            '✅ Loaded ${_topProfiles.length} top profiles and ${_popularProfiles.length} popular profiles');
      }

      // If still empty, ensure we have some sample data
      if (_topProfiles.isEmpty && _popularProfiles.isEmpty) {
        print('📋 All methods failed, loading sample data as final fallback');
        _loadSampleData();
      } else {
        // Compile a single unified list of unique profiles
        final Map<String, UserProfile> uniqueMap = {};
        for (final p in [..._topProfiles, ..._popularProfiles]) {
          uniqueMap[p.id] = p;
        }
        _standoutProfiles = uniqueMap.values.toList();

        // If less than 10, fill with high quality fallback profiles
        if (_standoutProfiles.length < 10) {
          final List<String> mockNames = [
            'Khushi', 'Kabir', 'Ananya', 'Aarav', 'Diya',
            'Rohan', 'Isha', 'Dev', 'Meera', 'Aaryan'
          ];
          for (int i = _standoutProfiles.length; i < 10; i++) {
            _standoutProfiles.add(
              UserProfile(
                id: 'mock_standout_$i',
                name: mockNames[i],
                age: 20 + (i % 3),
                bio: _hingePrompts[i]['answer'],
                photoUrls: [_fallbackPhotos[i]],
                likeCount: 150 + i * 20,
                lastActive: DateTime.now().subtract(Duration(minutes: i * 7)),
              ),
            );
          }
        }

        // Limit to exactly 10
        if (_standoutProfiles.length > 10) {
          _standoutProfiles = _standoutProfiles.sublist(0, 10);
        }
      }

      // Update last active status for current user
      UserDiscoveryService.updateLastActive();
    } catch (e) {
      print('❌ Error loading profiles: $e');
      // Load fallback sample data in case of error
      _loadSampleData();
    }

    setState(() => _isLoading = false);
  }

  UserProfile _convertToUserProfile(
      Map<String, dynamic> userData, Map<String, int> likeCounts) {
    final userId = userData['uid'] as String;
    final likeCount = likeCounts[userId] ?? userData['likeCount'] ?? 0;

    DateTime lastActive = DateTime.now();
    if (userData['lastActive'] != null) {
      if (userData['lastActive'] is Timestamp) {
        lastActive = (userData['lastActive'] as Timestamp).toDate();
      } else if (userData['lastActive'] is DateTime) {
        lastActive = userData['lastActive'];
      }
    }

    // Check if user has active boost
    final isBoostActive = userData['isBoostActive'] == true;
    final boostExpiryTime = userData['boostExpiryTime'] as Timestamp?;
    final isBoosted = isBoostActive &&
        boostExpiryTime != null &&
        boostExpiryTime.toDate().isAfter(DateTime.now());

    final List<Map<String, String>> promptsList = [];
    if (userData['prompts'] != null && userData['prompts'] is List) {
      for (var p in userData['prompts']) {
        if (p is Map) {
          promptsList.add({
            'question': p['question']?.toString() ?? '',
            'answer': p['answer']?.toString() ?? '',
          });
        }
      }
    }

    final List<String> orientationList = [];
    if (userData['orientation'] != null) {
      if (userData['orientation'] is List) {
        orientationList.addAll(List<String>.from(userData['orientation']));
      } else if (userData['orientation'] is String && (userData['orientation'] as String).isNotEmpty) {
        orientationList.add(userData['orientation'] as String);
      }
    }

    return UserProfile(
      id: userId,
      name: userData['name'] ?? userData['username'] ?? 'Unknown',
      age: userData['age'] ?? 20,
      bio: userData['bio'] ?? '',
      photoUrls: List<String>.from(userData['photoUrls'] ?? []),
      isTopVisibility: userData['isTopVisibility'] ?? false,
      likeCount: likeCount,
      lastActive: lastActive,
      location: userData['location'] ?? 'Thapar University',
      interests: List<String>.from(userData['interests'] ?? []),
      gender: userData['gender'],
      orientation: orientationList,
      // Boost-related fields
      isBoosted: isBoosted,
      boostExpiryTime: boostExpiryTime?.toDate(),
      boostTimeRemaining: isBoosted
          ? boostExpiryTime.toDate().difference(DateTime.now()).inMinutes
          : null,
      prompts: promptsList,
    );
  }

  void _loadSampleData() {
    // Fallback sample data in case of database errors
    _topProfiles = [
      UserProfile(
        id: 'sample1',
        name: 'Priya Sharma',
        age: 20,
        bio:
            'Computer Science • Photography enthusiast • Love exploring new places',
        photoUrls: [],
        isTopVisibility: true,
        likeCount: 250,
        lastActive: DateTime.now().subtract(Duration(minutes: 5)),
        location: 'Thapar University',
        interests: ['Photography', 'Coding', 'Music'],
      ),
      UserProfile(
        id: 'sample2',
        name: 'Arjun Singh',
        age: 21,
        bio: 'Mechanical Engineering • Fitness enthusiast • Adventure seeker',
        photoUrls: [],
        isTopVisibility: true,
        likeCount: 320,
        lastActive: DateTime.now().subtract(Duration(minutes: 10)),
        location: 'Thapar University',
        interests: ['Fitness', 'Travel', 'Sports'],
      ),
    ];

    _popularProfiles = [
      UserProfile(
        id: 'sample3',
        name: 'Sakshi Patel',
        age: 20,
        bio: 'Chemical Engineering • Dancer • Love making new friends',
        photoUrls: [],
        likeCount: 195,
        lastActive: DateTime.now().subtract(Duration(minutes: 45)),
        location: 'Thapar University',
        interests: ['Dance', 'Chemistry', 'Friends'],
      ),
      UserProfile(
        id: 'sample4',
        name: 'Vikram Kumar',
        age: 21,
        bio: 'Electrical Engineering • Gamer • Cricket lover',
        photoUrls: [],
        likeCount: 155,
        lastActive: DateTime.now().subtract(Duration(hours: 2)),
        location: 'Thapar University',
        interests: ['Gaming', 'Cricket', 'Technology'],
      ),
    ];

    // Compile 10 premium standouts
    _standoutProfiles = [];
    final List<String> mockNames = [
      'Khushi', 'Kabir', 'Ananya', 'Aarav', 'Diya',
      'Rohan', 'Isha', 'Dev', 'Meera', 'Aaryan'
    ];
    for (int i = 0; i < 10; i++) {
      _standoutProfiles.add(
        UserProfile(
          id: 'mock_standout_$i',
          name: mockNames[i],
          age: 20 + (i % 3),
          bio: _hingePrompts[i]['answer'],
          photoUrls: [_fallbackPhotos[i]],
          likeCount: 150 + i * 20,
          lastActive: DateTime.now().subtract(Duration(minutes: i * 7)),
        ),
      );
    }

    print('📋 Loaded fallback sample data');
  }

  void _loadMapData() async {
    try {
      // Listen to real-time stories from StoryService
      StoryService.getStoriesForMap().listen((stories) {
        if (mounted) {
          // Convert stories to HeatPoints for map display
          final heatPoints = stories
              .map((story) => HeatPoint(
                    location: LocationPoint(
                      latitude: story.location.latitude,
                      longitude: story.location.longitude,
                      locationName: story.location.locationName,
                    ),
                    storyCount: 1,
                    stories: [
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
                      ),
                    ],
                  ))
              .toList();

          setState(() {
            _heatPoints = heatPoints;
            _isLoading = false;
          });

          // Start map animation after data is loaded
          if (_heatPoints.isNotEmpty) {
            _mapController.forward();
          }
        }
      });
    } catch (e) {
      print('Error loading map data: $e');
      if (mounted) {
        setState(() {
          _heatPoints = [];
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onHeatPointTapped(HeatPoint heatPoint) {
    HapticFeedback.mediumImpact();

    // Show story viewer with stories from this heat point
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => StoryViewer(
          stories: heatPoint.stories,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(0.0, 1.0);
          const end = Offset.zero;
          const curve = Curves.easeOutCubic;

          var tween = Tween(begin: begin, end: end).chain(
            CurveTween(curve: curve),
          );

          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: _buildTopProfilesPage(),
    );
  }

  Widget _buildTopProfilesPage() {
    return Container(
      color: const Color(0xFFFCFAF6), // Match warm premium cream background
      child: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadTopProfiles,
          color: const Color(0xFFB5735A), // Theme accent color
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16), // Premium optimal top padding (no top app bar overlapping)
                
                // Hinge Standouts Header Row
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Standouts',
                            style: TextStyle(
                              fontFamily: 'Ginger',
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.info_outline,
                            size: 18,
                            color: Colors.grey.shade600,
                          ),
                        ],
                      ),
                      
                      // Letters capsule
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3DCF0), // Soft lavender purple
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.mail_rounded, // Letter icon
                              color: Color(0xFF7D59B3),
                              size: 16,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Letters (1)',
                              style: TextStyle(
                                fontFamily: 'Ginger',
                                color: Color(0xFF533F72),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Standout Carousel / Horizontal Cards List
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.64, // Precise aspect ratio scaling
                  child: _isLoading
                      ? _buildLoadingStandouts()
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          // Exactly 11 items: 10 standout profiles + 1 Upgrade card at the end!
                          itemCount: 11,
                          itemBuilder: (context, index) {
                            if (index == 10) {
                              return _buildUpgradeCard();
                            }
                            
                            // Get standout profile
                            if (_standoutProfiles.isEmpty) {
                              return const SizedBox();
                            }
                            final profile = _standoutProfiles[index % _standoutProfiles.length];
                            return _buildStandoutProfileCard(profile, index);
                          },
                        ),
                ),
                
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingStandouts() {
    return ListView.builder(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: 3,
      itemBuilder: (context, index) {
        return Container(
          width: MediaQuery.of(context).size.width * 0.78,
          margin: const EdgeInsets.only(right: 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.grey.shade100),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.01),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Image placeholder skeleton
              Expanded(
                flex: 7,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.grey.shade300,
                      ),
                    ),
                  ),
                ),
              ),
              // Text placeholder skeleton
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 140,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 200,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStandoutProfileCard(UserProfile profile, int index) {
    // Get corresponding custom Hinge prompt and answer from index
    final prompt = _hingePrompts[index % _hingePrompts.length];
    final String promptQuestion = prompt['question']!;
    final String promptAnswer = prompt['answer']!;
    
    // Fallback if photoUrls is empty
    final String photoUrl = profile.photoUrls.isNotEmpty 
        ? profile.photoUrls.first 
        : _fallbackPhotos[index % _fallbackPhotos.length];

    return GestureDetector(
      onTap: () => _openProfileDetail(profile),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.84, // Standard card width
        margin: const EdgeInsets.only(right: 16, bottom: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Photo Background
              Container(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: NetworkImage(photoUrl),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              
              // Dark elegant gradient at bottom & top
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.3),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withOpacity(0.5),
                      ],
                      stops: const [0.0, 0.2, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
              
              // Profile Name & verified badge at top-left
              Positioned(
                top: 20,
                left: 20,
                right: 20,
                child: Row(
                  children: [
                    Text(
                      profile.name,
                      style: const TextStyle(
                        fontFamily: 'Ginger',
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Colors.black45,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Violet verified badge
                    Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF8A6AB8),
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(4),
                      child: const Icon(
                        Icons.check,
                        color: Colors.white,
                        size: 10,
                      ),
                    ),
                  ],
                ),
              ),
              
              // Custom Prompt Card overlaid at the bottom
              Positioned(
                bottom: 20,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.12),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        promptQuestion,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        promptAnswer,
                        style: const TextStyle(
                          fontFamily: 'Ginger',
                          fontSize: 16,
                          color: Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Floating Rose Button at bottom-right
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          GestureDetector(
                            onTap: () {
                              // Trigger Send Letter action
                              _sendLetterToUser(profile);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.mail_rounded, // Letter icon
                                color: Color(0xFF8A6AB8),
                                size: 22,
                              ),
                            ),
                          ),
                        ],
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

  Widget _buildUpgradeCard() {
    return Container(
      width: MediaQuery.of(context).size.width * 0.84,
      margin: const EdgeInsets.only(right: 20, bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Scenic blurred romantic background image
            Container(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: NetworkImage(
                    'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?q=80&w=600&auto=format&fit=crop'
                  ),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            
            // Dark luxury gradient overlay to guarantee readability of white text
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.5),
              ),
            ),
            
            // Content Card Inner Layout
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Next Refresh Capsule
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white30, width: 1.0),
                    ),
                    child: const Text(
                      'Next refresh in 4 hours',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  
                  // Text Block
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Want to see more Standouts?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Ginger',
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Each day, we highlight more people we think you\'ll be excited about.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.85),
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                  
                  // Upgrade Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        // Open subscription page!
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SubscriptionPage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        elevation: 4,
                        shadowColor: Colors.black.withOpacity(0.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text(
                        'Upgrade',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sendLetterToUser(UserProfile profile) {
    // Show a beautiful, elegant custom bottom sheet or SnackBar celebrating sending a letter!
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF533F72), // Elegant deep purple
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        margin: const EdgeInsets.all(16),
        content: Row(
          children: [
            const Icon(Icons.mail_rounded, color: Color(0xFFE3DCF0), size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Sent a Letter to ${profile.name}! 💝✉️',
                style: const TextStyle(
                  fontFamily: 'Ginger',
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopVisibilitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFB5735A).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.star, color: Color(0xFFB5735A), size: 20),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Top Profiles ⭐',
                      style: TextStyle(
                        fontFamily: 'Ginger',
                        color: Colors.black87,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Premium visibility members',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 15),
        Container(
          height: 280,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 20),
            itemCount: _topProfiles.length,
            itemBuilder: (context, index) {
              return _buildTopProfileCard(_topProfiles[index]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTopProfileCard(UserProfile profile) {
    return GestureDetector(
      onTap: () => _openProfileDetail(profile),
      child: Container(
        width: 200,
        margin: EdgeInsets.only(right: 16, bottom: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              // Background Image Placeholder
              Container(
                height: 280,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFD4C5B0),
                      Color(0xFFB5735A),
                    ],
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.person,
                    size: 80,
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
              ),

              // Boost Badge for Top Visibility Profiles
              Positioned(
                top: 12,
                right: 12,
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
                        color: Color(0xFFB5735A).withOpacity(0.5),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.rocket_launch, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'BOOSTED',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Online Status
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _isUserOnline(profile) ? Colors.green : Colors.grey,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),

              // Bottom Info
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.7),
                      ],
                    ),
                  ),
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${profile.name}, ${profile.age}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        profile.bio ?? '',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 12,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.favorite, color: Color(0xFFD4736E), size: 14),
                          SizedBox(width: 4),
                          Text(
                            '${profile.likeCount} likes',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 11,
                            ),
                          ),
                        ],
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

  Widget _buildPopularProfilesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFD4736E).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.trending_up, color: Color(0xFFD4736E), size: 20),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Popular This Week 🔥',
                      style: TextStyle(
                        fontFamily: 'Ginger',
                        color: Colors.black87,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Most liked profiles',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 15),
        Column(
          children: _popularProfiles
              .map((profile) => _buildPopularProfileCard(profile))
              .toList(),
        ),
      ],
    );
  }

  Widget _buildPopularProfileCard(UserProfile profile) {
    return GestureDetector(
      onTap: () => _openProfileDetail(profile),
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Profile Image
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFFD4736E), Color(0xFFB5735A)],
                ),
              ),
              child: Icon(
                Icons.person,
                color: Colors.white,
                size: 30,
              ),
            ),

            SizedBox(width: 16),

            // Profile Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${profile.name}, ${profile.age}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(width: 8),

                      // Boost indicator for popular profiles
                      if (profile.isBoosted == true)
                        Container(
                          padding:
                              EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFFB5735A),
                                Color(0xFFD4736E)
                              ],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.rocket_launch,
                                  color: Colors.white, size: 10),
                              SizedBox(width: 2),
                              Text(
                                'BOOST',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (profile.isBoosted != true && _isUserOnline(profile))
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    profile.bio ?? '',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.favorite, color: Color(0xFFD4736E), size: 14),
                      SizedBox(width: 4),
                      Text(
                        '${profile.likeCount} likes',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFFD4736E),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 16),
                      Icon(Icons.access_time, color: Colors.grey, size: 14),
                      SizedBox(width: 4),
                      Text(
                        _getLastActiveText(profile.lastActive),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Like button
            GestureDetector(
              onTap: () => _likeProfile(profile),
              child: Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFD4736E).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.favorite_border,
                  color: Color(0xFFD4736E),
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapPage() {
    return Stack(
      children: [
        // Snapchat-style world map
        if (!_isLoading)
          SnapchatWorldMap(
            heatPoints: _heatPoints,
            onHeatPointTapped: _onHeatPointTapped,
          ),

        // Loading state
        if (_isLoading) _buildLoadingState(),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1A1A1A),
            Color(0xFF2D2D2D),
            Color(0xFF1A1A1A),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Color(0xFFB5735A),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Icon(
                Icons.map,
                color: Colors.black,
                size: 30,
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Loading Story Map...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Discovering stories around Thapar',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
              ),
            ),
            SizedBox(height: 30),
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFB5735A)),
              strokeWidth: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopAppBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 10,
          bottom: 10,
          left: 20,
          right: 20,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            // Page title
            Expanded(
              child: Text(
                _currentPageIndex == 0 ? 'Discovery' : 'Patra Map',
                style: TextStyle(
                  fontFamily: 'Ginger',
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),

            // Toggle switch
            Container(
              padding: EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(25),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildToggleButton(
                    icon: Icons.people,
                    label: 'Profiles',
                    isActive: _currentPageIndex == 0,
                    onTap: () => _switchToPage(0),
                  ),
                  SizedBox(width: 4),
                  _buildToggleButton(
                    icon: Icons.map,
                    label: 'Map',
                    isActive: _currentPageIndex == 1,
                    onTap: () => _switchToPage(1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isActive ? Colors.black : Colors.white,
              size: 18,
            ),
            SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _switchToPage(int index) {
    HapticFeedback.lightImpact();
    _pageController.animateToPage(
      index,
      duration: Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildLeftSideNavigation() {
    return Positioned(
      top: 120, // Below the top app bar
      left: 20,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 15, vertical: 20),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 15,
              offset: Offset(2, 0),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildNavItem(Icons.explore, 'Explore', true),
            SizedBox(height: 20),
            _buildNavItem(Icons.group, 'Friends', false),
            SizedBox(height: 20),
            _buildNavItem(Icons.add_location, 'Add Story', false),
            SizedBox(height: 20),
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                _showMapModeOptions();
              },
              child: _buildNavItem(Icons.layers, 'Layers', false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, bool isActive) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        // Handle navigation
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isActive ? Colors.yellow : Colors.white70,
            size: 24,
          ),
          SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive ? Colors.yellow : Colors.white70,
              fontSize: 12,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  void _showMapModeOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Map Display Mode',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 20),
            _buildModeOption(
                'Heat Map', 'Show story density with colors', true),
            _buildModeOption('Pin Mode', 'Individual story pins', false),
            _buildModeOption('Satellite', 'Satellite view overlay', false),
          ],
        ),
      ),
    );
  }

  Widget _buildModeOption(String title, String subtitle, bool isSelected) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        HapticFeedback.lightImpact();
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 15),
        padding: EdgeInsets.all(15),
        decoration: BoxDecoration(
          color:
              isSelected ? Colors.yellow.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? Colors.yellow : Colors.white30,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: isSelected ? Colors.yellow : Colors.white70,
            ),
            SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper methods for profiles
  bool _isUserOnline(UserProfile profile) {
    final now = DateTime.now();
    final difference = now.difference(profile.lastActive);
    return difference.inMinutes < 15; // Online if active within last 15 minutes
  }

  String _getLastActiveText(DateTime lastActive) {
    final now = DateTime.now();
    final difference = now.difference(lastActive);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }

  void _openProfileDetail(UserProfile profile) {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileDetailPage(
          profile: profile,
          onLike: (p) => _likeProfile(p),
          onSendLetter: (p) => _sendLetter(p),
          onReject: (p) => _rejectProfile(p),
        ),
      ),
    );
  }

  void _sendLetter(UserProfile profile) {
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
                      _submitLetter(profile, text);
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

  void _submitLetter(UserProfile profile, String message) async {
    try {
      HapticFeedback.heavyImpact();
      // Call standard like service with message or handle special letter delivery
      final success = await LikeService.sendLike(profile.id); // Or matching logic
      
      if (success) {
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

  Future<void> _likeProfile(UserProfile profile) async {
    try {
      HapticFeedback.lightImpact();

      // Check if already swiped
      final hasBeenSwiped =
          await UserDiscoveryService.hasBeenSwipedBy(profile.id);
      if (hasBeenSwiped) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('You\'ve already interacted with ${profile.name}'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      // Send like
      final success = await LikeService.sendLike(profile.id);

      if (success) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.favorite, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('You liked ${profile.name}!'),
              ],
            ),
            backgroundColor: Color(0xFFD4736E),
            duration: Duration(seconds: 2),
          ),
        );

        // Refresh the profiles to get updated data
        await _loadTopProfiles();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to like ${profile.name}. Try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error liking profile: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Something went wrong. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _rejectProfile(UserProfile profile) async {
    try {
      HapticFeedback.lightImpact();
      final success = await LikeService.sendDislike(profile.id);
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Passed on ${profile.name}'),
            duration: const Duration(seconds: 1),
          ),
        );
        // Refresh profiles to reflect the pass
        await _loadTopProfiles();
      }
    } catch (e) {
      print('❌ Error rejecting profile: $e');
    }
  }

  void _showFilterOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Filter Profiles',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 20),
            ListTile(
              leading: Icon(Icons.star, color: Colors.amber),
              title: Text('Premium Only'),
              subtitle: Text('Show only premium users'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement premium filter
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Premium filter applied')),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.online_prediction, color: Colors.green),
              title: Text('Online Now'),
              subtitle: Text('Show only users active recently'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement online filter
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Online filter applied')),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.trending_up, color: Colors.pink),
              title: Text('Most Popular'),
              subtitle: Text('Sort by like count'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Implement popular sort
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Sorted by popularity')),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.refresh, color: Colors.blue),
              title: Text('Reset Filters'),
              subtitle: Text('Show all profiles'),
              onTap: () {
                Navigator.pop(context);
                _loadTopProfiles();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Filters reset')),
                );
              },
            ),
            SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
