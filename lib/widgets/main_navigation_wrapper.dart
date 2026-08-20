import 'package:flutter/material.dart';
import '../pages/homePage.dart';
import '../pages/discovery.dart';
import '../pages/profile.dart';
import '../pages/services/chat.dart';
import '../pages/patra_map_page.dart';
import '../widgets/simple_liquid_glass_navbar.dart';

class MainNavigationWrapper extends StatefulWidget {
  const MainNavigationWrapper({Key? key}) : super(key: key);

  @override
  State<MainNavigationWrapper> createState() => _MainNavigationWrapperState();
}

class _MainNavigationWrapperState extends State<MainNavigationWrapper> {
  int _currentIndex = 0;
  late PageController _pageController;

  final List<Widget> _pages = [
    HomePage(),
    DiscoveryPage(),
    const PatraMapPage(),
    Chat(),
    ProfilePage(),
  ];

  final List<SimpleLiquidNavBarItem> _navItems = [
    SimpleLiquidNavBarItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      activeColor: const Color(0xFFB5735A),  // Hinge terracotta
      label: 'Home',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore,
      activeColor: const Color(0xFFD4736E),  // Hinge rose
      label: 'Discover',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.map_outlined,
      activeIcon: Icons.map,
      activeColor: const Color(0xFFB5735A),  // Elegant Hinge terracotta
      label: 'Map',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
      activeColor: const Color(0xFFD4736E),  // Elegant Hinge terracotta
      label: 'Chat',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      activeColor: const Color(0xFF1A1A1A),  // Hinge dark
      label: 'Profile',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNavItemTapped(int index) {
    // Add bounds checking
    if (index < 0 || index >= _pages.length) {
      return;
    }

    setState(() {
      _currentIndex = index;
    });
    _pageController.animateToPage(
      index,
      duration: Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // This allows the body to extend behind the navbar
      body: Stack(
        children: [
          // Page content
          PageView(
            controller: _pageController,
            physics: NeverScrollableScrollPhysics(), // Disable swipe navigation
            onPageChanged: (index) {
              // Add bounds checking
              if (index >= 0 && index < _pages.length) {
                setState(() {
                  _currentIndex = index;
                });
              }
            },
            children: _pages,
          ),

          // Simple Liquid Glass Navigation Bar
          SimpleLiquidGlassNavBar(
            currentIndex: _currentIndex,
            onTap: _onNavItemTapped,
            items: _navItems,
          ),
        ],
      ),
    );
  }
}
