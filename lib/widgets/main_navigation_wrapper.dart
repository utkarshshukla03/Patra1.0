import 'package:flutter/material.dart';
import '../pages/homePage.dart';
import '../pages/discovery.dart';
import '../pages/profile.dart';
import '../widgets/simple_liquid_glass_navbar.dart';
import 'match_notification_handler.dart';

class MainNavigationWrapper extends StatefulWidget {
  const MainNavigationWrapper({Key? key}) : super(key: key);

  @override
  State<MainNavigationWrapper> createState() => _MainNavigationWrapperState();
}

class _MainNavigationWrapperState extends State<MainNavigationWrapper> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    HomePage(),
    DiscoveryPage(),
    ProfilePage(),
  ];

  final List<SimpleLiquidNavBarItem> _navItems = [
    SimpleLiquidNavBarItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      activeColor: Colors.pink,
      label: 'Home',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore,
      activeColor: Colors.purple,
      label: 'Discover',
    ),
    SimpleLiquidNavBarItem(
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      activeColor: Colors.blue,
      label: 'Profile',
    ),
  ];

  void _onNavItemTapped(int index) {
    // Add bounds checking
    if (index < 0 || index >= _pages.length) {
      return;
    }

    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MatchNotificationHandler(
      child: Scaffold(
        extendBody: true, // This allows the body to extend behind the navbar
        body: Stack(
          children: [
            // Page content. IndexedStack keeps each tab alive, so switching
            // tabs doesn't reload the swipe deck.
            IndexedStack(
              index: _currentIndex,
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
      ),
    );
  }
}
