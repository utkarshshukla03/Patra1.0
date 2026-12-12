import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/story.dart';
import '../models/story_map.dart';
import '../services/discover_feed_service.dart';
import '../services/like_service.dart';
import '../services/story_service.dart';
import '../utils/text_utils.dart';
import '../widgets/campus_story_map.dart';
import '../widgets/story_viewer.dart';
import '../widgets/user_avatar.dart';
import 'campus_map_page.dart';
import 'profile_modal.dart';
import 'story_camera_page.dart';

const _accent = Color(0xFFC2185B); // Colors.pink.shade700, as on Home
const _boostGold = Color(0xFFFFB300);

/// The Discover tab: campus stories, boosted profiles, the campus map and
/// people who just joined.
class DiscoveryPage extends StatefulWidget {
  const DiscoveryPage({super.key});

  @override
  State<DiscoveryPage> createState() => _DiscoveryPageState();
}

class _DiscoveryPageState extends State<DiscoveryPage> {
  DiscoverFeed? _feed;
  bool _loading = true;
  String? _error;

  StreamSubscription<List<Story>>? _storiesSub;
  List<Story> _stories = [];

  @override
  void initState() {
    super.initState();
    _storiesSub = StoryService.getActiveStories().listen(
      (stories) {
        if (mounted) setState(() => _stories = stories);
      },
      onError: (_) {},
    );
    _load();
  }

  @override
  void dispose() {
    _storiesSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _feed == null;
      _error = null;
    });
    try {
      final feed = await DiscoverFeedService.load();
      if (!mounted) return;
      setState(() {
        _feed = feed;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load Discover. Pull down to try again.';
        _loading = false;
      });
    }
  }

  Set<String> get _blocked => _feed?.blockedIds ?? const {};

  List<Story> get _visibleStories => [
        for (final s in _stories)
          if (!_blocked.contains(s.userId)) s
      ];

  // ---------- actions ----------

  void _openProfile(DiscoverProfile profile) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProfileModal(user: profile.user),
    );
  }

  Future<void> _like(DiscoverProfile profile, {bool superLike = false}) async {
    if (profile.liked || profile.matched) return;
    HapticFeedback.mediumImpact();
    setState(() => profile.liked = true);

    final ok = superLike
        ? await LikeService.sendSuperLike(profile.user.uid)
        : await LikeService.sendLike(profile.user.uid);
    if (!mounted) return;

    final name = TextUtils.formatUsername(profile.user.username);
    if (!ok) setState(() => profile.liked = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 2),
        backgroundColor:
            ok ? (superLike ? Colors.blue : Colors.green.shade600) : Colors.red,
        content: Text(ok
            ? 'You ${superLike ? 'super liked' : 'liked'} $name!'
            : 'Could not like $name. Try again.'),
      ));
  }

  void _openStories(List<UserStory> stories) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => StoryViewer(stories: stories),
    ));
  }

  void _addStory() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StoryCameraPage()),
    );
  }

  void _openMap() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CampusMapPage(hiddenUserIds: _blocked),
    ));
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFEFE),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: _accent,
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _header()),
              SliverToBoxAdapter(child: _storiesRow()),
              if (_loading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(color: _accent),
                  ),
                )
              else if (_error != null && _feed == null)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _message(Icons.wifi_off_rounded, _error!,
                      action: 'Retry', onAction: _load),
                )
              else ...[
                SliverToBoxAdapter(child: _boostedSection()),
                SliverToBoxAdapter(child: _mapCard()),
                SliverToBoxAdapter(
                  child: _sectionTitle(
                    'New on campus',
                    'Recently joined Patra',
                  ),
                ),
                _newOnCampusGrid(),
              ],
              // Room for the floating nav bar.
              const SliverToBoxAdapter(child: SizedBox(height: 130)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Discover',
            style: TextStyle(
              fontFamily: 'Ginger',
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0D0D0D),
            ),
          ),
          Text(
            "See who's around campus today",
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle, {Widget? leading}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0D0D0D),
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _message(IconData icon, String text,
      {String? action, VoidCallback? onAction}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 40, color: Colors.grey.shade400),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(backgroundColor: _accent),
              child: Text(action),
            ),
          ],
        ],
      ),
    );
  }

  // ---------- stories ----------

  Widget _storiesRow() {
    final groups = DiscoverFeedService.storiesByAuthor(_visibleStories);
    return SizedBox(
      height: 104,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        itemCount: groups.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          if (i == 0) {
            return _StoryBubble(
              label: 'Your story',
              onTap: _addStory,
              child: CircleAvatar(
                radius: 29,
                backgroundColor: Colors.pink.shade50,
                child: const Icon(Icons.add_rounded, color: _accent, size: 30),
              ),
            );
          }
          final group = groups[i - 1];
          return _StoryBubble(
            label: TextUtils.formatUsername(group.first.username),
            ringed: true,
            onTap: () => _openStories(group),
            child: UserAvatar(photoUrl: group.first.userPhoto, radius: 29),
          );
        },
      ),
    );
  }

  // ---------- boosted ----------

  Widget _boostedSection() {
    final boosted = _feed?.boosted ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Boosted',
          'Featured on campus right now',
          leading: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _boostGold.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bolt_rounded, color: _boostGold, size: 22),
          ),
        ),
        if (boosted.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bolt_rounded, color: _boostGold, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'No boosted profiles right now. Check back soon.',
                      style: TextStyle(color: Colors.grey.shade800),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SizedBox(
            height: 340,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: boosted.length,
              separatorBuilder: (_, __) => const SizedBox(width: 14),
              itemBuilder: (context, i) => _ProfileCard(
                profile: boosted[i],
                width: 240,
                large: true,
                onTap: () => _openProfile(boosted[i]),
                onLike: () => _like(boosted[i]),
                onSuperLike: () => _like(boosted[i], superLike: true),
              ),
            ),
          ),
      ],
    );
  }

  // ---------- map ----------

  Widget _mapCard() {
    final heatPoints = DiscoverFeedService.heatPoints(_visibleStories);
    final storyCount =
        heatPoints.fold<int>(0, (sum, point) => sum + point.storyCount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Campus map', 'Stories shared around campus'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GestureDetector(
            onTap: _openMap,
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 14,
                      offset: Offset(0, 6)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The preview isn't interactive; the whole card opens the map.
                  IgnorePointer(
                    child: CampusStoryMap(
                      heatPoints: heatPoints,
                      interactive: false,
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.center,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xCC000000)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            storyCount == 0
                                ? 'No stories yet today'
                                : '$storyCount ${storyCount == 1 ? 'story' : 'stories'} '
                                    'at ${heatPoints.length} '
                                    '${heatPoints.length == 1 ? 'spot' : 'spots'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.map_rounded, size: 16, color: _accent),
                              SizedBox(width: 6),
                              Text(
                                'Open map',
                                style: TextStyle(
                                  color: _accent,
                                  fontWeight: FontWeight.w700,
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
            ),
          ),
        ),
      ],
    );
  }

  // ---------- new on campus ----------

  Widget _newOnCampusGrid() {
    final people = _feed?.newOnCampus ?? const [];
    if (people.isEmpty) {
      return SliverToBoxAdapter(
        child: _message(
          Icons.people_outline_rounded,
          "You've seen everyone who joined recently.\nCheck back later.",
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => _ProfileCard(
            profile: people[i],
            onTap: () => _openProfile(people[i]),
            onLike: () => _like(people[i]),
          ),
          childCount: people.length,
        ),
      ),
    );
  }
}

/// Avatar with a label under it; [ringed] adds the unseen-story ring.
class _StoryBubble extends StatelessWidget {
  final Widget child;
  final String label;
  final bool ringed;
  final VoidCallback onTap;

  const _StoryBubble({
    required this.child,
    required this.label,
    required this.onTap,
    this.ringed = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 68,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: ringed
                    ? const LinearGradient(
                        colors: [Color(0xFFE91E63), Color(0xFFFF9800)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                border: ringed
                    ? null
                    : Border.all(color: Colors.pink.shade100, width: 1.5),
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: child,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
          ],
        ),
      ),
    );
  }
}

/// Photo card for a profile: name, age, bio (large only), and like actions.
class _ProfileCard extends StatelessWidget {
  final DiscoverProfile profile;
  final double? width;
  final bool large;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback? onSuperLike;

  const _ProfileCard({
    required this.profile,
    required this.onTap,
    required this.onLike,
    this.onSuperLike,
    this.width,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final user = profile.user;
    final name = TextUtils.formatUsername(user.username);
    final age = user.ageLabel;
    final interests = user.interests ?? const <String>[];

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(large ? 26 : 20),
          color: Colors.pink.shade50,
          border: profile.boosted
              ? Border.all(color: _boostGold, width: 2.5)
              : null,
          boxShadow: const [
            BoxShadow(
                color: Colors.black12, blurRadius: 12, offset: Offset(0, 5)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              user.primaryPhotoUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(Icons.person_rounded,
                  size: 64, color: Colors.pink.shade200),
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : Container(color: Colors.pink.shade50),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(0, 0.1),
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xDD000000)],
                ),
              ),
            ),
            if (profile.boosted || profile.matched)
              Positioned(
                top: 12,
                left: 12,
                child: _Badge(
                  icon: profile.matched
                      ? Icons.favorite_rounded
                      : Icons.bolt_rounded,
                  label: profile.matched ? 'Matched' : 'Boosted',
                  color: profile.matched ? _accent : _boostGold,
                ),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    age.isEmpty ? name : '$name, $age',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: large ? 22 : 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (large && (user.bio ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      user.bio!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13, height: 1.3),
                    ),
                  ],
                  if (large && interests.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final interest in interests.take(3))
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              interest,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (!profile.matched) ...[
                    SizedBox(height: large ? 12 : 8),
                    Row(
                      children: [
                        Expanded(
                          child: _LikeButton(
                            liked: profile.liked,
                            compact: !large,
                            onTap: onLike,
                          ),
                        ),
                        if (large && onSuperLike != null && !profile.liked) ...[
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.white,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: 'Super like',
                              onPressed: onSuperLike,
                              icon: const Icon(Icons.star_rounded,
                                  color: Colors.blue),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LikeButton extends StatelessWidget {
  final bool liked;
  final bool compact;
  final VoidCallback onTap;

  const _LikeButton({
    required this.liked,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: compact ? 34 : 44,
      child: FilledButton.icon(
        onPressed: liked ? null : onTap,
        icon: Icon(
          liked ? Icons.check_rounded : Icons.favorite_rounded,
          size: compact ? 16 : 20,
        ),
        label: Text(liked ? 'Liked' : 'Like'),
        style: FilledButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.25),
          disabledForegroundColor: Colors.white,
          padding: EdgeInsets.zero,
          textStyle: TextStyle(
            fontSize: compact ? 13 : 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Badge({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
