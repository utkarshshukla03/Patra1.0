import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';
import '../services/matches_service.dart';
import '../services/safety_service.dart';
import '../widgets/message_composer.dart';
import '../widgets/user_avatar.dart';
import '../utils/text_utils.dart';
import 'dart:async';
import '../utils/firestore_logger.dart';

class ChatThreadPage extends StatefulWidget {
  final String matchId;
  final String otherUserId;
  final String otherUserName;
  final String otherUserPhoto;

  const ChatThreadPage({
    super.key,
    required this.matchId,
    required this.otherUserId,
    required this.otherUserName,
    required this.otherUserPhoto,
  });

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  List<ChatMessage> _messages = [];
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  StreamSubscription<List<ChatMessage>>? _messagesSubscription;
  StreamSubscription<bool>? _typingSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _matchSubscription;
  bool _isOtherUserTyping = false;
  bool _isLoading = true;
  bool _isMatchActive = true;
  String? _loadError;
  Timer? _typingTimer;
  DateTime? _lastTypingSentAt;

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _listenToTypingIndicator();
    _listenToMatchStatus();
  }

  void _loadMessages() {
    // Set up real-time message listener
    _messagesSubscription = ChatService.getMessages(widget.matchId).listen(
      (messages) {
        if (!mounted) return;
        final hadMessages = _messages.length;
        setState(() {
          _messages = messages;
          _isLoading = false;
          _loadError = null;
        });

        // Mark incoming messages as read while the thread is open.
        if (messages.any((m) => m.senderId != _currentUserId && !m.isRead)) {
          _markMessagesAsRead();
        }

        // Only scroll when something new arrived.
        if (messages.length > hadMessages) _scrollToBottom();
      },
      onError: (error) {
        print('❌ Error loading messages: $error');
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _loadError = 'Could not load messages.';
        });
      },
    );
  }

  void _listenToMatchStatus() {
    _matchSubscription = FirebaseFirestore.instance
        .collection('matches')
        .doc(widget.matchId)
        .loggedSnapshots()
        .listen((doc) {
      if (!mounted) return;
      final isActive = doc.exists && (doc.data()?['isActive'] ?? true) == true;
      if (isActive != _isMatchActive) {
        setState(() => _isMatchActive = isActive);
      }
    }, onError: (_) {});
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _markMessagesAsRead() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      ChatService.markMessagesAsRead(widget.matchId, currentUser.uid);
    }
  }

  void _listenToTypingIndicator() {
    _typingSubscription =
        ChatService.getTypingIndicator(widget.matchId, widget.otherUserId)
            .listen(
      (isTyping) {
        if (!mounted || isTyping == _isOtherUserTyping) return;
        setState(() {
          _isOtherUserTyping = isTyping;
        });
      },
      onError: (_) {},
    );
  }

  Future<void> _sendMessage(String content, MessageType type) async {
    if (content.trim().isEmpty || !_isMatchActive) return;

    // Clear the text field immediately for better UX
    _messageController.clear();
    _stopTyping();

    final success = await ChatService.sendMessage(
      matchId: widget.matchId,
      receiverId: widget.otherUserId,
      message: content.trim(),
      type: type,
    );

    if (!success && mounted) {
      // Give the text back so it isn't lost.
      _messageController.text = content;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to send message. Try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmUnmatch() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Unmatch ${TextUtils.formatUsername(widget.otherUserName)}?'),
        content: const Text(
            'You will no longer be able to message each other. This can\'t be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Unmatch', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    final success = await MatchesService.unmatch(widget.matchId);
    if (!mounted) return;
    if (success) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not unmatch. Try again.')),
      );
    }
  }

  Future<void> _confirmBlock() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Block ${TextUtils.formatUsername(widget.otherUserName)}?'),
        content: const Text(
            'They won\'t be able to see you or message you, and you won\'t see them anywhere in Patra.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Block', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    final success = await SafetyService.blockUser(widget.otherUserId,
        matchId: widget.matchId);
    if (!mounted) return;
    if (success) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not block. Try again.')),
      );
    }
  }

  Future<void> _showReportSheet() async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Why are you reporting this person?',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            for (final reason in SafetyService.reportReasons)
              ListTile(
                title: Text(reason),
                onTap: () => Navigator.pop(context, reason),
              ),
          ],
        ),
      ),
    );
    if (reason == null) return;
    final success = await SafetyService.reportUser(
      reportedUserId: widget.otherUserId,
      reason: reason,
      matchId: widget.matchId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? 'Thanks for letting us know. Our team will review this.'
            : 'Could not send report. Try again.'),
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            UserAvatar(photoUrl: widget.otherUserPhoto, radius: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                TextUtils.formatUsername(widget.otherUserName),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: Colors.grey.shade700),
            tooltip: 'Safety options',
            onSelected: (value) {
              switch (value) {
                case 'unmatch':
                  _confirmUnmatch();
                  break;
                case 'block':
                  _confirmBlock();
                  break;
                case 'report':
                  _showReportSheet();
                  break;
              }
            },
            itemBuilder: (context) => [
              if (_isMatchActive)
                const PopupMenuItem(value: 'unmatch', child: Text('Unmatch')),
              const PopupMenuItem(value: 'block', child: Text('Block')),
              const PopupMenuItem(value: 'report', child: Text('Report')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Match notification
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.pink.shade50, Colors.purple.shade50],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.pink.shade100),
            ),
            child: Row(
              children: [
                Icon(Icons.favorite, color: Colors.pink.shade400, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'You and ${TextUtils.formatUsername(widget.otherUserName)} liked each other!',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Messages list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _loadError != null
                    ? Center(
                        child: Text(_loadError!,
                            style: TextStyle(color: Colors.grey.shade600)))
                    : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _messages.length + (_isOtherUserTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isOtherUserTyping) {
                  // Show typing indicator at the end
                  return _buildTypingIndicator();
                }
                
                final message = _messages[index];
                final isCurrentUser = message.senderId == _currentUserId;
                // Messages are oldest-first, so compare with the previous one.
                final showTime = index == 0 ||
                    message.timestamp
                            .difference(_messages[index - 1].timestamp)
                            .inMinutes >
                        5;

                return Column(
                  children: [
                    if (showTime) _buildTimeHeader(message.timestamp),
                    _buildMessageBubble(message, isCurrentUser),
                  ],
                );
              },
            ),
          ),

          // Message composer (disabled once the match has ended)
          if (_isMatchActive)
            MessageComposer(
              onSendMessage: _sendMessage,
              controller: _messageController,
              onTextChanged: _onTextChanged,
            )
          else
            SafeArea(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: Text(
                  'This match has ended. You can no longer send messages.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          UserAvatar(photoUrl: widget.otherUserPhoto, radius: 16),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  child: Row(
                    children: [
                      for (int i = 0; i < 3; i++)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 2),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade500,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeHeader(DateTime timestamp) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        _formatTime(timestamp),
        style: TextStyle(
          fontSize: 12,
          color: Colors.grey.shade500,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message, bool isCurrentUser) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
            isCurrentUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isCurrentUser) ...[
            UserAvatar(photoUrl: widget.otherUserPhoto, radius: 12),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isCurrentUser ? Colors.pink.shade500 : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isCurrentUser ? 20 : 4),
                  bottomRight: Radius.circular(isCurrentUser ? 4 : 20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _buildMessageContent(message, isCurrentUser),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageContent(ChatMessage message, bool isCurrentUser) {
    // Only text messages exist today (image/voice aren't implemented), so
    // everything, including older placeholder messages, renders as text.
    return Text(
      message.content,
      style: TextStyle(
        color: isCurrentUser ? Colors.white : Colors.black87,
        fontSize: 16,
        height: 1.3,
      ),
    );
  }

  void _onTextChanged(String text) {
    if (text.isEmpty) {
      _stopTyping();
      return;
    }

    // Throttle: at most one "typing" write every 2 seconds instead of one per
    // keystroke.
    final now = DateTime.now();
    if (_lastTypingSentAt == null ||
        now.difference(_lastTypingSentAt!) > const Duration(seconds: 2)) {
      _lastTypingSentAt = now;
      ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, true);
    }

    // Stop the indicator after 3 seconds of inactivity.
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _stopTyping() {
    _typingTimer?.cancel();
    if (_lastTypingSentAt == null) return;
    _lastTypingSentAt = null;
    ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, false);
  }

  @override
  void dispose() {
    _stopTyping();
    _messagesSubscription?.cancel();
    _typingSubscription?.cancel();
    _matchSubscription?.cancel();
    _typingTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
