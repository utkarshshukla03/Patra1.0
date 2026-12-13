import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/story.dart';
import '../models/story_map.dart';
import '../services/discover_feed_service.dart';
import '../services/like_service.dart';
import '../services/story_service.dart';
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import '../widgets/boost_card.dart';
import '../widgets/campus_story_map.dart';
import '../widgets/patra_nav_bar.dart';
import '../widgets/story_viewer.dart';
import '../widgets/ui/ui.dart';
import '../widgets/user_avatar.dart';
import 'campus_map_page.dart';
import 'profile_modal.dart';
import 'story_camera_page.dart';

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
  bool _failed = false;

  StreamSubscription<List<Story>>? _storiesSub;
  StreamSubscription<Set<String>>? _seenSub;
  List<Story> _stories = [];
  Set<String> _seen = const {};
  String? _uid;

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid;
    _storiesSub = StoryService.getActiveStories().listen(
      (stories) {
        if (mounted) setState(() => _stories = stories);
      },
      onError: (_) {},
    );
    _seenSub = StoryService.viewedStoryIds().listen(
      (seen) {
        if (mounted) setState(() => _seen = seen);
      },
      onError: (_) {},
    );
    _load();
  }

  @override
  void dispose() {
    _storiesSub?.cancel();
    _seenSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _feed == null;
      _failed = false;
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
        _failed = true;
        _loading = false;
      });
      // Keep showing what we had; just say the refresh failed.
      if (_feed != null) {
        AppSnackbar.error(context, 'Couldn\'t refresh Discover. Try again.');
      }
    }
  }

  Set<String> get _blocked => _feed?.blockedIds ?? const {};

  List<Story> get _visibleStories => [
        for (final s in _stories)
          if (!_blocked.contains(s.userId)) s
      ];

  // ---------- actions ----------

  void _openProfile(DiscoverProfile profile) {
    final canLike = !profile.liked && !profile.matched;
    ProfileModal.show(
      context,
      user: profile.user,
      onLike: canLike ? () => _like(profile) : null,
      onSuperLike: canLike ? () => _like(profile, superLike: true) : null,
      // Blocked: reload so they disappear from every section.
      onRemoved: _load,
    );
  }

  Future<void> _like(DiscoverProfile profile, {bool superLike = false}) async {
    if (profile.liked || profile.matched) return;
    HapticFeedback.mediumImpact();
    // The button turning into "Liked" is the confirmation.
    setState(() => profile.liked = true);

    final ok = superLike
        ? await LikeService.sendSuperLike(profile.user.uid)
        : await LikeService.sendLike(profile.user.uid);
    if (!mounted || ok) return;

    setState(() => profile.liked = false);
    final name = TextUtils.formatUsername(profile.user.username);
    AppSnackbar.error(context, 'Couldn\'t like $name. Try again.');
  }

  /// Plays [group], then carries on through [row] (everyone after them in
  /// the stories row), like other story apps.
  void _openStories(List<UserStory> group, {List<List<UserStory>>? row}) {
    HapticFeedback.lightImpact();
    final groups = row ?? [group];
    final start = groups.indexOf(group);
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => StoryViewer(
        groups: groups,
        initialGroupIndex: start < 0 ? 0 : start,
        initialStoryIndex: DiscoverFeedService.firstUnseen(group),
        viewerId: _uid,
        onAuthorRemoved: (_) => _load(),
      ),
    ));
  }

  void _addStory() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const StoryCameraPage()),
    );
  }

  Future<void> _onYourStoryTap(List<UserStory>? mine) async {
    if (mine == null) {
      _addStory();
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle_outline_rounded),
              title: const Text('View your story'),
              onTap: () => Navigator.pop(context, 'view'),
            ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline_rounded),
              title: const Text('Add to your story'),
              onTap: () => Navigator.pop(context, 'add'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'view') _openStories(mine);
    if (action == 'add') _addStory();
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
    final groups = DiscoverFeedService.storiesByAuthor(
      _visibleStories,
      seen: _seen,
    );
    List<UserStory>? mine;
    for (final g in groups) {
      if (g.first.userId == _uid) mine = g;
    }
    final others = [
      for (final g in groups)
        if (g.first.userId != _uid) g
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Semantics(
          header: true,
          child: Text('Discover', style: context.text.displaySmall),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: StoriesRow(
                mine: mine,
                others: others,
                onYourStory: () => _onYourStoryTap(mine),
                onOpen: (group) => _openStories(group, row: others),
              ),
            ),
            if (_loading)
              const SliverToBoxAdapter(child: _DiscoverSkeleton())
            else if (_failed && _feed == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppErrorState(
                  message: 'We couldn\'t load Discover. Check your '
                      'connection and try again.',
                  onRetry: _load,
                ),
              )
            else ...[
              SliverToBoxAdapter(child: _boostedSection()),
              SliverToBoxAdapter(child: _mapCard()),
              const SliverToBoxAdapter(
                child: AppSectionHeader(
                  title: 'New on campus',
                  subtitle: 'Recently joined Patra',
                ),
              ),
              _newOnCampusGrid(),
            ],
            // Room for the floating nav bar.
            SliverToBoxAdapter(
              child: SizedBox(
                  height: PatraNavBar.clearance(context) + AppSpacing.lg),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- boosted ----------

  Widget _boostedSection() {
    return BoostedSection(
      profiles: _feed?.boosted ?? const [],
      onOpen: _openProfile,
      onLike: _like,
      onSuperLike: (p) => _like(p, superLike: true),
    );
  }

  // ---------- map ----------

  Widget _mapCard() {
    final heatPoints = DiscoverFeedService.heatPoints(_visibleStories);
    final storyCount =
        heatPoints.fold<int>(0, (sum, point) => sum + point.storyCount);
    final summary = storyCount == 0
        ? 'No stories on the map yet today'
        : '$storyCount ${storyCount == 1 ? 'story' : 'stories'} at '
            '${heatPoints.length} ${heatPoints.length == 1 ? 'spot' : 'spots'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader(
          title: 'Campus map',
          subtitle: 'Stories shared around campus',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Semantics(
            button: true,
            label: 'Campus map. $summary. Opens the map',
            excludeSemantics: true,
            child: Container(
              height: 200,
              decoration: const BoxDecoration(
                borderRadius: AppRadius.lgAll,
                boxShadow: AppShadows.card,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                child: InkWell(
                  onTap: _openMap,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The preview isn't interactive; the card opens the map.
                      IgnorePointer(
                        child: CampusStoryMap(
                          heatPoints: heatPoints,
                          interactive: false,
                        ),
                      ),
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.center,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                context.patra.photoScrim,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: AppSpacing.lg,
                        right: AppSpacing.lg,
                        bottom: AppSpacing.md,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                summary,
                                style: context.text.titleSmall
                                    ?.copyWith(color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            const AppTag(
                              label: 'Open map',
                              icon: Icons.map_rounded,
                              onPhoto: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: AppEmptyState(
            icon: Icons.people_outline_rounded,
            title: 'You\'re all caught up',
            message: 'You\'ve seen everyone who joined recently. New people '
                'show up here as they join.',
            actionLabel: 'Refresh',
            onAction: _load,
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisSpacing: AppSpacing.md,
          crossAxisSpacing: AppSpacing.md,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => DiscoverProfileCard(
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

/// "Your story" followed by everyone else's, unwatched first. A pink ring
/// means something new; a grey ring means you've seen it all.
class StoriesRow extends StatelessWidget {
  final List<UserStory>? mine;
  final List<List<UserStory>> others;
  final VoidCallback onYourStory;
  final ValueChanged<List<UserStory>> onOpen;

  const StoriesRow({
    super.key,
    required this.mine,
    required this.others,
    required this.onYourStory,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final mine = this.mine;
    // Room for two lines of label at large text sizes.
    final height = 96 + 20 * MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
        itemCount: others.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, i) {
          if (i == 0) {
            return StoryBubble(
              label: 'Your story',
              semanticLabel: mine == null
                  ? 'Add to your story'
                  : 'Your story. Opens options',
              ring: mine == null ? StoryRing.none : StoryRing.seen,
              showAdd: true,
              onTap: onYourStory,
              child: mine == null
                  ? CircleAvatar(
                      radius: 30,
                      backgroundColor: context.colors.primaryContainer,
                      child: Icon(Icons.add_rounded,
                          color: context.colors.primary, size: 30),
                    )
                  : UserAvatar(photoUrl: mine.first.userPhoto, radius: 30),
            );
          }
          final group = others[i - 1];
          final name = TextUtils.formatUsername(group.first.username);
          final unseen = group.any((s) => !s.isViewed);
          return StoryBubble(
            label: name,
            semanticLabel: '$name\'s story${unseen ? ', new' : ''}',
            ring: unseen ? StoryRing.unseen : StoryRing.seen,
            onTap: () => onOpen(group),
            child: UserAvatar(photoUrl: group.first.userPhoto, radius: 30),
          );
        },
      ),
    );
  }
}

enum StoryRing { none, unseen, seen }

/// Avatar with a story ring and a name under it.
class StoryBubble extends StatelessWidget {
  final Widget child;
  final String label;
  final String semanticLabel;
  final StoryRing ring;

  /// Small "+" badge, for your own bubble.
  final bool showAdd;
  final VoidCallback onTap;

  const StoryBubble({
    super.key,
    required this.child,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.ring = StoryRing.unseen,
    this.showAdd = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.mdAll,
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: ring == StoryRing.unseen
                          ? const LinearGradient(
                              colors: [AppColors.brandBright, AppColors.boost],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      border: ring == StoryRing.unseen
                          ? null
                          : Border.all(
                              color: ring == StoryRing.seen
                                  ? colors.outline
                                  : colors.outlineVariant,
                              width: 2,
                            ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: child,
                    ),
                  ),
                  if (showAdd && ring != StoryRing.none)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.surface, width: 2),
                        ),
                        child: Icon(Icons.add_rounded,
                            size: 14, color: colors.onPrimary),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.text.labelSmall?.copyWith(
                  color: ring == StoryRing.unseen
                      ? colors.onSurface
                      : context.patra.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo card for a profile: name, age, bio and interests (large only),
/// and a like action.
/// "Boosted" on Discover: profiles featured right now, or, when there are
/// none, the user's own Boost card.
///
/// The card shows the right state (Boost now, the countdown while boosted,
/// or when the next free boost is ready), so it never asks someone who is
/// already boosted to boost. [emptyChild] replaces it, for tests.
class BoostedSection extends StatelessWidget {
  final List<DiscoverProfile> profiles;
  final ValueChanged<DiscoverProfile> onOpen;
  final ValueChanged<DiscoverProfile> onLike;
  final ValueChanged<DiscoverProfile> onSuperLike;
  final Widget emptyChild;

  const BoostedSection({
    super.key,
    required this.profiles,
    required this.onOpen,
    required this.onLike,
    required this.onSuperLike,
    this.emptyChild = const BoostCard(),
  });

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: 'Boosted',
          subtitle: profiles.isEmpty
              ? 'No one\'s featured right now'
              : 'Featured on campus right now',
          leading: ExcludeSemantics(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: patra.boost,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.bolt_rounded, color: patra.onBoost, size: 22),
            ),
          ),
        ),
        if (profiles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
            child: emptyChild,
          )
        else
          SizedBox(
            height: 340,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              itemCount: profiles.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, i) => DiscoverProfileCard(
                profile: profiles[i],
                width: 240,
                large: true,
                onTap: () => onOpen(profiles[i]),
                onLike: () => onLike(profiles[i]),
                onSuperLike: () => onSuperLike(profiles[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class DiscoverProfileCard extends StatelessWidget {
  final DiscoverProfile profile;
  final double? width;
  final bool large;
  final VoidCallback onTap;
  final VoidCallback onLike;
  final VoidCallback? onSuperLike;

  const DiscoverProfileCard({
    super.key,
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
    final title = age.isEmpty ? name : '$name, $age';
    final interests = user.interests ?? const <String>[];
    final bio = (user.bio ?? '').trim();
    final patra = context.patra;

    final status = [
      if (profile.boosted) 'Boosted',
      if (profile.matched) 'Matched',
      if (profile.liked && !profile.matched) 'Liked',
    ];

    final Widget? action = profile.matched
        ? null
        : large
            ? Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: profile.liked ? 'Liked' : 'Like',
                      icon: profile.liked
                          ? Icons.check_rounded
                          : Icons.favorite_rounded,
                      size: AppButtonSize.small,
                      onPressed: profile.liked ? null : onLike,
                    ),
                  ),
                  if (onSuperLike != null && !profile.liked) ...[
                    const SizedBox(width: AppSpacing.sm),
                    AppCircleButton(
                      icon: Icons.star_rounded,
                      tooltip: 'Super like $name',
                      color: patra.superLike,
                      elevated: false,
                      onPressed: onSuperLike,
                    ),
                  ],
                ],
              )
            : AppCircleButton(
                icon: profile.liked
                    ? Icons.check_rounded
                    : Icons.favorite_rounded,
                tooltip: profile.liked ? 'You liked $name' : 'Like $name',
                color: patra.like,
                elevated: false,
                onPressed: profile.liked ? null : onLike,
              );

    return AppPhotoCard(
      imageUrl: user.primaryPhotoUrl,
      semanticLabel: [title, ...status, 'Opens profile'].join('. '),
      width: width,
      highlighted: profile.boosted,
      onTap: onTap,
      topLeft: profile.matched
          ? const AppBadge.matched()
          : profile.boosted
              ? const AppBadge.boosted()
              : null,
      bottom: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        context.text.titleLarge?.copyWith(color: Colors.white),
                  ),
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    bio,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall
                        ?.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ],
                if (interests.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  ExcludeSemantics(
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final interest in interests.take(3))
                          AppTag(label: interest, onPhoto: true),
                      ],
                    ),
                  ),
                ],
                if (action != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  action,
                ],
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: ExcludeSemantics(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium
                          ?.copyWith(color: Colors.white),
                    ),
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  action,
                ],
              ],
            ),
    );
  }
}

class _DiscoverSkeleton extends StatelessWidget {
  const _DiscoverSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppSkeletonGroup(
      label: 'Loading Discover',
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppSkeleton.line(width: 120, height: 20),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 300,
              child: Row(
                children: [
                  for (var i = 0; i < 2; i++) ...[
                    if (i > 0) const SizedBox(width: AppSpacing.md),
                    const Expanded(child: AppSkeleton()),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const AppSkeleton.line(width: 140, height: 20),
            const SizedBox(height: AppSpacing.md),
            const AppSkeleton(height: 200),
          ],
        ),
      ),
    );
  }
}
