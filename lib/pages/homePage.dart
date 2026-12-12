import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';

import '../models/user.dart' as user_model;
import '../pages/profile_modal.dart';
import '../services/discovery_service.dart';
import '../services/like_service.dart';
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import '../widgets/patra_nav_bar.dart';
import '../widgets/swipe_card.dart';
import '../widgets/ui/ui.dart';

/// The Home tab: the swipe deck.
class HomePage extends StatefulWidget {
  /// Switches to the Discover tab, offered when the deck runs out.
  final VoidCallback? onExploreDiscover;

  const HomePage({super.key, this.onExploreDiscover});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // The ML recommendation service isn't deployed yet (see PROJECT_STATUS.md),
  // so the feed comes straight from Firestore.
  final DiscoveryService _discoveryService = DiscoveryService();
  final CardSwiperController _controller = CardSwiperController();

  List<user_model.User> _users = [];
  bool _isLoading = true;
  String? _error;

  /// Forces a fresh CardSwiper for each new batch.
  int _deckVersion = 0;

  /// Index of the card on top of the deck.
  int _topIndex = 0;

  /// People removed by a block: their card leaves the deck without a pass
  /// being recorded.
  final Set<String> _removedIds = {};

  bool get _hasCard =>
      !_isLoading && _error == null && _topIndex < _users.length;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({bool reset = true}) async {
    if (reset) _discoveryService.reset();
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await _discoveryService.nextBatch(count: 20);
      if (!mounted) return;
      setState(() {
        _users = data.map((d) => user_model.User.fromMap(d)).toList();
        _topIndex = 0;
        _deckVersion++;
        _isLoading = false;
      });
      _precacheAround(0);
    } catch (e) {
      debugPrint('Failed to load users: $e');
      if (!mounted) return;
      setState(() {
        _error = "We couldn't load profiles. Check your connection and "
            'try again.';
        _isLoading = false;
      });
    }
  }

  /// Warms the image cache for the top card's photos and the next card's
  /// first photo, so swiping doesn't flash an empty card.
  void _precacheAround(int index) {
    void warm(String url) => precacheImage(NetworkImage(url), context,
        onError: (_, __) {});

    if (index < _users.length) {
      SwipeCard.photosOf(_users[index]).take(2).forEach(warm);
    }
    if (index + 1 < _users.length) {
      SwipeCard.photosOf(_users[index + 1]).take(1).forEach(warm);
    }
  }

  bool _onSwipe(
    int previousIndex,
    int? currentIndex,
    CardSwiperDirection direction,
  ) {
    setState(() => _topIndex = currentIndex ?? _users.length);
    _precacheAround(_topIndex);
    _recordSwipe(previousIndex, direction);
    return true;
  }

  Future<void> _recordSwipe(int index, CardSwiperDirection direction) async {
    if (index < 0 || index >= _users.length) return;
    final user = _users[index];
    _discoveryService.markSeen(user.uid);
    if (_removedIds.remove(user.uid)) return;

    final bool ok = switch (direction) {
      CardSwiperDirection.top => await LikeService.sendSuperLike(user.uid),
      CardSwiperDirection.right => await LikeService.sendLike(user.uid),
      CardSwiperDirection.left => await LikeService.sendDislike(user.uid),
      _ => true,
    };

    // Successful swipes need no message: the card leaving says it all.
    if (!ok && mounted) {
      AppSnackbar.error(
        context,
        "Couldn't save your swipe on "
        '${TextUtils.formatUsername(user.username)}. Check your connection.',
      );
    }
  }

  void _onDeckEnd() {
    if (_discoveryService.hasMore) {
      _loadUsers(reset: false);
    } else if (mounted) {
      setState(() => _users = []);
    }
  }

  void _swipe(CardSwiperDirection direction) {
    if (!_hasCard) return;
    HapticFeedback.mediumImpact();
    _controller.swipe(direction);
  }

  /// After a block from the card's menu: send the card away.
  void _removeTopCard(user_model.User user) {
    _removedIds.add(user.uid);
    _controller.swipe(CardSwiperDirection.left);
  }

  /// The full profile, opened from the top card, with the same actions as
  /// the buttons under the deck.
  void _showUserProfile(user_model.User user) {
    ProfileModal.show(
      context,
      user: user,
      onPass: () => _swipe(CardSwiperDirection.left),
      onSuperLike: () => _swipe(CardSwiperDirection.top),
      onLike: () => _swipe(CardSwiperDirection.right),
      onRemoved: () => _removeTopCard(user),
    );
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final showDeckChrome = _error == null && (_isLoading || _users.isNotEmpty);

    return Scaffold(
      body: SafeArea(
        // The bottom is the floating nav bar; leave room for it below.
        bottom: false,
        child: Column(
          children: [
            const _Header(),
            Expanded(child: _buildBody()),
            if (showDeckChrome) _buildActions(),
            SizedBox(height: PatraNavBar.clearance(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Padding(
        padding: _deckPadding,
        child: AppSkeletonGroup(
          label: 'Finding people on campus',
          child: AppSkeleton(borderRadius: AppRadius.xlAll),
        ),
      );
    }

    if (_error != null) {
      return AppErrorState(
        title: "Can't load profiles",
        message: _error!,
        onRetry: () => _loadUsers(),
      );
    }

    if (_users.isEmpty) {
      return AppEmptyState(
        icon: Icons.people_outline_rounded,
        title: "You're all caught up",
        message: "You've seen everyone on campus for now. New people join "
            'every day, so check back soon.',
        actionLabel:
            widget.onExploreDiscover == null ? null : 'Explore Discover',
        onAction: widget.onExploreDiscover,
        secondaryActionLabel: 'Refresh',
        onSecondaryAction: () => _loadUsers(),
      );
    }

    return CardSwiper(
      key: ValueKey(_deckVersion),
      controller: _controller,
      cardsCount: _users.length,
      numberOfCardsDisplayed: _users.length < 2 ? _users.length : 2,
      padding: _deckPadding,
      backCardOffset: const Offset(0, 14),
      scale: 0.95,
      isLoop: false,
      onSwipe: _onSwipe,
      onEnd: _onDeckEnd,
      // left = pass, right = like, up = super like
      allowedSwipeDirection: const AllowedSwipeDirection.only(
        left: true,
        right: true,
        up: true,
      ),
      cardBuilder: (context, index, horizontalPercent, verticalPercent) {
        final user = _users[index];
        return SwipeCard(
          key: ValueKey(user.uid),
          user: user,
          boosted: _discoveryService.isBoosted(user.uid),
          isFront: index == _topIndex,
          horizontalPercent: horizontalPercent,
          verticalPercent: verticalPercent,
          onOpenProfile: () => _showUserProfile(user),
          onRemoved: () => _removeTopCard(user),
        );
      },
    );
  }

  static const EdgeInsets _deckPadding =
      EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 18);

  Widget _buildActions() {
    final patra = context.patra;
    final enabled = _hasCard;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppCircleButton(
            icon: Icons.close_rounded,
            tooltip: 'Pass',
            color: patra.pass,
            size: 64,
            onPressed:
                enabled ? () => _swipe(CardSwiperDirection.left) : null,
          ),
          const SizedBox(width: AppSpacing.xl),
          AppCircleButton(
            icon: Icons.star_rounded,
            tooltip: 'Super like',
            color: patra.superLike,
            size: 52,
            onPressed: enabled ? () => _swipe(CardSwiperDirection.top) : null,
          ),
          const SizedBox(width: AppSpacing.xl),
          AppCircleButton(
            icon: Icons.favorite_rounded,
            tooltip: 'Like',
            color: patra.like,
            size: 64,
            onPressed:
                enabled ? () => _swipe(CardSwiperDirection.right) : null,
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Image.asset(
              'assets/Patra_logo.png',
              width: 32,
              height: 32,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.favorite_rounded,
                size: 32,
                color: context.colors.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Semantics(
            header: true,
            child: Text('Patra', style: context.text.displaySmall),
          ),
        ],
      ),
    );
  }
}
