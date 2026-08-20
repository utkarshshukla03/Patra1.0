import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SubscriptionPage extends StatefulWidget {
  final int initialTabIndex;
  final Duration? resetDuration;
  
  const SubscriptionPage({
    Key? key, 
    this.initialTabIndex = 0, 
    this.resetDuration,
  }) : super(key: key);

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedGoPlanIndex = 2; // Default to 3 months for Patra-Go
  int _selectedPlusPlanIndex = 2; // Default to 3 months for Patra+

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2, 
      vsync: this, 
      initialIndex: widget.initialTabIndex,
    );
    _tabController.addListener(() {
      setState(() {}); // Rebuild to handle tab-specific styling (light vs dark mode)
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  bool get isDarkTab => _tabController.index == 1;

  @override
  Widget build(BuildContext context) {
    final themeColor = isDarkTab ? Colors.white : const Color(0xFFB5735A); // Charcoal vs Terracotta/Purple

    return Scaffold(
      backgroundColor: isDarkTab ? const Color(0xFF141414) : const Color(0xFFF5F0E8),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: TabBar(
          controller: _tabController,
          indicatorColor: themeColor,
          indicatorWeight: 3,
          labelColor: isDarkTab ? Colors.white : const Color(0xFF1A1A1A),
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(text: 'Patra-Go'),
            Tab(text: 'Patra+'),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              Icons.close, 
              color: isDarkTab ? Colors.white70 : const Color(0xFF1A1A1A),
              size: 26,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const BouncingScrollPhysics(),
        children: [
          _buildPatraGoTab(),
          _buildPatraPlusTab(),
        ],
      ),
    );
  }

  // --- TAB 1: PATRA-GO (Light/Warm Cream Theme) ---
  Widget _buildPatraGoTab() {
    final plans = [
      _PlanOption(duration: '1 week', pricePerWk: 99, label: 'New', totalAmount: 99),
      _PlanOption(duration: '1 month', pricePerWk: 49, label: 'Save 50%', totalAmount: 196),
      _PlanOption(duration: '3 months', pricePerWk: 29, label: 'Save 70%', totalAmount: 377),
    ];

    final currentPlan = plans[_selectedGoPlanIndex];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Couple Header Banner
          _buildHeaderBanner(
            imageUrl: 'https://images.unsplash.com/photo-1464746133101-a2c3f88e0dd9?w=800&auto=format&fit=crop&q=80',
            title: widget.resetDuration != null 
                ? "You're out of free likes\nfor today\n\nResets in ${_formatResetDuration(widget.resetDuration!)}"
                : "You're out of free likes\nfor today",
          ),

          const SizedBox(height: 24),

          // Horizontal Plan Cards
          _buildPlansRow(
            plans: plans,
            selectedIndex: _selectedGoPlanIndex,
            accentColor: const Color(0xFFB5735A), // Terracotta
            onSelect: (index) {
              HapticFeedback.lightImpact();
              setState(() => _selectedGoPlanIndex = index);
            },
            isDark: false,
          ),

          const SizedBox(height: 30),

          // Features List
          _buildFeatureItem(Icons.all_inclusive, "Send unlimited likes*", "Instantly swipe as many times as you want"),
          _buildFeatureItem(Icons.favorite, "See everyone who likes you", "View profiles of users who swiped right on you"),
          _buildFeatureItem(Icons.history, "Accept expired likes", "Re-evaluate and chat with matches that expired"),
          _buildFeatureItem(Icons.tune, "Set more dating preferences", "Advanced filters for height, education, plans, etc."),
          _buildFeatureItem(Icons.star, "See 2x Standouts daily", "Get double the access to top recommendation cards"),
          _buildFeatureItem(Icons.sort, "Sort all incoming likes", "Filter likes by recently active, distance, and more"),

          const SizedBox(height: 30),

          // Locked Patra+ Features Teaser Container
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade300),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  'Unlock more features and get seen sooner',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A1A1A),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                _buildPadlockFeature("Enhanced recommendations"),
                _buildPadlockFeature("Skip the line"),
                _buildPadlockFeature("Priority likes"),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    _tabController.animateTo(1);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1A1A1A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  child: const Text(
                    'View Patra+ benefits',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Disclaimer fine text
          _buildDisclaimerText(),

          const SizedBox(height: 20),

          // Main Buy CTA Button
          _buildCTAButton(
            text: "Get ${currentPlan.duration} for ₹${currentPlan.totalAmount}",
            color: const Color(0xFFB5735A),
            textColor: Colors.white,
            onPressed: () => _handlePurchase("Patra-Go", currentPlan),
          ),
        ],
      ),
    );
  }

  // --- TAB 2: PATRA+ (Dark charcoal Theme) ---
  Widget _buildPatraPlusTab() {
    final plans = [
      _PlanOption(duration: '1 week', pricePerWk: 149, label: 'New', totalAmount: 149),
      _PlanOption(duration: '1 month', pricePerWk: 79, label: 'Save 50%', totalAmount: 316),
      _PlanOption(duration: '3 months', pricePerWk: 49, label: 'Save 67%', totalAmount: 637),
    ];

    final currentPlan = plans[_selectedPlusPlanIndex];

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Couple Header Banner (BW)
          _buildHeaderBanner(
            imageUrl: 'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?w=800&auto=format&fit=crop&q=80',
            title: "Get noticed sooner and\ngo on 3x as many dates",
            isGrayscale: true,
          ),

          const SizedBox(height: 24),

          // Horizontal Plan Cards (Sleek Dark Style)
          _buildPlansRow(
            plans: plans,
            selectedIndex: _selectedPlusPlanIndex,
            accentColor: Colors.white, // White border highlight
            onSelect: (index) {
              HapticFeedback.lightImpact();
              setState(() => _selectedPlusPlanIndex = index);
            },
            isDark: true,
          ),

          const SizedBox(height: 30),

          // Snapchat-style high fidelity user story avatars section
          _buildCircularAvatarHighlights(),

          const SizedBox(height: 24),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.green.shade400, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Includes all Patra-Go benefits',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, indent: 20, endIndent: 20),

          // Features List (Dark styling)
          _buildFeatureItem(Icons.all_inclusive, "Send unlimited likes*", "Instantly swipe as many times as you want", isDark: true),
          _buildFeatureItem(Icons.favorite, "See everyone who likes you", "View profiles of users who swiped right on you", isDark: true),
          _buildFeatureItem(Icons.bolt, "Priority likes", "Your likes stay at the top of their feed", isDark: true),
          _buildFeatureItem(Icons.flash_on, "Skip the line", "Get highlighted in recommendation stacks first", isDark: true),
          _buildFeatureItem(Icons.star, "See 2x Standouts daily", "Get double the access to top recommendation cards", isDark: true),
          _buildFeatureItem(Icons.sort, "Sort all incoming likes", "Filter likes by recently active, distance, and more", isDark: true),

          const SizedBox(height: 32),

          // Disclaimer fine text
          _buildDisclaimerText(isDark: true),

          const SizedBox(height: 20),

          // Main Buy CTA Button (Pure premium white button)
          _buildCTAButton(
            text: "Get ${currentPlan.duration} for ₹${currentPlan.totalAmount}",
            color: Colors.white,
            textColor: Colors.black,
            onPressed: () => _handlePurchase("Patra+", currentPlan),
          ),
        ],
      ),
    );
  }

  // --- COMMON WIDGET HELPER METHODS ---

  Widget _buildHeaderBanner({
    required String imageUrl,
    required String title,
    bool isGrayscale = false,
  }) {
    return Container(
      width: double.infinity,
      height: 200,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Network couples banner image
            ColorFiltered(
              colorFilter: isGrayscale 
                  ? const ColorFilter.matrix(<double>[
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0.2126, 0.7152, 0.0722, 0, 0,
                      0,      0,      0,      1, 0,
                    ])
                  : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
              child: Image.network(
                imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: Colors.grey.shade300,
                    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                },
                errorBuilder: (context, error, stackTrace) => Container(
                  color: const Color(0xFFB5735A),
                  child: const Icon(Icons.favorite, color: Colors.white, size: 48),
                ),
              ),
            ),
            // Black vignette overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.6),
                    Colors.black.withOpacity(0.2),
                  ],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
              ),
            ),
            // Floating heading text
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Georgia',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    height: 1.3,
                    shadows: [
                      Shadow(color: Colors.black87, blurRadius: 8, offset: Offset(0, 2)),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansRow({
    required List<_PlanOption> plans,
    required int selectedIndex,
    required Color accentColor,
    required ValueChanged<int> onSelect,
    required bool isDark,
  }) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: List.generate(plans.length, (index) {
          final plan = plans[index];
          final isSelected = index == selectedIndex;

          return GestureDetector(
            onTap: () => onSelect(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 120,
              height: 140,
              margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: isDark 
                    ? (isSelected ? const Color(0xFF262626) : const Color(0xFF1F1F1F))
                    : (isSelected ? Colors.white : Colors.white.withOpacity(0.7)),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected ? accentColor : Colors.transparent,
                  width: isSelected ? 2.5 : 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: accentColor.withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [],
              ),
              child: Stack(
                children: [
                  // Plan Discount Label (Top Banner badge)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? accentColor 
                            : (isDark ? Colors.white10 : Colors.grey.shade200),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(13),
                          topRight: Radius.circular(13),
                        ),
                      ),
                      child: Text(
                        plan.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isSelected 
                              ? (isDark ? Colors.black : Colors.white) 
                              : (isDark ? Colors.white70 : Colors.black54),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                  // Plan contents
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 28, 8, 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          plan.duration,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '₹${plan.pricePerWk}/wk',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white.withOpacity(0.9) : const Color(0xFF555555),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCircularAvatarHighlights() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildAvatarHighlightColumn(
            imageUrl: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
            title: 'See compatible\npeople sooner',
            subtitle: 'Find your type faster\nin Discover',
          ),
          _buildAvatarHighlightColumn(
            imageUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150',
            title: 'Get seen by\nmore daters',
            subtitle: 'We\'ll show your profile\nmore, automatically',
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarHighlightColumn({
    required String imageUrl,
    required String title,
    required String subtitle,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white24,
            ),
            child: CircleAvatar(
              radius: 30,
              backgroundImage: NetworkImage(imageUrl),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.white54,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String title, String subtitle, {bool isDark = false}) {
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark ? Colors.white12 : Colors.grey.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon, 
              color: isDark ? Colors.white : const Color(0xFFB5735A), 
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPadlockFeature(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 16, color: Colors.grey),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimerText({bool isDark = false}) {
    final color = isDark ? Colors.white54 : Colors.black54;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        '*To send unlimited likes, you may need to reply or end the chat where it\'s your turn. Learn more | You will be charged, your subscription will auto-renew for the same price and package length until you cancel via App Store settings, and you agree to our Terms.',
        style: TextStyle(
          fontSize: 10,
          color: color,
          height: 1.4,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildCTAButton({
    required String text,
    required Color color,
    required Color textColor,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: double.infinity,
      height: 52,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: textColor,
          elevation: 4,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  void _handlePurchase(String packageName, _PlanOption plan) {
    HapticFeedback.vibrate();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDarkTab ? const Color(0xFF262626) : Colors.white,
        title: Row(
          children: [
            Icon(Icons.verified_user_outlined, color: isDarkTab ? Colors.white : const Color(0xFFB5735A)),
            const SizedBox(width: 8),
            Text(
              'Confirm Subscription',
              style: TextStyle(color: isDarkTab ? Colors.white : const Color(0xFF1A1A1A)),
            ),
          ],
        ),
        content: Text(
          'Would you like to purchase $packageName for ${plan.duration} at ₹${plan.totalAmount}?',
          style: TextStyle(color: isDarkTab ? Colors.white70 : Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Close subscription page

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.white),
                      const SizedBox(width: 8),
                      Text('Successfully subscribed to $packageName!'),
                    ],
                  ),
                  backgroundColor: const Color(0xFFB5735A),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isDarkTab ? Colors.white : const Color(0xFFB5735A),
              foregroundColor: isDarkTab ? Colors.black : Colors.white,
            ),
            child: const Text('Subscribe'),
          ),
        ],
      ),
    );
  }

  String _formatResetDuration(Duration duration) {
    if (duration.isNegative) {
      return "a moment";
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours > 0) {
      return "${hours}h ${minutes}m";
    } else {
      return "${minutes}m";
    }
  }
}

class _PlanOption {
  final String duration;
  final int pricePerWk;
  final String label;
  final int totalAmount;

  _PlanOption({
    required this.duration,
    required this.pricePerWk,
    required this.label,
    required this.totalAmount,
  });
}
