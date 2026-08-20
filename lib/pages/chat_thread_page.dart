import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_message.dart';
import '../services/chat_service.dart';
import '../widgets/message_composer.dart';
import '../utils/text_utils.dart';
import 'dart:async';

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
  bool _isOtherUserTyping = false;
  Timer? _typingTimer;
  Timer? _otherUserTypingTimeoutTimer;
  bool _isFirstLoad = true;
  String? _currentUserPhotoUrl;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    _markMessagesAsRead();
    _listenToTypingIndicator();
    _loadCurrentUserPhoto();
  }

  void _loadCurrentUserPhoto() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser.uid)
            .get();
        if (userDoc.exists && mounted) {
          final data = userDoc.data();
          if (data != null) {
            setState(() {
              _currentUserPhotoUrl = data['photoUrl'] ?? 
                  (data['photoUrls'] as List?)?.first?.toString();
            });
          }
        }
      } catch (e) {
        print('❌ Error loading current user photo: $e');
      }
    }
  }

  void _loadMessages() {
    // Set up real-time message listener
    _messagesSubscription = ChatService.getMessages(widget.matchId).listen(
      (messages) {
        setState(() {
          _messages = messages;
        });

        // Mark messages as read since we are actively looking at this screen
        _markMessagesAsRead();

        // Scroll to bottom
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            if (_isFirstLoad) {
              _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
              _isFirstLoad = false;
            } else {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          }
        });
      },
      onError: (error) {
        print('❌ Error loading messages: $error');
      },
    );
  }

  void _markMessagesAsRead() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      ChatService.markMessagesAsRead(widget.matchId, currentUser.uid);
    }
  }

  void _listenToTypingIndicator() {
    _typingSubscription = ChatService.getTypingIndicator(widget.matchId, widget.otherUserId).listen(
      (isTyping) {
        _otherUserTypingTimeoutTimer?.cancel();
        
        if (isTyping) {
          setState(() {
            _isOtherUserTyping = true;
          });
          
          // Automatically hide typing indicator after 5 seconds of no updates (typing decay)
          _otherUserTypingTimeoutTimer = Timer(const Duration(seconds: 5), () {
            if (mounted) {
              setState(() {
                _isOtherUserTyping = false;
              });
            }
          });
        } else {
          setState(() {
            _isOtherUserTyping = false;
          });
        }
      },
    );
  }

  Future<void> _sendMessage(String content, MessageType type) async {
    if (content.trim().isEmpty) return;

    // Clear the text field immediately for better UX
    _messageController.clear();

    // Stop typing indicator
    await ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, false);

    // Send the message
    final success = await ChatService.sendMessage(
      matchId: widget.matchId,
      receiverId: widget.otherUserId,
      message: content.trim(),
      type: type,
    );

    if (!success) {
      // Show error message if sending failed
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Failed to send message. Try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    // Scroll to bottom
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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
            CircleAvatar(
              radius: 20,
              backgroundImage: NetworkImage(widget.otherUserPhoto),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    TextUtils.formatUsername(widget.otherUserName),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  Text(
                    'Active now',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.videocam_outlined, color: Colors.grey.shade600),
            onPressed: () {
              // Mock video call
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Video call feature coming soon!')),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.phone_outlined, color: Colors.grey.shade600),
            onPressed: () {
              // Mock phone call
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Voice call feature coming soon!')),
              );
            },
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
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _messages.length + (_isOtherUserTyping ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _messages.length && _isOtherUserTyping) {
                  // Show typing indicator at the end
                  return _buildTypingIndicator();
                }
                
                final message = _messages[index];
                final currentUser = FirebaseAuth.instance.currentUser;
                final isCurrentUser = message.senderId == currentUser?.uid;
                final showTime = index == 0 ||
                    _messages[index - 1]
                            .timestamp
                            .difference(message.timestamp)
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

          // Message composer
          MessageComposer(
            onSendMessage: _sendMessage,
            controller: _messageController,
            onTextChanged: _onTextChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8, left: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundImage: NetworkImage(widget.otherUserPhoto),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < 3; i++)
                  AnimatedDot(delayMs: i * 200),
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
    final isImage = message.type == MessageType.image;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
            isCurrentUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isCurrentUser) ...[
            CircleAvatar(
              radius: 12,
              backgroundImage: NetworkImage(widget.otherUserPhoto),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: isImage 
                  ? const EdgeInsets.all(3) 
                  : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isImage 
                    ? Colors.white 
                    : (isCurrentUser ? Colors.pink.shade500 : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isCurrentUser ? 20 : 4),
                  bottomRight: Radius.circular(isCurrentUser ? 4 : 20),
                ),
                border: isImage ? Border.all(color: Colors.grey.shade200, width: 1) : null,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _buildMessageContent(message, isCurrentUser),
            ),
          ),
          if (isCurrentUser) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 12,
              backgroundColor: Colors.pink.shade100,
              backgroundImage: _currentUserPhotoUrl != null 
                  ? NetworkImage(_currentUserPhotoUrl!) 
                  : null,
              child: _currentUserPhotoUrl == null
                  ? Text(
                      'Y',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.pink.shade700,
                      ),
                    )
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessageContent(ChatMessage message, bool isCurrentUser) {
    switch (message.type) {
      case MessageType.text:
        return Text(
          message.content,
          style: TextStyle(
            color: isCurrentUser ? Colors.white : Colors.black87,
            fontSize: 16,
            height: 1.3,
          ),
        );
      case MessageType.image:
        return ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  opaque: false,
                  barrierColor: Colors.black,
                  pageBuilder: (context, _, __) => FullScreenImagePage(
                    imageUrl: message.content,
                    senderName: message.senderName,
                  ),
                ),
              );
            },
            child: Hero(
              tag: message.content,
              child: Image.network(
                message.content,
                width: 220,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    width: 220,
                    height: 160,
                    color: Colors.grey.shade100,
                    child: Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: Colors.pink,
                        strokeWidth: 2,
                      ),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 220,
                    height: 160,
                    color: Colors.grey.shade100,
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.broken_image_outlined, color: Colors.grey, size: 40),
                        SizedBox(height: 8),
                        Text(
                          'Image load failed',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      case MessageType.voice:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.play_arrow_rounded,
              color: isCurrentUser ? Colors.white : Colors.pink.shade500,
              size: 28,
            ),
            const SizedBox(width: 4),
            Container(
              width: 110,
              height: 24,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(15, (index) {
                  // Premium-looking mock wave visualizer bars!
                  final height = (index % 3 == 0 ? 16.0 : (index % 2 == 0 ? 10.0 : 6.0));
                  return Container(
                    width: 3,
                    height: height,
                    decoration: BoxDecoration(
                      color: isCurrentUser
                          ? Colors.white.withOpacity(0.6)
                          : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '0:12',
              style: TextStyle(
                color: isCurrentUser ? Colors.white70 : Colors.grey.shade600,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );
    }
  }

  void _onTextChanged(String text) {
    // Send typing indicator
    if (text.isNotEmpty) {
      ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, true);
      
      // Cancel previous timer
      _typingTimer?.cancel();
      
      // Set new timer to stop typing indicator after 2 seconds of inactivity
      _typingTimer = Timer(const Duration(seconds: 2), () {
        ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, false);
      });
    } else {
      ChatService.sendTypingIndicator(widget.matchId, widget.otherUserId, false);
      _typingTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _messagesSubscription?.cancel();
    _typingSubscription?.cancel();
    _typingTimer?.cancel();
    _otherUserTypingTimeoutTimer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}

// Custom animated dot fortyping indicator
class AnimatedDot extends StatefulWidget {
  final int delayMs;
  const AnimatedDot({super.key, required this.delayMs});

  @override
  State<AnimatedDot> createState() => _AnimatedDotState();
}

class _AnimatedDotState extends State<AnimatedDot> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _animation = Tween<double>(begin: 0.0, end: -8.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _animation.value),
          child: Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Colors.grey.shade500,
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

// Premium glassmorphic full screen image viewer
class FullScreenImagePage extends StatelessWidget {
  final String imageUrl;
  final String senderName;

  const FullScreenImagePage({
    super.key,
    required this.imageUrl,
    required this.senderName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.9),
      body: Stack(
        children: [
          // Immersive Zoomable Image
          Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Hero(
                tag: imageUrl,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
            ),
          ),

          // Top Header (Glossy glassmorphic bar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.only(top: 50, bottom: 16, left: 16, right: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.7),
                    Colors.transparent,
                  ],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Text(
                    'Shared by $senderName',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 48), // Spacer for centering title
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
