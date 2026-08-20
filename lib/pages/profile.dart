import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../models/user.dart' as UserModel;
import '../models/story.dart';
import '../resources/auth_method.dart';
import '../services/cloudinary_service.dart';
import '../services/story_service.dart';
import '../pages/story_viewer_page.dart';
import '../pages/story_carousel_viewer.dart';
import '../pages/settings_page.dart';
import '../pages/story_camera_page.dart';
import '../pages/services/share.dart';
import '../utils/text_utils.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  UserModel.User? currentUser;
  bool isEditing = false;
  bool _isUploading = false;

  // Text controllers for editing
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();

  // Prompts-related editing variables
  final List<String> _selectedPrompts = [
    'I won\'t shut up about...',
    'First round is on me if...',
    'A life goal of mine is...',
  ];
  final List<TextEditingController> _promptAnswerControllers = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final List<String> _promptQuestions = [
    'I won\'t shut up about...',
    'First round is on me if...',
    'A life goal of mine is...',
    'We\'ll get along if...',
    'Simple things I love...',
    'Dating me is like...',
    'My absolute happiest moment...',
    'Most spontaneous thing I\'ve done...',
    'The secret to getting on my good side...',
    'I get geeky about...',
  ];

  // Image data for photo editing
  List<dynamic> imageData = List.filled(6, null);

  // Selection data for editing
  List<String> selectedInterests = [];
  List<String> selectedOrientations = [];
  String? selectedGender;

  // Story-related variables
  List<Story> userStories = [];

  final List<String> availableInterests = [
    'Photography',
    'Travel',
    'Music',
    'Movies',
    'Sports',
    'Reading',
    'Gaming',
    'Cooking',
    'Dancing',
    'Art',
    'Fitness',
    'Technology',
    'Fashion',
    'Food',
    'Nature',
    'Pets',
    'Coffee',
    'Books',
    'Hiking',
    'Swimming',
  ];

  final List<String> availableOrientations = [
    'Relationship',
    'Friendship',
    'Networking',
    'Dating',
    'Activity Partner',
  ];

  final List<String> genderOptions = [
    'Male',
    'Female',
    'Non-binary',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadUserStories();
  }

  @override
  void dispose() {
    _bioController.dispose();
    _locationController.dispose();
    _ageController.dispose();
    for (var controller in _promptAnswerControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final userProfile = await AuthMethods().getUserProfile();
      if (mounted && userProfile != null) {
        setState(() {
          currentUser = UserModel.User(
            uid: userProfile['uid'] ?? '',
            username: userProfile['username'] ?? '',
            email: userProfile['email'] ?? '',
            photoUrl: userProfile['photoUrls']?.isNotEmpty == true
                ? userProfile['photoUrls'][0]
                : '',
            bio: userProfile['bio'],
            photoUrls: List<String>.from(userProfile['photoUrls'] ?? []),
            interests: List<String>.from(userProfile['interests'] ?? []),
            orientation: List<String>.from(userProfile['orientation'] ?? []),
            age: userProfile['age'],
            gender: userProfile['gender'],
            location: userProfile['location'],
            prompts: userProfile['prompts'] != null
                ? (userProfile['prompts'] as List).map((item) {
                    final map = item as Map;
                    return {
                      'question': map['question']?.toString() ?? '',
                      'answer': map['answer']?.toString() ?? '',
                    };
                  }).toList()
                : null,
          );
          if (currentUser != null) {
            _bioController.text = currentUser!.bio ?? '';
            _locationController.text = currentUser!.location ?? '';
            _ageController.text =
                currentUser!.age != null ? currentUser!.age.toString() : '';
            selectedInterests = List.from(currentUser!.interests ?? []);
            selectedOrientations = List.from(currentUser!.orientation ?? []);
            selectedGender = currentUser!.gender;

            // Load existing prompts
            if (currentUser!.prompts != null && currentUser!.prompts!.isNotEmpty) {
              for (int i = 0; i < currentUser!.prompts!.length && i < 3; i++) {
                _selectedPrompts[i] = currentUser!.prompts![i]['question'] ?? _selectedPrompts[i];
                _promptAnswerControllers[i].text = currentUser!.prompts![i]['answer'] ?? '';
              }
            }

            // Load existing photos
            if (currentUser!.photoUrls != null) {
              for (int i = 0;
                  i < currentUser!.photoUrls!.length && i < 6;
                  i++) {
                imageData[i] = currentUser!.photoUrls![i];
              }
            }
          }
        });
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  Future<void> _loadUserStories() async {
    if (!mounted) return;

    try {
      final currentAuthUser = auth.FirebaseAuth.instance.currentUser;
      if (currentAuthUser != null) {
        StoryService.getStoriesByUser(currentAuthUser.uid).listen((stories) {
          if (mounted) {
            setState(() {
              userStories = stories;
            });
          }
        });
      }
    } catch (e) {
      print('Error loading user stories: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFCFAF6), // Classic Premium Cream
      body: SafeArea(
        child: currentUser == null
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _buildHeader(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                          16, 16, 16, 100), // Extra bottom padding for navbar
                      child: Column(
                        children: [
                          _buildProfileHeader(),
                          const SizedBox(height: 24),
                          _buildProfileContent(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 60, // Clean standard header height
      decoration: const BoxDecoration(
        color: Color(0xFFFCFAF6), // Match warm cream background
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5DFD5), width: 0.5),
        ),
      ),
      child: Stack(
        children: [
          // Perfectly centered title
          Center(
            child: Text(
              isEditing ? 'Edit Profile' : 'Profile',
              style: const TextStyle(
                fontFamily: 'Ginger',
                fontSize: 24, // Consistent premium font size
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          
          // Trailing action button (Cancel or Settings)
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: isEditing
                  ? TextButton(
                      onPressed: () {
                        setState(() {
                          isEditing = false;
                        });
                      },
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    )
                  : IconButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SettingsPage(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.menu, color: Colors.black87),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE5DFD5), // Subtle border
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04), // Softer premium shadow
            spreadRadius: 0,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Avatar with Instagram-like story ring
          GestureDetector(
            onTap: () {
              if (userStories.isNotEmpty) {
                _openStoryViewer();
              } else {
                // Open camera directly if no stories (Instagram behavior)
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const StoryCameraPage(),
                  ),
                );
              }
            },
            child: Stack(
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.transparent,
                      width: 0,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: userStories.isNotEmpty
                          ? const LinearGradient(
                              colors: [
                                Color(0xFFE91E63),
                                Color(0xFFFF5722),
                                Color(0xFFFF9800),
                                Color(0xFFFFC107),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      border: userStories.isEmpty
                          ? Border.all(color: Colors.grey[300]!, width: 3)
                          : null,
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                      padding: const EdgeInsets.all(3),
                      child: ClipOval(
                        child: (currentUser?.photoUrls?.isNotEmpty == true &&
                                currentUser!.photoUrls!.first.isNotEmpty &&
                                currentUser!.photoUrls!.first.startsWith('http'))
                            ? Image.network(
                                currentUser!.photoUrls!.first,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[200],
                                    child: const Icon(
                                      Icons.person,
                                      size: 60,
                                      color: Colors.grey,
                                    ),
                                  );
                                },
                              )
                            : Container(
                                color: Colors.grey[200],
                                child: const Icon(
                                  Icons.person,
                                  size: 60,
                                  color: Colors.grey,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                // Add story button (Instagram style)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () {
                      // Open camera directly (Instagram behavior)
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const StoryCameraPage(),
                        ),
                      );
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB5735A), // Classic Terracotta instead of Facebook Blue
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: const Icon(
                        Icons.add,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // User info
          Text(
            TextUtils.formatUsername(currentUser?.username),
            style: const TextStyle(
              fontFamily: 'Ginger',
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A1A1A), // Charcoal
            ),
          ),

          const SizedBox(height: 20),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    setState(() {
                      isEditing = true;
                    });
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: Color(0xFF1A1A1A)), // Charcoal Border
                    backgroundColor: const Color(0xFF1A1A1A), // Premium Charcoal Background
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12), // Matching the premium 12px card border radius
                    ),
                  ),
                  child: const Text(
                    'Edit Profile',
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const ShareProfile(),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: Colors.grey[400]!),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Share Profile',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileContent() {
    if (isEditing) {
      return _buildEditingInterface();
    } else {
      return _buildViewingInterface();
    }
  }

  Widget _buildEditingInterface() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Photos editing section
        _buildPhotosEditSection(),
        const SizedBox(height: 24),

        // Bio Section
        _buildEditSection(
          'About Me',
          TextField(
            controller: _bioController,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Tell others about yourself...',
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // My Prompts Section
        _buildEditSection(
          'My Prompts',
          _buildEditPromptsSection(),
        ),
        const SizedBox(height: 24),

        // Interests Section
        _buildEditSection(
          'My Interests',
          _buildInterestsSelector(),
        ),
        const SizedBox(height: 24),

        // Looking For Section
        _buildEditSection(
          'Looking For',
          _buildOrientationsSelector(),
        ),
        const SizedBox(height: 24),

        // Location Section
        _buildEditSection(
          'Location',
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(
              hintText: 'Enter your location...',
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Age Section
        _buildEditSection(
          'Age',
          TextField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              hintText: 'Enter your age...',
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Gender Section
        _buildEditSection(
          'Gender',
          _buildGenderSelector(),
        ),
        const SizedBox(height: 32),

        // Save button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _updateProfile,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB5735A), // Terracotta Theme Accent
              padding: const EdgeInsets.symmetric(vertical: 16),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Save Changes',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 40), // Extra space for navbar
      ],
    );
  }

  Widget _buildViewingInterface() {
    final photos = currentUser?.photoUrls ?? [];
    int photoIndex = 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Photo 1 (Cover Photo - ALWAYS at the top in standard dating apps)
        if (photos.length > photoIndex) ...[
          _buildPhotoSection(photos[photoIndex++]),
          const SizedBox(height: 24),
        ],

        // About Me Section (Bio directly underneath main photo)
        if (currentUser?.bio?.isNotEmpty == true) ...[
          _buildSectionWithTitle(
            'About Me',
            _buildBioSection(),
            Icons.person_outline,
          ),
          const SizedBox(height: 24),
        ],

        // Photo 2
        if (photos.length > photoIndex) ...[
          _buildPhotoSection(photos[photoIndex++]),
          const SizedBox(height: 24),
        ],

        // Prompt Card 1
        if (currentUser?.prompts != null && currentUser!.prompts!.isNotEmpty) ...[
          _buildPromptCard(currentUser!.prompts![0], const Color(0xFFF0EAE1)),
          const SizedBox(height: 24),
        ],

        // My Interests Section
        if (currentUser?.interests?.isNotEmpty == true) ...[
          _buildSectionWithTitle(
            'My Interests',
            _buildInterestsDisplay(),
            Icons.favorite_outline,
          ),
          const SizedBox(height: 24),
        ],

        // Photo 3
        if (photos.length > photoIndex) ...[
          _buildPhotoSection(photos[photoIndex++]),
          const SizedBox(height: 24),
        ],

        // Prompt Card 2
        if (currentUser?.prompts != null && currentUser!.prompts!.length > 1) ...[
          _buildPromptCard(currentUser!.prompts![1], const Color(0xFFE3DCF0)),
          const SizedBox(height: 24),
        ],

        // Looking For Section
        if (currentUser?.orientation?.isNotEmpty == true) ...[
          _buildSectionWithTitle(
            'Looking For',
            _buildLookingForDisplay(),
            Icons.search,
          ),
          const SizedBox(height: 24),
        ],

        // Photo 4
        if (photos.length > photoIndex) ...[
          _buildPhotoSection(photos[photoIndex++]),
          const SizedBox(height: 24),
        ],

        // Prompt Card 3
        if (currentUser?.prompts != null && currentUser!.prompts!.length > 2) ...[
          _buildPromptCard(currentUser!.prompts![2], const Color(0xFFE8F1F5)),
          const SizedBox(height: 24),
        ],

        // Personal Details Section (Age, Gender)
        _buildSectionWithTitle(
          'Personal Details',
          _buildPersonalDetailsSection(),
          Icons.info_outline,
        ),
        const SizedBox(height: 24),

        // Photo 5
        if (photos.length > photoIndex) ...[
          _buildPhotoSection(photos[photoIndex++]),
          const SizedBox(height: 24),
        ],

        // Lifestyle Section (Location)
        if (currentUser?.location?.isNotEmpty == true) ...[
          _buildSectionWithTitle(
            'Lifestyle',
            _buildLifestyleSection(),
            Icons.location_on_outlined,
          ),
          const SizedBox(height: 24),
        ],

        // Render any remaining photos in full large size
        for (int i = photoIndex; i < photos.length; i++) ...[
          _buildPhotoSection(photos[i]),
          const SizedBox(height: 24),
        ],

        // Extra space for bottom navigation bar
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildPromptCard(Map<String, String> prompt, Color cardBg) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE5DFD5),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            prompt['question'] ?? '',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
              color: Color(0xFF7D59B3),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            prompt['answer'] ?? '',
            style: const TextStyle(
              fontFamily: 'Ginger',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2E2240),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditPromptsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(3, (index) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PROMPT SECTION ${index + 1}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
                color: Color(0xFF8A6AB8),
              ),
            ),
            const SizedBox(height: 8),

            // Prompt Selector button
            GestureDetector(
              onTap: () => _showPromptPicker(index),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EFE9),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFFE5DFD5), width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: Color(0xFFB5735A),
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selectedPrompts[index],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A1A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.grey[600],
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Shorter Answer Input Card
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3EFE9),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xFFE5DFD5), width: 1),
              ),
              child: TextField(
                controller: _promptAnswerControllers[index],
                maxLines: 2,
                maxLength: 150,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[800],
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: 'Type your answer here...',
                  hintStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.edit_note_rounded,
                    color: Color(0xFFB5735A),
                    size: 20,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  counterStyle: TextStyle(
                    color: Colors.grey[500],
                    fontSize: 11,
                  ),
                ),
              ),
            ),
            if (index < 2) const SizedBox(height: 20),
          ],
        );
      }),
    );
  }

  void _showPromptPicker(int indexToUpdate) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(30),
            topRight: Radius.circular(30),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Select a Prompt',
              style: TextStyle(
                fontFamily: 'Ginger',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1A1A1A),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _promptQuestions.length,
                itemBuilder: (context, index) {
                  final prompt = _promptQuestions[index];
                  final isSelected = prompt == _selectedPrompts[indexToUpdate];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    title: Text(
                      prompt,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? const Color(0xFFB5735A) : Colors.grey[800],
                      ),
                    ),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: Color(0xFFB5735A))
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedPrompts[indexToUpdate] = prompt;
                      });
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionWithTitle(String title, Widget content, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE5DFD5), // Subtle premium border
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04), // Softer premium shadow
            spreadRadius: 0,
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title Header (Minimal & Elegant)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(
                  color: Color(0xFFE5DFD5), // Subtle divider line
                  width: 0.5,
                ),
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF1EE), // Soft pastel terracotta/peach tint
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: const Color(0xFFB5735A), // Unified Classic Terracotta
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Ginger',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A), // Minimal Dark Charcoal
                  ),
                ),
              ],
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(20),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildBioSection() {
    return Text(
      currentUser?.bio ?? '',
      style: const TextStyle(
        fontSize: 16,
        color: Color(0xFF636E72),
        height: 1.6,
        letterSpacing: 0.3,
      ),
    );
  }

  Widget _buildInterestsDisplay() {
    final interests = currentUser?.interests ?? [];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: interests.map((interest) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF3EFE9), // Classic Hinge Minimal Light Warm Grey/Cream
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE5DFD5), // Subtle border
              width: 1.0,
            ),
          ),
          child: Text(
            interest,
            style: const TextStyle(
              color: Color(0xFF1A1A1A), // Minimal Dark Charcoal
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLookingForDisplay() {
    final orientations = currentUser?.orientation ?? [];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: orientations.map((orientation) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF3EFE9), // Classic Hinge Minimal Light Warm Grey/Cream
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE5DFD5), // Subtle border
              width: 1.0,
            ),
          ),
          child: Text(
            orientation,
            style: const TextStyle(
              color: Color(0xFF1A1A1A), // Minimal Dark Charcoal
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPersonalDetailsSection() {
    return Column(
      children: [
        if (currentUser?.age != null) ...[
          _buildDetailRow(
            Icons.cake_outlined,
            'Age',
            '${currentUser!.age} years old',
            const Color(0xFF6C5CE7),
          ),
          const SizedBox(height: 16),
        ],
        if (currentUser?.gender != null) ...[
          _buildDetailRow(
            Icons.person_outline,
            'Gender',
            currentUser!.gender!,
            const Color(0xFF00B894),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _buildLifestyleSection() {
    return Column(
      children: [
        if (currentUser?.location != null) ...[
          _buildDetailRow(
            Icons.location_on_outlined,
            'Location',
            currentUser!.location!,
            const Color(0xFFE17055),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailRow(
      IconData icon, String label, String value, Color color) {
    const brandColor = Color(0xFFB5735A); // Brand Unified Terracotta
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFCFAF6), // Match warm cream
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE5DFD5), // Subtle boundary border
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF1EE), // Warm cream/terracotta backdrop
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: brandColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF1A1A1A), // Minimal Dark Charcoal
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoSection(String photoUrl) {
    if (photoUrl.isEmpty || !photoUrl.startsWith('http')) {
      return const SizedBox.shrink();
    }
    return Container(
      height: 300,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.network(
          photoUrl,
          fit: BoxFit.cover,
          width: double.infinity,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Center(
                child: Icon(
                  Icons.photo,
                  size: 50,
                  color: Colors.grey,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRemainingPhotosGallery(List<String> photos) {
    final validPhotos = photos.where((p) => p.isNotEmpty && p.startsWith('http')).toList();
    if (validPhotos.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: validPhotos.length,
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.network(
              validPhotos[index],
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.photo,
                      size: 30,
                      color: Colors.grey,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildEditSection(String title, Widget content) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2D3436),
            ),
          ),
          const SizedBox(height: 12),
          content,
        ],
      ),
    );
  }

  Widget _buildPhotosEditSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Edit Your Photos',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2D3436),
            ),
          ),
          const SizedBox(height: 16),
          _buildImageGrid(),
          const SizedBox(height: 16),
          if (imageData.any((data) => data != null && data is XFile)) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isUploading ? null : _uploadAllImages,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6C5CE7),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: _isUploading
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text('Uploading...',
                              style: TextStyle(color: Colors.white)),
                        ],
                      )
                    : const Text('Upload Images',
                        style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImageGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        final hasImage = imageData[index] != null &&
            (imageData[index] is! String ||
                ((imageData[index] as String).isNotEmpty &&
                    (imageData[index] as String).startsWith('http')));

        return Stack(
          children: [
            GestureDetector(
              onTap: () => _pickImage(index),
              child: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: hasImage
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: imageData[index] is XFile
                            ? (kIsWeb
                                ? FutureBuilder<Uint8List>(
                                    future: (imageData[index] as XFile).readAsBytes(),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                        );
                                      } else {
                                        return const Center(
                                          child: CircularProgressIndicator(
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                                Color(0xFFB5735A)),
                                          ),
                                        );
                                      }
                                    },
                                  )
                                : Image.file(
                                    File((imageData[index] as XFile).path),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return const Icon(Icons.error, color: Colors.red);
                                    },
                                  ))
                            : Image.network(
                                imageData[index] as String,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return const Icon(Icons.error, color: Colors.red);
                                },
                              ),
                      )
                    : const Icon(
                        Icons.add_a_photo,
                        color: Colors.grey,
                        size: 32,
                      ),
              ),
            ),
            if (hasImage)
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      imageData[index] = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildInterestsSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: availableInterests.map((interest) {
        final isSelected = selectedInterests.contains(interest);
        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) {
                selectedInterests.remove(interest);
              } else if (selectedInterests.length < 6) {
                selectedInterests.add(interest);
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFB5735A) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFFB5735A) : Colors.grey[300]!,
              ),
            ),
            child: Text(
              interest,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildOrientationsSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: availableOrientations.map((orientation) {
        final isSelected = selectedOrientations.contains(orientation);
        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) {
                selectedOrientations.remove(orientation);
              } else if (selectedOrientations.length < 3) {
                selectedOrientations.add(orientation);
              }
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFB5735A) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFFB5735A) : Colors.grey[300]!,
              ),
            ),
            child: Text(
              orientation,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGenderSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: genderOptions.map((gender) {
        final isSelected = selectedGender == gender;
        return GestureDetector(
          onTap: () {
            setState(() {
              selectedGender = isSelected ? null : gender;
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFB5735A) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? const Color(0xFFB5735A) : Colors.grey[300]!,
              ),
            ),
            child: Text(
              gender,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  void _openStoryViewer() {
    if (userStories.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => StoryCarouselViewer(
            stories: userStories,
            onStoryDeleted: () {
              _loadUserStories();
            },
          ),
        ),
      );
    }
  }

  // Image management methods
  Future<void> _pickImage(int index) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);

    if (pickedFile != null) {
      setState(() {
        imageData[index] = pickedFile;
      });
    }
  }

  Future<void> _uploadAllImages() async {
    setState(() {
      _isUploading = true;
    });

    try {
      List<String> uploadedUrls = [];

      for (int i = 0; i < imageData.length; i++) {
        if (imageData[i] != null) {
          if (imageData[i] is XFile) {
            // Upload new image using File instead of XFile
            File imageFile = File((imageData[i] as XFile).path);
            String? url = await CloudinaryService().uploadImage(imageFile);
            if (url != null) {
              uploadedUrls.add(url);
            }
          } else if (imageData[i] is String) {
            // Keep existing URL
            uploadedUrls.add(imageData[i] as String);
          }
        }
      }

      // Update user profile with new photo URLs
      String result = await AuthMethods().updateUserProfile(
        photoUrls: uploadedUrls,
      );

      if (result == "Success") {
        await _loadUserData();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Photos updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(result);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update photos: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isUploading = false;
      });
    }
  }

  Future<void> _updateProfile() async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Upload any new images first
      List<String> finalPhotoUrls = [];
      for (int i = 0; i < imageData.length; i++) {
        if (imageData[i] != null) {
          if (imageData[i] is XFile) {
            // Upload new image
            File imageFile = File((imageData[i] as XFile).path);
            String? url = await CloudinaryService().uploadImage(imageFile);
            if (url != null) {
              finalPhotoUrls.add(url);
            }
          } else if (imageData[i] is String) {
            // Keep existing URL
            finalPhotoUrls.add(imageData[i] as String);
          }
        }
      }

      // Construct prompts list from edit fields
      List<Map<String, String>> finalPrompts = [];
      for (int i = 0; i < 3; i++) {
        final answer = _promptAnswerControllers[i].text.trim();
        if (answer.isNotEmpty) {
          finalPrompts.add({
            'question': _selectedPrompts[i],
            'answer': answer,
          });
        }
      }

      // Update user profile in database
      String result = await AuthMethods().updateUserProfile(
        bio: _bioController.text.trim(),
        location: _locationController.text.trim(),
        gender: selectedGender,
        interests: selectedInterests,
        orientation: selectedOrientations,
        photoUrls: finalPhotoUrls.isNotEmpty ? finalPhotoUrls : null,
        prompts: finalPrompts,
      );

      // Close loading dialog
      Navigator.pop(context);

      if (result == "Success") {
        // Reload user data to reflect changes
        await _loadUserData();

        setState(() {
          isEditing = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(result);
      }
    } catch (e) {
      // Close loading dialog if still open
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
