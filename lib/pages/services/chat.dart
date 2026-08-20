import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import '../../models/like_request.dart';
import '../../models/match.dart';
import '../../widgets/requests_list.dart';
import '../../services/requests_service.dart';
import '../../services/matches_service.dart';
import '../../services/like_service.dart';
import '../../services/chat_service.dart';
import '../chat_thread_page.dart';

class Chat extends StatefulWidget {
  const Chat({super.key});

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<LikeRequest> _requests = [];
  List<Match> _matches = [];
  bool _isLoadingRequests = false;

  // Add stream subscriptions for proper cleanup and to avoid duplication
  StreamSubscription? _requestsSubscription;
  StreamSubscription<List<Match>>? _matchesSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    // Streams are real-time, no need to listen to tab-changed events to recreate subscriptions!
    // Recreating them on tab change causes severe duplicate subscription leaks.

    // Load data immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRequests();
      _loadMatches();
    });
  }

  void _loadRequests() {
    if (_requestsSubscription != null) {
      // Stream is already listening, do not duplicate!
      return;
    }

    print('🔄 Setting up real-time requests stream...');

    setState(() {
      _isLoadingRequests = true;
    });

    // Set up real-time stream for like requests
    _requestsSubscription = LikeService.getLikesReceived().listen(
      (likesData) {
        final requests = likesData.map((likeData) {
          return LikeRequest.fromFirestore(likeData, likeData['id']);
        }).toList();

        print('📦 Received ${requests.length} real-time requests');

        if (mounted) {
          setState(() {
            _requests = requests;
            _isLoadingRequests = false;
          });
        }
      },
      onError: (error) {
        print('❌ Error loading requests stream: $error');
        if (mounted) {
          setState(() {
            _requests = [];
            _isLoadingRequests = false;
          });
        }
      },
    );
  }

  void _loadMatches() {
    if (_matchesSubscription != null) {
      // Stream is already listening, do not duplicate!
      return;
    }

    // Clean up invalid matches first
    MatchesService.cleanupInvalidMatches();
    
    // Set up the real-time matches stream
    _matchesSubscription = MatchesService.getUserMatches().listen((matches) {
      if (mounted) {
        setState(() {
          _matches = matches;
        });
      }
    }, onError: (error) {
      print('❌ Error loading matches: $error');
      // Fallback to empty list if Firebase fails
      if (mounted) {
        setState(() {
          _matches = [];
        });
      }
    });
  }

  void _onAcceptRequest(String requestId) async {
    print('🎉 Accepting request: $requestId');

    // Find the request being accepted
    final request = _requests.firstWhere((req) => req.id == requestId);

    // Create the match using MatchesService
    final success = await MatchesService.createMatch(request);

    if (success) {
      print('✅ Match created successfully!');

      // Remove the accepted request from the requests list
      setState(() {
        _requests.removeWhere((req) => req.id == requestId);
      });

      // The matches list will automatically update due to the real-time listener

      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ You matched with ${request.fromUserName}!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      print('❌ Failed to create match');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to create match. Try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _onDismissRequest(String requestId) {
    print('Dismissed request: $requestId');
    // In real app, this would remove the request from backend
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFCFAF6), // Classic Premium Cream
      appBar: AppBar(
        backgroundColor: const Color(0xFFFCFAF6),
        elevation: 0,
        centerTitle: true,
        title: null,
        actions: null,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF3EFE9), // Light warm grey/cream instead of cold grey
              borderRadius: BorderRadius.circular(25),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: false, // Ensure tabs take equal width
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              labelColor: const Color(0xFFB5735A), // Classic Hinge Terracotta
              unselectedLabelColor: Colors.grey.shade600,
              labelStyle: const TextStyle(
                fontFamily: 'Ginger',
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'Ginger',
                fontWeight: FontWeight.w500,
                fontSize: 16,
              ),
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Requests'),
                      if (_requests.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD4736E), // Minimal Hinge Rose
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_requests.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Matches'),
                      if (_matches.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB5735A), // Classic Hinge Terracotta
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_matches.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Requests Tab
          _isLoadingRequests
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 16),
                      Text(
                        'Loading requests...',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                )
              : RequestsList(
                  requests: _requests,
                  onAccept: _onAcceptRequest,
                  onDismiss: _onDismissRequest,
                ),

          // Matches Tab
          _buildMatchesList(),
        ],
      ),
    );
  }

  Widget _buildMatchesList() {
    if (_matches.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chat_bubble_outline,
                size: 64,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No matches yet',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Accept requests to start chatting\nwith your matches',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade500,
                height: 1.4,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _matches.length,
      itemBuilder: (context, index) {
        final match = _matches[index];
        return _buildMatchCard(match);
      },
    );
  }

  Widget _buildMatchCard(Match match) {
    // Get the other user's data (not the current user)
    final currentUser = FirebaseAuth.instance.currentUser;
    final isCurrentUserUser1 = currentUser?.uid == match.user1Id;
    final otherUserData =
        isCurrentUserUser1 ? match.user2Data : match.user1Data;

    // Validate user data before rendering
    final userName = otherUserData['name']?.toString();
    final userPhoto = otherUserData['photo']?.toString();
    
    // Skip rendering if user data is invalid
    if (userName == null || 
        userName.isEmpty || 
        userName == 'Unknown User' ||
        userPhoto == null || 
        userPhoto.isEmpty) {
      print('⚠️ Skipping invalid match card for match ${match.id}');
      return const SizedBox.shrink(); // Return empty widget
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: NetworkImage(userPhoto),
              onBackgroundImageError: (exception, stackTrace) {
                print('❌ Error loading image for user $userName: $exception');
              },
            ),
            // Show real-time unread message count badge (robust & precise instead of 60m heuristic)
            StreamBuilder<int>(
              stream: ChatService.getUnreadMessageCount(match.id, currentUser?.uid ?? ''),
              builder: (context, snapshot) {
                final unreadCount = snapshot.data ?? 0;
                if (unreadCount == 0) return const SizedBox.shrink();

                return Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFB5735A), // Classic Terracotta
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 20,
                      minHeight: 20,
                    ),
                    child: Center(
                      child: Text(
                        unreadCount.toString(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        title: Text(
          userName,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          match.lastMessage ?? 'You matched! Start a conversation.',
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 14,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Text(
          _formatTimestamp(match.lastMessageAt ?? match.matchedAt),
          style: TextStyle(
            color: Colors.grey.shade500,
            fontSize: 12,
          ),
        ),
        onTap: () {
          // Navigate to chat thread with real match data
          final currentUser = FirebaseAuth.instance.currentUser;
          final otherUserId =
              match.user1Id == currentUser?.uid ? match.user2Id : match.user1Id;

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatThreadPage(
                matchId: match.id,
                otherUserId: otherUserId,
                otherUserName: userName,
                otherUserPhoto: userPhoto,
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else {
      return '${difference.inDays}d';
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _requestsSubscription?.cancel();
    _matchesSubscription?.cancel();
    super.dispose();
  }
}
