import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chat_message.dart';
import '../models/user.dart' as user_model;
import '../services/chat_service.dart';
import '../theme/theme.dart';
import '../utils/firestore_logger.dart';
import '../utils/text_utils.dart';
import '../utils/time_format.dart';
import '../widgets/message_composer.dart';
import '../widgets/ui/ui.dart';
import '../widgets/user_avatar.dart';
import 'profile_modal.dart';

class ChatThreadPage extends StatefulWidget {
  /// The chat on screen, if any, so a push about it isn't shown on top.
  static String? openMatchId;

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

/// A message that failed to send, kept on screen with a retry.
class _FailedMessage {
  final String localId;
  final String content;
  final DateTime createdAt;

  _FailedMessage(this.localId, this.content) : createdAt = DateTime.now();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  /// Past this distance from the newest message, offer "jump to latest".
  static const double _jumpButtonAfter = 400;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _messageController = TextEditingController();
  final FocusNode _composerFocus = FocusNode();

  List<ChatMessage> _messages = [];
  final List<_FailedMessage> _failed = [];
  List<String> _otherInterests = const [];

  StreamSubscription<List<ChatMessage>>? _messagesSubscription;
  StreamSubscription<bool>? _typingSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _matchSubscription;

  bool _isOtherUserTyping = false;
  bool _isLoading = true;
  bool _isMatchActive = true;
  bool _loadFailed = false;
  bool _showJumpButton = false;
  Timer? _typingTimer;
  DateTime? _lastTypingSentAt;

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  String get _name => TextUtils.formatUsername(widget.otherUserName);

  @override
  void initState() {
    super.initState();
    ChatThreadPage.openMatchId = widget.matchId;
    _scrollController.addListener(_onScroll);
    _loadMessages();
    _listenToTypingIndicator();
    _listenToMatchStatus();
    _loadOtherInterests();
  }

  @override
  void dispose() {
    if (ChatThreadPage.openMatchId == widget.matchId) {
      ChatThreadPage.openMatchId = null;
    }
    _stopTyping();
    _messagesSubscription?.cancel();
    _typingSubscription?.cancel();
    _matchSubscription?.cancel();
    _typingTimer?.cancel();
    _messageController.dispose();
    _composerFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------- data ----------

  void _loadMessages() {
    _messagesSubscription?.cancel();
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    _messagesSubscription = ChatService.getMessages(widget.matchId).listen(
      (messages) {
        if (!mounted) return;
        setState(() {
          _messages = messages;
          _isLoading = false;
          _loadFailed = false;
        });
        // Mark incoming messages as read while the thread is open.
        if (messages.any((m) => m.senderId != _currentUserId && !m.isRead)) {
          ChatService.markMessagesAsRead(widget.matchId, _currentUserId);
        }
      },
      onError: (Object error) {
        debugPrint('Error loading messages: $error');
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _loadFailed = true;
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

  void _listenToTypingIndicator() {
    _typingSubscription =
        ChatService.getTypingIndicator(widget.matchId, widget.otherUserId)
            .listen(
      (isTyping) {
        if (!mounted || isTyping == _isOtherUserTyping) return;
        setState(() => _isOtherUserTyping = isTyping);
      },
      onError: (_) {},
    );
  }

  /// Their interests, for conversation starters. Optional: on failure the
  /// generic starters are enough.
  Future<void> _loadOtherInterests() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.otherUserId)
          .loggedGet();
      if (!mounted || !doc.exists) return;
      final user = user_model.User.fromSnap(doc);
      setState(() => _otherInterests = user.interests ?? const []);
    } catch (_) {}
  }

  // ---------- sending ----------

  Future<void> _sendMessage(String content, MessageType type) async {
    final text = content.trim();
    if (text.isEmpty || !_isMatchActive) return;
    _stopTyping();
    _jumpToLatest();

    final ok = await ChatService.sendMessage(
      matchId: widget.matchId,
      receiverId: widget.otherUserId,
      message: text,
      type: type,
    );
    if (!ok && mounted) {
      // Keep it on screen, marked as not sent, with a retry.
      setState(() => _failed.add(
          _FailedMessage('${DateTime.now().microsecondsSinceEpoch}', text)));
    }
  }

  void _retry(_FailedMessage message) {
    setState(() => _failed.remove(message));
    _sendMessage(message.content, MessageType.text);
  }

  void _onTextChanged(String text) {
    if (text.isEmpty) {
      _stopTyping();
      return;
    }
    // Throttle: at most one "typing" write every 2 seconds.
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

  /// Puts a conversation starter in the box, ready to edit or send.
  void _useStarter(String text) {
    _messageController.text = text;
    _messageController.selection =
        TextSelection.collapsed(offset: text.length);
    _composerFocus.requestFocus();
  }

  // ---------- scrolling ----------

  // The list is reversed: offset 0 is the newest message, so new messages
  // stay in view while the user is at the bottom, and reading history isn't
  // interrupted.
  void _onScroll() {
    final show = _scrollController.hasClients &&
        _scrollController.offset > _jumpButtonAfter;
    if (show != _showJumpButton) setState(() => _showJumpButton = show);
  }

  void _jumpToLatest() {
    if (!_scrollController.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(0,
          duration: AppDurations.slow, curve: Curves.easeOutCubic);
    }
  }

  // ---------- actions ----------

  void _openProfile() {
    ProfileModal.showForUserId(
      context,
      widget.otherUserId,
      matchId: widget.matchId,
      // Blocked from the profile: this conversation is over.
      onRemoved: () {
        if (mounted) Navigator.pop(context);
      },
    );
  }

  Future<void> _showMessageActions(ChatMessage message, bool mine) async {
    HapticFeedback.selectionClick();
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy text'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            if (!mine)
              ListTile(
                leading: Icon(Icons.flag_outlined,
                    color: Theme.of(context).colorScheme.error),
                title: Text('Report $_name',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
                onTap: () => Navigator.pop(context, 'report'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.content));
        if (mounted) AppSnackbar.show(context, 'Copied');
      case 'report':
        final blocked = await SafetyActions.report(context,
            userId: widget.otherUserId,
            userName: _name,
            matchId: widget.matchId);
        if (blocked && mounted) Navigator.pop(context);
    }
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: _Header(
          name: _name,
          photoUrl: widget.otherUserPhoto,
          isTyping: _isOtherUserTyping,
          onTap: _openProfile,
        ),
        actions: [
          SafetyMenuButton(
            userId: widget.otherUserId,
            userName: _name,
            matchId: widget.matchId,
            canUnmatch: _isMatchActive,
            // Unmatched or blocked: this conversation is over.
            onRemoved: () {
              if (mounted) Navigator.pop(context);
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(color: context.colors.outlineVariant),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildMessagesArea()),
          if (_isMatchActive)
            MessageComposer(
              controller: _messageController,
              focusNode: _composerFocus,
              hintText: 'Message $_name',
              onSendMessage: _sendMessage,
              onTextChanged: _onTextChanged,
            )
          else
            _MatchEndedNotice(name: _name),
        ],
      ),
    );
  }

  Widget _buildMessagesArea() {
    if (_isLoading) return const _MessagesSkeleton();
    if (_loadFailed) {
      return AppErrorState(
        message: "We couldn't load this conversation. Check your connection.",
        onRetry: _loadMessages,
      );
    }
    if (_messages.isEmpty && _failed.isEmpty) {
      return _EmptyConversation(
        name: _name,
        photoUrl: widget.otherUserPhoto,
        starters: _isMatchActive
            ? _ConversationStarters.build(_name, _otherInterests)
            : const [],
        onStarter: _useStarter,
        isTyping: _isOtherUserTyping,
      );
    }

    final entries = _buildEntries();
    return Stack(
      children: [
        ListView.builder(
          controller: _scrollController,
          reverse: true,
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.md),
          itemCount: entries.length,
          // Newest first, because the list is reversed.
          itemBuilder: (context, i) => entries[entries.length - 1 - i],
        ),
        Positioned(
          right: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: AnimatedScale(
            scale: _showJumpButton ? 1 : 0,
            duration: AppDurations.fast,
            child: AppCircleButton(
              icon: Icons.keyboard_arrow_down_rounded,
              tooltip: 'Jump to latest message',
              onPressed: _showJumpButton ? _jumpToLatest : null,
            ),
          ),
        ),
      ],
    );
  }

  /// Oldest-first list of rows: day separators, bubbles, failed messages,
  /// then the typing indicator.
  List<Widget> _buildEntries() {
    final entries = <Widget>[];
    final me = _currentUserId;
    final lastMineIndex = _messages.lastIndexWhere((m) => m.senderId == me);

    for (var i = 0; i < _messages.length; i++) {
      final message = _messages[i];
      final previous = i > 0 ? _messages[i - 1] : null;
      final next = i + 1 < _messages.length ? _messages[i + 1] : null;
      final mine = message.senderId == me;

      if (previous == null ||
          !TimeFormat.sameDay(previous.timestamp, message.timestamp)) {
        entries.add(_DaySeparator(label: TimeFormat.day(message.timestamp)));
      }

      // A "group" is a run from one sender with gaps under 5 minutes. Only
      // its last bubble gets the avatar, tail and time.
      final endsGroup = next == null ||
          next.senderId != message.senderId ||
          !TimeFormat.sameDay(next.timestamp, message.timestamp) ||
          next.timestamp.difference(message.timestamp).inMinutes >= 5;

      entries.add(_MessageBubble(
        key: ValueKey(message.id),
        content: message.content,
        mine: mine,
        endsGroup: endsGroup,
        caption: endsGroup
            ? [
                TimeFormat.clock(context, message.timestamp),
                if (mine && i == lastMineIndex && message.isRead) 'Seen',
              ].join(' · ')
            : null,
        avatarUrl: widget.otherUserPhoto,
        onLongPress: () => _showMessageActions(message, mine),
      ));
    }

    for (final failed in _failed) {
      entries.add(_MessageBubble(
        key: ValueKey('failed-${failed.localId}'),
        content: failed.content,
        mine: true,
        endsGroup: true,
        failed: true,
        caption: 'Not sent. Tap to retry',
        avatarUrl: widget.otherUserPhoto,
        onTap: () => _retry(failed),
        onLongPress: () => setState(() => _failed.remove(failed)),
      ));
    }

    if (_isOtherUserTyping) {
      entries.add(_TypingBubble(avatarUrl: widget.otherUserPhoto));
    }
    return entries;
  }
}

// ---------- header ----------

class _Header extends StatelessWidget {
  final String name;
  final String photoUrl;
  final bool isTyping;
  final VoidCallback onTap;

  const _Header({
    required this.name,
    required this.photoUrl,
    required this.isTyping,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    return Semantics(
      button: true,
      label: '$name${isTyping ? ', typing' : ''}. View profile',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.xs, horizontal: AppSpacing.xs),
          child: Row(
            children: [
              UserAvatar(photoUrl: photoUrl, radius: 20),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      isTyping ? 'typing…' : 'View profile',
                      maxLines: 1,
                      style: context.text.bodySmall?.copyWith(
                        color: isTyping
                            ? context.colors.primary
                            : patra.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- rows ----------

class _DaySeparator extends StatelessWidget {
  final String label;

  const _DaySeparator({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: context.colors.surfaceContainerHigh,
            borderRadius: AppRadius.pillAll,
          ),
          child: Text(
            label,
            style: context.text.labelMedium
                ?.copyWith(color: context.patra.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  static const double _avatarRadius = 14;

  final String content;
  final bool mine;
  final bool endsGroup;
  final bool failed;
  final String? caption;
  final String avatarUrl;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _MessageBubble({
    super.key,
    required this.content,
    required this.mine,
    required this.endsGroup,
    required this.avatarUrl,
    this.failed = false,
    this.caption,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    const r = Radius.circular(20);
    const tail = Radius.circular(6);

    final bg = mine
        ? (failed ? colors.primary.withValues(alpha: 0.6) : colors.primary)
        : colors.surfaceContainerHigh;
    final fg = mine ? colors.onPrimary : colors.onSurface;

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.75,
      ),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg - 2, vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.only(
          topLeft: r,
          topRight: r,
          bottomLeft: !mine && endsGroup ? tail : r,
          bottomRight: mine && endsGroup ? tail : r,
        ),
      ),
      child: Text(
        content,
        style: context.text.bodyLarge?.copyWith(color: fg, height: 1.35),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: endsGroup ? AppSpacing.md : 3),
      child: Column(
        crossAxisAlignment:
            mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment:
                mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!mine) ...[
                // Avatar only on the last bubble of a run; keep the space.
                endsGroup
                    ? UserAvatar(photoUrl: avatarUrl, radius: _avatarRadius)
                    : const SizedBox(width: _avatarRadius * 2),
                const SizedBox(width: AppSpacing.sm),
              ],
              if (failed) ...[
                Icon(Icons.error_outline_rounded,
                    size: 20, color: colors.error),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Semantics(
                  label: failed ? 'Not sent: $content' : null,
                  hint: failed ? 'Double tap to retry' : null,
                  button: failed,
                  child: GestureDetector(
                    onTap: onTap,
                    onLongPress: onLongPress,
                    child: bubble,
                  ),
                ),
              ),
            ],
          ),
          if (caption != null)
            Padding(
              padding: EdgeInsets.only(
                top: AppSpacing.xs,
                left: mine ? 0 : _avatarRadius * 2 + AppSpacing.sm,
              ),
              child: Text(
                caption!,
                style: context.text.bodySmall?.copyWith(
                  color: failed ? colors.error : patra.textTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  final String avatarUrl;

  const _TypingBubble({required this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Semantics(
        label: 'Typing',
        liveRegion: true,
        child: Row(
          children: [
            UserAvatar(photoUrl: avatarUrl, radius: 14),
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.md + 2),
              decoration: BoxDecoration(
                color: context.colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const _TypingDots(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three dots that rise in turn. Still when reduced motion is on.
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = context.patra.textSecondary;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Transform.translate(
                offset: Offset(0, _lift(i)),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _lift(int dot) {
    final t = (_controller.value - dot * 0.15) % 1.0;
    return t < 0.3 ? -4 * (1 - ((t / 0.15) - 1).abs()) : 0;
  }
}

// ---------- empty and ended states ----------

abstract final class _ConversationStarters {
  static List<String> build(String name, List<String> interests) {
    return [
      for (final interest in interests.take(2))
        'I saw you’re into ${interest.toLowerCase()}. How did you get into it?',
      'Hey $name! How’s your week going?',
      'What’s your favourite spot on campus?',
    ].take(3).toList();
  }
}

class _EmptyConversation extends StatelessWidget {
  final String name;
  final String photoUrl;
  final List<String> starters;
  final ValueChanged<String> onStarter;
  final bool isTyping;

  const _EmptyConversation({
    required this.name,
    required this.photoUrl,
    required this.starters,
    required this.onStarter,
    required this.isTyping,
  });

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    final colors = context.colors;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                  colors: [AppColors.brandBright, AppColors.brand]),
            ),
            child: UserAvatar(photoUrl: photoUrl, radius: 48),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'You matched with $name',
          textAlign: TextAlign.center,
          style: context.text.titleLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          isTyping
              ? '$name is typing…'
              : 'You both liked each other. Say hi!',
          textAlign: TextAlign.center,
          style: context.text.bodyMedium?.copyWith(color: patra.textSecondary),
        ),
        if (starters.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Need an opener? Tap one to edit and send.',
            textAlign: TextAlign.center,
            style: context.text.labelMedium?.copyWith(color: patra.textTertiary),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final starter in starters)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Material(
                color: colors.primaryContainer,
                borderRadius: AppRadius.mdAll,
                child: InkWell(
                  borderRadius: AppRadius.mdAll,
                  onTap: () => onStarter(starter),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            starter,
                            style: context.text.bodyMedium?.copyWith(
                                color: colors.onPrimaryContainer),
                          ),
                        ),
                        Icon(Icons.edit_outlined,
                            size: 18, color: colors.onPrimaryContainer),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _MatchEndedNotice extends StatelessWidget {
  final String name;

  const _MatchEndedNotice({required this.name});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLow,
        border:
            Border(top: BorderSide(color: context.colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Icon(Icons.heart_broken_outlined,
                  color: context.patra.textSecondary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'This match with $name has ended, so you can no longer '
                  'send messages.',
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.patra.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessagesSkeleton extends StatelessWidget {
  const _MessagesSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget bubble(double width, {bool mine = false}) => Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppSkeleton(
              width: width,
              height: 40,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );

    return AppSkeletonGroup(
      label: 'Loading messages',
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            bubble(180),
            bubble(120),
            bubble(220, mine: true),
            bubble(150),
            bubble(200, mine: true),
          ],
        ),
      ),
    );
  }
}
