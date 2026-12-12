import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/like_request.dart';
import '../../models/match.dart';
import '../../services/chat_service.dart';
import '../../services/matches_service.dart';
import '../../services/requests_service.dart';
import '../../theme/theme.dart';
import '../../utils/profile_utils.dart';
import '../../utils/text_utils.dart';
import '../../utils/time_format.dart';
import '../../widgets/patra_nav_bar.dart';
import '../../widgets/requests_list.dart';
import '../../widgets/ui/ui.dart';
import '../../widgets/user_avatar.dart';
import '../chat_thread_page.dart';

/// The Messages tab: chats (new matches and conversations) and likes.
class Chat extends StatefulWidget {
  /// Switches to the swipe deck, offered from the empty states.
  final VoidCallback? onStartSwiping;

  const Chat({super.key, this.onStartSwiping});

  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> with SingleTickerProviderStateMixin {
  static const int _likesTab = 1;

  late final TabController _tabController =
      TabController(length: 2, vsync: this);
  final RequestsService _requestsService = RequestsService();

  List<LikeRequest> _requests = [];
  List<Match> _matches = [];
  bool _isLoadingRequests = true;
  bool _isLoadingMatches = true;
  bool _requestsFailed = false;
  bool _matchesFailed = false;

  StreamSubscription<List<LikeRequest>>? _requestsSubscription;
  StreamSubscription<List<Match>>? _matchesSubscription;

  String get _me => FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _listenToRequests();
    _listenToMatches();
  }

  @override
  void dispose() {
    _requestsSubscription?.cancel();
    _matchesSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _listenToRequests() {
    _requestsSubscription?.cancel();
    setState(() {
      _isLoadingRequests = true;
      _requestsFailed = false;
    });
    _requestsSubscription = _requestsService.watchPendingRequests().listen(
      (requests) {
        if (!mounted) return;
        setState(() {
          _requests = requests;
          _isLoadingRequests = false;
          _requestsFailed = false;
        });
      },
      onError: (Object error) {
        debugPrint('Error loading likes: $error');
        if (!mounted) return;
        setState(() {
          _isLoadingRequests = false;
          _requestsFailed = true;
        });
      },
    );
  }

  void _listenToMatches() {
    _matchesSubscription?.cancel();
    setState(() {
      _isLoadingMatches = true;
      _matchesFailed = false;
    });
    _matchesSubscription = MatchesService.getUserMatches().listen(
      (matches) {
        if (!mounted) return;
        setState(() {
          _matches = matches;
          _isLoadingMatches = false;
          _matchesFailed = false;
        });
      },
      onError: (Object error) {
        debugPrint('Error loading matches: $error');
        if (!mounted) return;
        setState(() {
          _isLoadingMatches = false;
          _matchesFailed = true;
        });
      },
    );
  }

  // A successful like back needs no message here: the match animation
  // celebrates it, and the card leaves the list.
  Future<bool> _accept(LikeRequest request) async {
    final ok = await _requestsService.accept(request);
    if (!ok && mounted) {
      AppSnackbar.error(context, "Couldn't like back. Try again.");
    }
    return ok;
  }

  Future<bool> _dismiss(LikeRequest request) async {
    final ok = await _requestsService.dismiss(request);
    if (!ok && mounted) {
      AppSnackbar.error(context, "Couldn't pass. Try again.");
    }
    return ok;
  }

  void _openChat(Match match) {
    final data = match.getOtherUserData(_me);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatThreadPage(
          matchId: match.id,
          otherUserId: match.getOtherUserId(_me),
          otherUserName: ProfileUtils.snapshotName(data),
          otherUserPhoto: ProfileUtils.snapshotPhoto(data),
        ),
      ),
    );
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Semantics(
          header: true,
          child: Text('Messages', style: context.text.displaySmall),
        ),
        toolbarHeight: 64,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: _SegmentedTabs(
            controller: _tabController,
            likesCount: _requests.length,
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildChatsTab(),
          _buildLikesTab(),
        ],
      ),
    );
  }

  Widget _buildLikesTab() {
    if (_isLoadingRequests) {
      return const AppSkeletonList(label: 'Loading likes');
    }
    if (_requestsFailed) {
      return AppErrorState(
        message: "We couldn't load your likes. Check your connection.",
        onRetry: _listenToRequests,
      );
    }
    return RequestsList(
      requests: _requests,
      onAccept: _accept,
      onDismiss: _dismiss,
      onStartSwiping: widget.onStartSwiping,
    );
  }

  Widget _buildChatsTab() {
    if (_isLoadingMatches) {
      return const AppSkeletonList(label: 'Loading chats');
    }
    if (_matchesFailed) {
      return AppErrorState(
        message: "We couldn't load your chats. Check your connection.",
        onRetry: _listenToMatches,
      );
    }
    if (_matches.isEmpty) {
      final hasLikes = _requests.isNotEmpty;
      return AppEmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No matches yet',
        message: hasLikes
            ? '${_requests.length} ${_requests.length == 1 ? 'person likes' : 'people like'} '
                'you. Like them back to start chatting.'
            : 'When you and someone like each other, you can chat here.',
        actionLabel: hasLikes
            ? 'See who likes you'
            : (widget.onStartSwiping == null ? null : 'Start swiping'),
        onAction: hasLikes
            ? () => _tabController.animateTo(_likesTab)
            : widget.onStartSwiping,
      );
    }

    // New matches have no messages yet; they get their own row on top.
    final newMatches = [
      for (final m in _matches)
        if ((m.lastMessage ?? '').isEmpty) m
    ];
    final conversations = [
      for (final m in _matches)
        if ((m.lastMessage ?? '').isNotEmpty) m
    ];

    return CustomScrollView(
      slivers: [
        if (newMatches.isNotEmpty) ...[
          const SliverToBoxAdapter(
            child: AppSectionHeader(
              title: 'New matches',
              subtitle: 'Say hi before they do',
              padding: EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 116,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen, vertical: AppSpacing.md),
                itemCount: newMatches.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.md),
                itemBuilder: (_, i) {
                  final match = newMatches[i];
                  final data = match.getOtherUserData(_me);
                  return _NewMatchAvatar(
                    name: TextUtils.formatUsername(
                        ProfileUtils.snapshotName(data)),
                    photoUrl: ProfileUtils.snapshotPhoto(data),
                    onTap: () => _openChat(match),
                  );
                },
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(
          child: AppSectionHeader(
            title: 'Conversations',
            padding: EdgeInsets.fromLTRB(
                AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
          ),
        ),
        if (conversations.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen, AppSpacing.sm, AppSpacing.screen, 0),
              child: Text(
                'No conversations yet. Tap a new match above to say hi.',
                style: context.text.bodyMedium
                    ?.copyWith(color: context.patra.textSecondary),
              ),
            ),
          )
        else
          SliverList.builder(
            itemCount: conversations.length,
            itemBuilder: (_, i) {
              final match = conversations[i];
              return _ConversationTile(
                key: ValueKey(match.id),
                match: match,
                me: _me,
                onTap: () => _openChat(match),
              );
            },
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: PatraNavBar.clearance(context)),
        ),
      ],
    );
  }
}

/// "Chats | Likes (3)" segmented control under the title.
class _SegmentedTabs extends StatelessWidget {
  final TabController controller;
  final int likesCount;

  const _SegmentedTabs({required this.controller, required this.likesCount});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: AppRadius.pillAll,
        ),
        child: TabBar(
          controller: controller,
          indicatorSize: TabBarIndicatorSize.tab,
          indicator: BoxDecoration(
            color: colors.surface,
            borderRadius: AppRadius.pillAll,
            boxShadow: AppShadows.card,
          ),
          labelColor: colors.onSurface,
          unselectedLabelColor: patra.textSecondary,
          labelStyle: context.text.titleSmall,
          unselectedLabelStyle: context.text.titleSmall,
          splashBorderRadius: AppRadius.pillAll,
          tabs: [
            const Tab(height: 40, text: 'Chats'),
            Tab(
              height: 40,
              child: Semantics(
                label: likesCount > 0 ? 'Likes, $likesCount new' : 'Likes',
                excludeSemantics: true,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Likes'),
                    if (likesCount > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      _CountPill(count: likesCount),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final int count;

  const _CountPill({required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minWidth: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: AppRadius.pillAll,
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textAlign: TextAlign.center,
        style: context.text.labelMedium?.copyWith(color: colors.onPrimary),
      ),
    );
  }
}

class _NewMatchAvatar extends StatelessWidget {
  final String name;
  final String photoUrl;
  final VoidCallback onTap;

  const _NewMatchAvatar({
    required this.name,
    required this.photoUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: 'New match, $name. Start a chat',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppColors.brandBright, AppColors.brand],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: UserAvatar(photoUrl: photoUrl, radius: 28),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A conversation row. Bold, with a count, while it has unread messages.
class _ConversationTile extends StatefulWidget {
  final Match match;
  final String me;
  final VoidCallback onTap;

  const _ConversationTile({
    super.key,
    required this.match,
    required this.me,
    required this.onTap,
  });

  @override
  State<_ConversationTile> createState() => _ConversationTileState();
}

class _ConversationTileState extends State<_ConversationTile> {
  // Created once, so rebuilds don't re-subscribe.
  late final Stream<int> _unread =
      ChatService.getUnreadMessageCount(widget.match.id, widget.me);

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    final data = match.getOtherUserData(widget.me);
    final name = TextUtils.formatUsername(ProfileUtils.snapshotName(data));
    final preview = match.lastMessage ?? '';
    final time = TimeFormat.short(match.lastMessageAt ?? match.matchedAt);
    final colors = context.colors;
    final patra = context.patra;
    final text = context.text;

    return StreamBuilder<int>(
      stream: _unread,
      builder: (context, snapshot) {
        final unread = snapshot.data ?? 0;
        final hasUnread = unread > 0;

        return Semantics(
          button: true,
          label: [
            name,
            if (hasUnread)
              '$unread unread ${unread == 1 ? 'message' : 'messages'}',
            preview,
            time,
          ].join(', '),
          excludeSemantics: true,
          child: InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  UserAvatar(
                      photoUrl: ProfileUtils.snapshotPhoto(data), radius: 28),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleMedium?.copyWith(
                                  fontWeight: hasUnread
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              time,
                              style: text.bodySmall?.copyWith(
                                color: hasUnread
                                    ? colors.primary
                                    : patra.textTertiary,
                                fontWeight: hasUnread ? FontWeight.w700 : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium?.copyWith(
                                  color: hasUnread
                                      ? colors.onSurface
                                      : patra.textSecondary,
                                  fontWeight:
                                      hasUnread ? FontWeight.w600 : null,
                                ),
                              ),
                            ),
                            if (hasUnread) ...[
                              const SizedBox(width: AppSpacing.sm),
                              _CountPill(count: unread),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
