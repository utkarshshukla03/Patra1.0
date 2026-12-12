import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/like_request.dart';
import '../../models/match.dart';
import '../../utils/profile_utils.dart';
import '../../widgets/requests_list.dart';
import '../../widgets/user_avatar.dart';
import '../../services/requests_service.dart';
import '../../services/matches_service.dart';
import '../chat_thread_page.dart';

class Chat extends StatefulWidget {
  const Chat({super.key});

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final RequestsService _requestsService = RequestsService();
  List<LikeRequest> _requests = [];
  List<Match> _matches = [];
  bool _isLoadingRequests = true;
  bool _isLoadingMatches = true;
  String? _requestsError;
  String? _matchesError;

  StreamSubscription<List<LikeRequest>>? _requestsSubscription;
  StreamSubscription<List<Match>>? _matchesSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _listenToRequests();
    _listenToMatches();
  }

  void _listenToRequests() {
    _requestsSubscription?.cancel();
    _requestsSubscription = _requestsService.watchPendingRequests().listen(
      (requests) {
        if (!mounted) return;
        setState(() {
          _requests = requests;
          _isLoadingRequests = false;
          _requestsError = null;
        });
      },
      onError: (error) {
        print('❌ Error loading requests: $error');
        if (!mounted) return;
        setState(() {
          _isLoadingRequests = false;
          _requestsError = 'Could not load requests.';
        });
      },
    );
  }

  void _listenToMatches() {
    _matchesSubscription?.cancel();
    _matchesSubscription = MatchesService.getUserMatches().listen(
      (matches) {
        if (!mounted) return;
        setState(() {
          _matches = matches;
          _isLoadingMatches = false;
          _matchesError = null;
        });
      },
      onError: (error) {
        print('❌ Error loading matches: $error');
        if (!mounted) return;
        setState(() {
          _isLoadingMatches = false;
          _matchesError = 'Could not load matches.';
        });
      },
    );
  }

  LikeRequest? _findRequest(String requestId) {
    for (final request in _requests) {
      if (request.id == requestId) return request;
    }
    return null;
  }

  Future<void> _onAcceptRequest(String requestId) async {
    final request = _findRequest(requestId);
    if (request == null) return;

    final success = await _requestsService.accept(request);
    if (!mounted) return;

    if (success) {
      setState(() => _requests.removeWhere((r) => r.id == requestId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'You matched with ${ProfileUtils.snapshotName(request.fullUserData)}!'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not like back. Try again.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _onDismissRequest(String requestId) async {
    final request = _findRequest(requestId);
    if (request == null) return;

    setState(() => _requests.removeWhere((r) => r.id == requestId));
    final success = await _requestsService.dismiss(request);
    if (!success && mounted) {
      // Put it back so the user can try again.
      setState(() => _requests.insert(0, request));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not dismiss request. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text(
          'Messages',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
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
              labelColor: Colors.black,
              unselectedLabelColor: Colors.grey.shade600,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 16,
              ),
              tabs: [
                Tab(
                  child: _buildTabLabel(
                      'Requests', _requests.length, Colors.pink.shade500),
                ),
                Tab(
                  child: _buildTabLabel(
                      'Matches', _matches.length, Colors.green.shade500),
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
          if (_isLoadingRequests)
            _buildLoading('Loading requests...')
          else if (_requestsError != null)
            _buildError(_requestsError!, _listenToRequests)
          else
            RequestsList(
              requests: _requests,
              onAccept: _onAcceptRequest,
              onDismiss: _onDismissRequest,
            ),

          // Matches Tab
          if (_isLoadingMatches)
            _buildLoading('Loading matches...')
          else if (_matchesError != null)
            _buildError(_matchesError!, _listenToMatches)
          else
            _buildMatchesList(),
        ],
      ),
    );
  }

  Widget _buildTabLabel(String label, int count, Color badgeColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(label),
        if (count > 0) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoading(String label) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(label, style: const TextStyle(fontSize: 16, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildError(String message, VoidCallback onRetry) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wifi_off, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(message, style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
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
      itemBuilder: (context, index) => _buildMatchCard(_matches[index]),
    );
  }

  Widget _buildMatchCard(Match match) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final otherUserData = match.getOtherUserData(currentUserId);
    final otherUserId = match.getOtherUserId(currentUserId);
    final otherUserName = ProfileUtils.snapshotName(otherUserData);
    final otherUserPhoto = ProfileUtils.snapshotPhoto(otherUserData);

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
        leading: UserAvatar(photoUrl: otherUserPhoto, radius: 28),
        title: Text(
          otherUserName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatThreadPage(
                matchId: match.id,
                otherUserId: otherUserId,
                otherUserName: otherUserName,
                otherUserPhoto: otherUserPhoto,
              ),
            ),
          );
        },
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final difference = DateTime.now().difference(timestamp);

    if (difference.inMinutes < 1) {
      return 'now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h';
    } else {
      return '${difference.inDays}d';
    }
  }

  @override
  void dispose() {
    _requestsSubscription?.cancel();
    _matchesSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }
}
