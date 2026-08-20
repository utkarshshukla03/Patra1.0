import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'discovery.dart'; // To access UserProfile class

class ProfileDetailPage extends StatefulWidget {
  final UserProfile profile;
  final Function(UserProfile) onLike;
  final Function(UserProfile) onSendLetter;
  final Function(UserProfile) onReject;

  const ProfileDetailPage({
    super.key,
    required this.profile,
    required this.onLike,
    required this.onSendLetter,
    required this.onReject,
  });

  @override
  State<ProfileDetailPage> createState() => _ProfileDetailPageState();
}

class _ProfileDetailPageState extends State<ProfileDetailPage> {
  final ScrollController _scrollController = ScrollController();
  double _scrollOpacity = 0.0;

  // Custom Hinge-style prompts specifically tailored to our target users!
  static final Map<String, List<Map<String, String>>> _customUserPrompts = {
    'Utkarsh Shukla': [
      {
        'question': 'I won\'t shut up about',
        'answer': 'How Flutter is the ultimate framework for beautiful mobile apps! 🚀'
      },
      {
        'question': 'First round is on me if',
        'answer': 'You can write cleaner, more elegant Dart code than me'
      },
    ],
    'Sumit Pandey': [
      {
        'question': 'A life goal of mine',
        'answer': 'Building the next big disruptive startup straight out of campus'
      },
      {
        'question': 'We\'ll get along if',
        'answer': 'You love early morning hot coffee and late night intense coding sessions ☕'
      },
    ],
    'Ashir': [
      {
        'question': 'Simple things I love',
        'answer': 'Heavy gym deadlifts and double cheeseburgers after a good workout 🍔'
      },
      {
        'question': 'Dating me is like',
        'answer': 'An energetic adventure with a 100% guarantee of amazing food'
      },
    ],
    'Ashu': [
      {
        'question': 'My absolute happiest moment',
        'answer': 'Capturing that perfect golden hour aesthetic shot on campus 📸'
      },
      {
        'question': 'I won\'t shut up about',
        'answer': 'Acoustic guitar solos, vintage music, and classic rock'
      },
    ],
    'Shiven': [
      {
        'question': 'Most spontaneous thing I\'ve done',
        'answer': 'Deciding to build and launch a tech product over a single weekend hackathon'
      },
      {
        'question': 'The secret to getting on my good side',
        'answer': 'Discussing sci-fi movies, deep space, or startup ideas'
      },
    ],
  };

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      double offset = _scrollController.offset;
      double opacity = (offset / 150).clamp(0.0, 1.0);
      if (opacity != _scrollOpacity) {
        setState(() {
          _scrollOpacity = opacity;
        });
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  List<Map<String, String>> _getPrompts() {
    final name = widget.profile.name;
    if (_customUserPrompts.containsKey(name)) {
      return _customUserPrompts[name]!;
    }
    
    // Check if the user has custom prompts loaded from Firestore
    if (widget.profile.prompts.isNotEmpty) {
      return widget.profile.prompts;
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final prompts = _getPrompts();
    final photos = widget.profile.photoUrls.isNotEmpty
        ? widget.profile.photoUrls
        : [
            'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?w=800&auto=format&fit=crop&q=80'
          ];

    return Scaffold(
      backgroundColor: const Color(0xFFFAF8F5), // Premium Hinge off-white cream background
      body: Stack(
        children: [
          // Main Scrollable Body
          SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Hero Photo (Image 1)
                _buildHeroPhotoSection(photos[0]),

                // 2. Personal Detail Title Block (Manual Bio)
                if (widget.profile.bio != null && widget.profile.bio!.isNotEmpty)
                  _buildPersonalDetailTitleBlock(),

                // 3. Prompt Card 1
                if (prompts.isNotEmpty) _buildPromptCard(prompts[0], const Color(0xFFF0EAE1)),

                // 4. Image 2 (if exists)
                if (photos.length > 1) _buildScrollPhoto(photos[1]),

                // 5. Basic Info Grid & Interests
                _buildInterestsAndDetailsSection(),

                // 6. Prompt Card 2
                if (prompts.length > 1) _buildPromptCard(prompts[1], const Color(0xFFE3DCF0)),

                // 7. Image 3 (if exists)
                if (photos.length > 2) _buildScrollPhoto(photos[2]),

                // 8. Prompt Card 3 (if exists)
                if (prompts.length > 2) _buildPromptCard(prompts[2], const Color(0xFFE8F1F5)),

                // Bottom padding to ensure scroll content isn't covered by action bar
                const SizedBox(height: 120),
              ],
            ),
          ),

          // Transparent -> Fading solid Top Navigation Bar
          _buildTopNavigationBar(),

          // Floating Action Pill at the bottom
          _buildFloatingActionPill(),
        ],
      ),
    );
  }

  Widget _buildHeroPhotoSection(String photoUrl) {
    final size = MediaQuery.of(context).size;
    return Container(
      height: size.height * 0.70, // Premium tall aspect ratio
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              photoUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  color: const Color(0xFFE8E5DF),
                  child: const Icon(Icons.person, size: 80, color: Colors.grey),
                );
              },
            ),
            // Premium dark bottom overlay gradient for readability
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.2),
                      Colors.transparent,
                      Colors.black.withOpacity(0.4),
                    ],
                    stops: const [0.0, 0.4, 1.0],
                  ),
                ),
              ),
            ),
            // Bottom-left info overlay on image
            Positioned(
              left: 24,
              bottom: 24,
              right: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '${widget.profile.name}, ${widget.profile.age}',
                        style: const TextStyle(
                          fontFamily: 'Ginger',
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.verified,
                        color: Color(0xFF5AB9EA),
                        size: 24,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.white, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        widget.profile.location ?? 'Thapar University, Patiala',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPersonalDetailTitleBlock() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BIO',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: Color(0xFF8A6AB8),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.profile.bio ?? 'Let\'s match, connect, and build great memories together!',
            style: const TextStyle(
              fontFamily: 'Ginger',
              fontSize: 18,
              height: 1.4,
              color: Color(0xFF4A3E3D),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromptCard(Map<String, String> prompt, Color cardBg) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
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
            prompt['question']!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
              color: Color(0xFF7D59B3),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            prompt['answer']!,
            style: const TextStyle(
              fontFamily: 'Ginger',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2E2240),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScrollPhoto(String photoUrl) {
    return Container(
      height: 450,
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Image.network(
          photoUrl,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: const Color(0xFFE8E5DF),
              child: const Icon(Icons.person, size: 50, color: Colors.grey),
            );
          },
        ),
      ),
    );
  }

  Widget _buildInterestsAndDetailsSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BASIC DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 2.0,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 16),
          // Clean layout representing essential stats dynamically from DB
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              if (widget.profile.location != null && widget.profile.location!.isNotEmpty)
                _buildInfoChip(Icons.location_on_outlined, widget.profile.location!),
              if (widget.profile.gender != null && widget.profile.gender!.isNotEmpty)
                _buildInfoChip(
                  widget.profile.gender?.toLowerCase() == 'male'
                      ? Icons.male_outlined
                      : (widget.profile.gender?.toLowerCase() == 'female'
                          ? Icons.female_outlined
                          : Icons.person_outline),
                  widget.profile.gender!,
                ),
              if (widget.profile.orientation.isNotEmpty)
                _buildInfoChip(Icons.favorite_outline_rounded, widget.profile.orientation.join(', ')),
              _buildInfoChip(Icons.cake_outlined, '${widget.profile.age} years'),
            ],
          ),
          if (widget.profile.interests.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'MY INTERESTS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 2.0,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.profile.interests.map((interest) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_border, size: 14, color: Color(0xFF8A6AB8)),
                      const SizedBox(width: 6),
                      Text(
                        interest,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF533F72),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopNavigationBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          bottom: 12,
          left: 16,
          right: 16,
        ),
        color: Colors.white.withOpacity(_scrollOpacity),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                Navigator.pop(context);
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _scrollOpacity > 0.5 ? Colors.transparent : Colors.black26,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: _scrollOpacity > 0.5 ? Colors.black87 : Colors.white,
                  size: 18,
                ),
              ),
            ),
            Text(
              _scrollOpacity > 0.5 ? widget.profile.name : '',
              style: const TextStyle(
                fontFamily: 'Ginger',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                _showReportSheet();
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _scrollOpacity > 0.5 ? Colors.transparent : Colors.black26,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.more_horiz_rounded,
                  color: _scrollOpacity > 0.5 ? Colors.black87 : Colors.white,
                  size: 18,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingActionPill() {
    return Positioned(
      bottom: 24,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(40),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pass/Close
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                  widget.onReject(widget.profile);
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: Colors.grey.shade600,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Send Letter
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(context);
                  widget.onSendLetter(widget.profile);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3DCF0),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.mail_rounded,
                        color: Color(0xFF533F72),
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Send Letter',
                        style: TextStyle(
                          fontFamily: 'Ginger',
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF533F72),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Like
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  Navigator.pop(context);
                  widget.onLike(widget.profile);
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: Color(0xFFD4736E), // Hinge Rose / Pink Accent
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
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
              'Profile Options',
              style: TextStyle(
                fontFamily: 'Ginger',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.block, color: Colors.redAccent),
              title: const Text('Block User', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Blocked ${widget.profile.name}')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.report_gmailerrorred, color: Colors.redAccent),
              title: const Text('Report User', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Reported ${widget.profile.name}')),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
