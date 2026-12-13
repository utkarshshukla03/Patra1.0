import 'dart:async';

import 'package:flutter/material.dart';

import '../pages/discovery.dart';
import '../pages/homePage.dart';
import '../pages/profile.dart';
import '../pages/services/chat.dart';
import '../services/chat_service.dart';
import '../services/requests_service.dart';
import 'match_notification_handler.dart';
import 'patra_nav_bar.dart';
import 'push_notification_handler.dart';

class MainNavigationWrapper extends StatefulWidget {
  const MainNavigationWrapper({super.key});

  @override
  State<MainNavigationWrapper> createState() => _MainNavigationWrapperState();
}

class _MainNavigationWrapperState extends State<MainNavigationWrapper> {
  static const int _homeTab = 0;
  static const int _discoverTab = 1;
  static const int _messagesTab = 2;

  int _currentIndex = _homeTab;

  late final List<Widget> _pages = [
    HomePage(onExploreDiscover: () => _onNavItemTapped(_discoverTab)),
    const DiscoveryPage(),
    Chat(onStartSwiping: () => _onNavItemTapped(_homeTab)),
    const ProfilePage(),
  ];

  int _unreadMessages = 0;
  int _newLikes = 0;
  StreamSubscription<int>? _unreadSub;
  StreamSubscription<int>? _likesSub;

  @override
  void initState() {
    super.initState();
    // Badges are a nice-to-have: on error, keep the last value.
    _unreadSub = ChatService.watchTotalUnread().listen(
      (count) {
        if (mounted) setState(() => _unreadMessages = count);
      },
      onError: (_) {},
    );
    _likesSub = RequestsService()
        .watchPendingRequests()
        .map((requests) => requests.length)
        .listen(
      (count) {
        if (mounted) setState(() => _newLikes = count);
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _unreadSub?.cancel();
    _likesSub?.cancel();
    super.dispose();
  }

  void _onNavItemTapped(int index) {
    if (index < 0 || index >= _pages.length || index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  String? _messagesHint() {
    final parts = [
      if (_unreadMessages > 0)
        '$_unreadMessages unread ${_unreadMessages == 1 ? 'message' : 'messages'}',
      if (_newLikes > 0) '$_newLikes new ${_newLikes == 1 ? 'like' : 'likes'}',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      const PatraNavItem(
        icon: Icons.style_outlined,
        activeIcon: Icons.style,
        label: 'Home',
      ),
      const PatraNavItem(
        icon: Icons.explore_outlined,
        activeIcon: Icons.explore,
        label: 'Discover',
      ),
      PatraNavItem(
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        label: 'Messages',
        badgeCount: _unreadMessages,
        // New likes live in Messages too; show a dot when there's no count.
        showDot: _newLikes > 0,
        semanticsHint: _messagesHint(),
      ),
      const PatraNavItem(
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

    return PushNotificationHandler(
      onOpenMessages: () => _onNavItemTapped(_messagesTab),
      child: MatchNotificationHandler(
        child: Scaffold(
          // Pages extend behind the floating bar and leave room for it with
          // PatraNavBar.clearance.
          extendBody: true,
          // IndexedStack keeps each tab alive, so switching tabs doesn't
          // reload the swipe deck or the chat list.
          body: IndexedStack(index: _currentIndex, children: _pages),
          bottomNavigationBar: PatraNavBar(
            currentIndex: _currentIndex,
            onTap: _onNavItemTapped,
            items: items,
          ),
        ),
      ),
    );
  }
}
