import 'package:flutter/material.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:lottie/lottie.dart';
import 'package:patra_initial/pages/services/chat.dart';
import '../models/user.dart' as UserModel;
import '../services/discovery_service.dart';
import '../services/like_service.dart';
import '../pages/profile_modal.dart';
import '../utils/text_utils.dart';

class HomePage extends StatefulWidget {
  const HomePage({Key? key}) : super(key: key);

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // The ML recommendation service isn't deployed yet (see PROJECT_STATUS.md),
  // so the feed comes straight from Firestore.
  final DiscoveryService _discoveryService = DiscoveryService();
  List<UserModel.User> users = [];
  bool isLoading = true;
  bool isLoadingMore = false;
  String? error;
  int _deckVersion = 0; // Forces a fresh CardSwiper for each new batch
  final CardSwiperController controller = CardSwiperController();

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({bool reset = true}) async {
    if (reset) _discoveryService.reset();
    setState(() {
      if (reset) isLoading = true;
      isLoadingMore = !reset;
      error = null;
    });

    try {
      final usersData = await _discoveryService.nextBatch(count: 20);
      if (!mounted) return;
      setState(() {
        users = usersData.map((data) => UserModel.User.fromMap(data)).toList();
        _deckVersion++;
        isLoading = false;
        isLoadingMore = false;
      });
    } catch (e) {
      print('❌ Failed to load users: $e');
      if (!mounted) return;
      setState(() {
        error = 'Could not load profiles. Check your connection and try again.';
        isLoading = false;
        isLoadingMore = false;
      });
    }
  }

  bool _onSwipe(
    int previousIndex,
    int? currentIndex,
    CardSwiperDirection direction,
  ) {
    _handleSwipeAction(previousIndex, direction);
    return true;
  }

  Future<void> _handleSwipeAction(
      int index, CardSwiperDirection direction) async {
    if (index < 0 || index >= users.length) return;

    final swipedUser = users[index];
    final bool isLike = direction == CardSwiperDirection.right;
    final bool isSuperLike = direction == CardSwiperDirection.top;
    final bool isDislike = direction == CardSwiperDirection.left;
    _discoveryService.markSeen(swipedUser.uid);

    bool success = false;
    if (isSuperLike) {
      success = await LikeService.sendSuperLike(swipedUser.uid);
    } else if (isLike) {
      success = await LikeService.sendLike(swipedUser.uid);
    } else if (isDislike) {
      success = await LikeService.sendDislike(swipedUser.uid);
    }

    if (!mounted) return;
    final name = TextUtils.formatUsername(swipedUser.username);
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save your swipe on $name. Try again later.'),
          backgroundColor: Colors.red,
        ),
      );
    } else if (isLike || isSuperLike) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You ${isSuperLike ? 'super liked' : 'liked'} $name!'),
          duration: const Duration(seconds: 1),
          backgroundColor: isSuperLike ? Colors.blue : Colors.green,
        ),
      );
    }
  }

  void _onDeckEnd() {
    if (_discoveryService.hasMore) {
      _loadUsers(reset: false);
    } else if (mounted) {
      setState(() => users = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 255, 254, 254),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 80, // Increased height for more space
        flexibleSpace: SafeArea(
          child: Container(
            padding: EdgeInsets.only(top: 16), // Safe area padding
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Empty left side for spacing
                SizedBox(width: 48),
                // Center content (logo + title)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      child: Image.asset(
                        'assets/Patra_logo.png',
                        width: 28,
                        height: 28,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          print('Error loading Patra logo: $error');
                          return Icon(Icons.favorite,
                              size: 28, color: Colors.red);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Patra',
                      style: TextStyle(
                        fontFamily: 'Ginger',
                        color: const Color.fromARGB(255, 13, 13, 13),
                        fontWeight: FontWeight.bold,
                        fontSize: 28,
                      ),
                    ),
                  ],
                ),
                // Right side (chat icon)
                Container(
                  margin: EdgeInsets.only(right: 8),
                  child: IconButton(
                    icon: Container(
                      width: 24,
                      height: 24,
                      child: Image.asset(
                        'assets/chat_icon.png',
                        width: 24,
                        height: 24,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          print('Error loading chat icon: $error');
                          return Icon(
                            Icons.chat_bubble,
                            size: 24,
                            color: Color.fromARGB(255, 134, 166, 226),
                          );
                        },
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => Chat()),
                      );
                    },
                  ),
                ),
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
    if (isLoading || isLoadingMore) {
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
                color: Colors.pink.shade700,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '✨ Discovering your perfect matches', // ML SERVICE DISABLED
              style: TextStyle(
                color: Colors.pink.shade400,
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
                backgroundColor: Colors.pink.shade700,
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
              'You\'re all caught up',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            SizedBox(height: 8),
            Text(
              'Check back later for new people on campus.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadUsers,
              child: Text('Refresh'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pink.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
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
                  key: ValueKey(_deckVersion),
                  controller: controller,
                  cardsCount: users.length,
                  numberOfCardsDisplayed: users.length < 3 ? users.length : 3,
                  onSwipe: _onSwipe,
                  onEnd: _onDeckEnd,
                  cardBuilder:
                      (context, index, horizontalThreshold, verticalThreshold) {
                    return _buildUserCard(users[index], horizontalThreshold);
                  },
                  isLoop: false,
                  // left = pass, right = like, up = super like
                  allowedSwipeDirection: const AllowedSwipeDirection.only(
                    left: true,
                    right: true,
                    up: true,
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ProfileModal(user: user),
    );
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
              // Background image
              Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: user.primaryPhotoUrl.isNotEmpty
                        ? NetworkImage(user.primaryPhotoUrl)
                        : const AssetImage('assets/Patra_logo.png')
                            as ImageProvider,
                    fit: user.primaryPhotoUrl.isNotEmpty
                        ? BoxFit.cover
                        : BoxFit.contain,
                    onError: (_, __) {},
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

              if (_discoveryService.isBoosted(user.uid))
                Positioned(
                  top: 16,
                  left: 16,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFB300),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, size: 16, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          'Boosted',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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
                        user.ageLabel.isNotEmpty
                            ? '${TextUtils.formatUsername(user.username)}, ${user.ageLabel}'
                            : TextUtils.formatUsername(user.username),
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
            ],
          ),
        ),
      ),
    );
  }
}
