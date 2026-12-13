import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../models/story_map.dart';
import '../pages/profile_modal.dart';
import '../services/story_service.dart';
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import 'story_glass.dart';
import 'ui/ui.dart';
import 'user_avatar.dart';

/// Full-screen viewer for stories, oldest first, one person after another.
///
/// Pass one person's [stories], or several people's [groups] to play them
/// in a row: after someone's last story the next person starts at their
/// first unseen story, and the viewer closes after the last person.
///
/// - Tap the right side (or anywhere but the left third) for the next
///   story, the left third for the previous one (going back past someone's
///   first story shows the previous person's last). Swipe left or right to
///   skip to the next or previous person. Hold to pause. Swipe down to
///   close.
/// - The timer waits for each photo to load, and pauses while a sheet or
///   dialog is open.
/// - With a screen reader on, stories don't advance by themselves; "Next
///   story" and "Previous story" are offered as actions.
/// - Your own stories show how many people saw them and can be deleted. Someone
///   else's show their profile, Report and Block.
class StoryViewer extends StatefulWidget {
  /// Splits [stories] into one list per author, keeping their order.
  static List<List<UserStory>> groupByAuthor(List<UserStory> stories) {
    final byAuthor = <String, List<UserStory>>{};
    for (final story in stories) {
      byAuthor.putIfAbsent(story.userId, () => []).add(story);
    }
    return byAuthor.values.toList();
  }

  /// One person's stories. Ignored when [groups] is set.
  final List<UserStory> stories;

  /// Several people's stories, one list per person, played in order.
  final List<List<UserStory>>? groups;

  /// Which of [groups] to start with.
  final int initialGroupIndex;

  /// Which story to start on in the first person's stories.
  final int initialStoryIndex;

  /// The signed-in user. Defaults to the Firebase user; tests pass one.
  final String? viewerId;

  /// Runs with the author's id after they were blocked from here. The
  /// viewer moves on to the next person, or closes if there's no one left.
  final ValueChanged<String>? onAuthorRemoved;

  /// Deletes one of your stories. Defaults to [StoryService.deleteStory].
  final Future<bool> Function(UserStory story)? deleteStory;

  /// Records that a story was watched. Defaults to
  /// [StoryService.markStoryAsViewed].
  final void Function(String storyId)? markViewed;

  /// How many people watched one of your stories. Defaults to
  /// [StoryService.viewCount].
  final Future<int> Function(String storyId)? viewCount;

  final Duration storyDuration;

  const StoryViewer({
    super.key,
    this.stories = const [],
    this.groups,
    this.initialGroupIndex = 0,
    this.initialStoryIndex = 0,
    this.viewerId,
    this.onAuthorRemoved,
    this.deleteStory,
    this.markViewed,
    this.viewCount,
    this.storyDuration = const Duration(seconds: 5),
  });

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  late List<List<UserStory>> _groups;
  late int _group;
  late int _index;
  late final String? _viewerId;

  bool _holding = false;
  int _overlays = 0; // open sheets and dialogs
  bool _imageReady = false;
  bool _closing = false;
  bool _deleting = false;

  final _marked = <String>{}; // stories recorded as watched this time
  final _viewCounts = <String, Future<int>>{};

  List<UserStory> get _stories => _groups[_group];
  UserStory get _story => _stories[_index];
  bool get _isOwner => _viewerId != null && _viewerId == _story.userId;
  String get _name => TextUtils.formatUsername(_story.username);

  bool get _autoAdvance => !MediaQuery.accessibleNavigationOf(context);

  @override
  void initState() {
    super.initState();
    _viewerId = widget.viewerId ?? _currentUid();
    _groups = [
      for (final group in widget.groups ?? [widget.stories])
        if (group.isNotEmpty) List.of(group),
    ];
    assert(_groups.isNotEmpty, 'StoryViewer needs at least one story');
    _group = widget.initialGroupIndex.clamp(0, _groups.length - 1);
    _index = widget.initialStoryIndex.clamp(0, _stories.length - 1);
    _progress = AnimationController(vsync: this, duration: widget.storyDuration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) _next();
      });
    _onStoryShown();
  }

  static String? _currentUid() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null; // Firebase not set up (tests)
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precacheNext();
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- playback

  void _onStoryShown() {
    _progress.value = 0;
    _imageReady = false;
    final story = _story;
    if (!_isOwner && !story.isViewed && _marked.add(story.id)) {
      (widget.markViewed ?? StoryService.markStoryAsViewed)(story.id);
    }
  }

  /// Where to start in someone's stories: the first one not seen yet.
  static int _firstUnseen(List<UserStory> group) {
    final i = group.indexWhere((s) => !s.isViewed);
    return i < 0 ? 0 : i;
  }

  void _precacheNext() {
    final UserStory next;
    if (_index + 1 < _stories.length) {
      next = _stories[_index + 1];
    } else if (_group + 1 < _groups.length) {
      final group = _groups[_group + 1];
      next = group[_firstUnseen(group)];
    } else {
      return;
    }
    final url = next.storyImage;
    if (url.isNotEmpty) {
      precacheImage(NetworkImage(url), context, onError: (_, __) {});
    }
  }

  /// Runs the timer only when the photo is up and nothing is in the way.
  void _syncTimer() {
    final run =
        _imageReady && !_holding && _overlays == 0 && !_closing && _autoAdvance;
    if (run) {
      if (!_progress.isAnimating) _progress.forward();
    } else {
      _progress.stop();
    }
  }

  void _onImageReady(int index) {
    if (index != _index || _imageReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index != _index) return;
      _imageReady = true;
      _syncTimer();
    });
  }

  void _goTo(int index) {
    if (index < 0) {
      if (_group > 0) {
        _showPerson(_group - 1, atEnd: true);
      } else {
        // Restart the very first story rather than closing.
        _progress.value = 0;
        _syncTimer();
      }
      return;
    }
    if (index >= _stories.length) {
      _nextPerson();
      return;
    }
    setState(() => _index = index);
    _onStoryShown();
    _precacheNext();
  }

  void _next() => _goTo(_index + 1);
  void _previous() => _goTo(_index - 1);

  /// Shows person [group]: their first unseen story, or their last one
  /// when coming back from the person after them.
  void _showPerson(int group, {bool atEnd = false}) {
    setState(() {
      _group = group;
      _index = atEnd ? _stories.length - 1 : _firstUnseen(_stories);
    });
    _onStoryShown();
    _precacheNext();
  }

  void _nextPerson() {
    if (_group + 1 < _groups.length) {
      _showPerson(_group + 1);
    } else {
      _close();
    }
  }

  void _previousPerson() {
    if (_group > 0) {
      _showPerson(_group - 1);
    } else {
      _goTo(-1);
    }
  }

  /// After blocking someone: drop their stories and carry on with the
  /// next person, or close if there's no one left.
  void _removeCurrentAuthor() {
    final authorId = _story.userId;
    widget.onAuthorRemoved?.call(authorId);
    if (!mounted) return;
    final remaining = [
      for (final group in _groups)
        if (group.first.userId != authorId) group,
    ];
    if (remaining.isEmpty) {
      _close();
      return;
    }
    final nextGroup = _group.clamp(0, remaining.length - 1);
    setState(() {
      _groups = remaining;
      _group = nextGroup;
      _index = _firstUnseen(_stories);
    });
    _onStoryShown();
    _precacheNext();
  }

  void _setHolding(bool holding) {
    if (_holding == holding) return;
    setState(() => _holding = holding);
    _syncTimer();
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    _progress.stop();
    HapticFeedback.lightImpact();
    if (mounted) Navigator.of(context).pop();
  }

  /// Pauses while [open] shows a sheet or dialog.
  Future<T> _paused<T>(Future<T> Function() open) async {
    _overlays++;
    _syncTimer();
    try {
      return await open();
    } finally {
      _overlays--;
      if (mounted) _syncTimer();
    }
  }

  // -------------------------------------------------------------- actions

  Future<void> _openProfile() async {
    if (_isOwner) return;
    await _paused(() => ProfileModal.showForUserId(
          context,
          _story.userId,
          onRemoved: _removeCurrentAuthor,
        ));
  }

  /// ⋯ menu. Someone else's story: View profile, Report, Block, Cancel
  /// (the same sheet as everywhere else). Your own: Delete, Cancel.
  Future<void> _showOptions() async {
    final story = _story;
    if (_isOwner) {
      final delete = await _paused(() => showAppActionSheet<bool>(
            context,
            title: 'Your story',
            options: const [
              AppSheetOption(
                value: true,
                icon: Icons.delete_outline_rounded,
                label: 'Delete this story',
                destructive: true,
              ),
            ],
          ));
      if (delete == true && mounted) await _delete(story);
      return;
    }

    final removed = await _paused(() => showSafetyMenu(
          context,
          userId: story.userId,
          userName: _name,
          onViewProfile: _openProfile,
        ));
    if (removed && mounted) _removeCurrentAuthor();
  }

  Future<void> _delete(UserStory story) async {
    final confirmed = await _paused(() => showAppConfirmDialog(
          context,
          title: 'Delete this story?',
          message: 'It will be removed for everyone straight away.',
          confirmLabel: 'Delete',
          destructive: true,
        ));
    if (!confirmed || !mounted) return;

    setState(() => _deleting = true);
    final delete = widget.deleteStory ??
        (UserStory s) => StoryService.deleteStory(s.id, s.userId);
    final ok = await _paused(() => delete(story));
    if (!mounted) return;
    setState(() => _deleting = false);

    if (!ok) {
      AppSnackbar.error(context, 'Couldn\'t delete the story. Try again.');
      return;
    }
    AppSnackbar.show(context, 'Story deleted');
    final remaining = [..._stories]..removeWhere((s) => s.id == story.id);
    if (remaining.isEmpty) {
      // That was their last story: move on to the next person, if any.
      final others = [..._groups]..removeAt(_group);
      if (others.isEmpty) {
        _close();
        return;
      }
      setState(() {
        _groups = others;
        _group = _group.clamp(0, others.length - 1);
        _index = _firstUnseen(_stories);
      });
      _onStoryShown();
      return;
    }
    setState(() {
      _groups[_group] = remaining;
      _index = _index.clamp(0, remaining.length - 1);
    });
    _onStoryShown();
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final story = _story;
    final width = MediaQuery.sizeOf(context).width;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Photo + gestures. Controls drawn later sit on top and win.
            Semantics(
              label: _storyLabel(story),
              customSemanticsActions: {
                const CustomSemanticsAction(label: 'Next story'): _next,
                if (_index > 0 || _group > 0)
                  const CustomSemanticsAction(label: 'Previous story'):
                      _previous,
                if (_group + 1 < _groups.length)
                  const CustomSemanticsAction(label: 'Next person'):
                      _nextPerson,
                if (_group > 0)
                  const CustomSemanticsAction(label: 'Previous person'):
                      _previousPerson,
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) =>
                    d.globalPosition.dx < width / 3 ? _previous() : _next(),
                onLongPressStart: (_) => _setHolding(true),
                onLongPressEnd: (_) => _setHolding(false),
                onLongPressCancel: () => _setHolding(false),
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) > 300) _close();
                },
                // Swipe left for the next person, right for the previous.
                onHorizontalDragEnd: (d) {
                  final velocity = d.primaryVelocity ?? 0;
                  if (velocity < -300) _nextPerson();
                  if (velocity > 300) _previousPerson();
                },
                child: _StoryPhoto(
                  key: ValueKey(story.id),
                  url: story.storyImage,
                  onReady: () => _onImageReady(_index),
                ),
              ),
            ),
            const IgnorePointer(child: _Scrims()),
            SafeArea(
              child: Column(
                children: [
                  _buildTopBar(story),
                  const Spacer(),
                  IgnorePointer(child: _buildCaption(story)),
                  if (_isOwner) _buildSeenBy(story),
                ],
              ),
            ),
            if (_holding)
              const IgnorePointer(
                child: Center(
                  child: Icon(Icons.pause_rounded,
                      color: Colors.white70, size: 56),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _storyLabel(UserStory story) {
    final parts = [
      'Story ${_index + 1} of ${_stories.length} by '
          '${_isOwner ? 'you' : _name}',
      _timeAgo(story.timestamp),
      if ((story.storyText ?? '').trim().isNotEmpty) story.storyText!.trim(),
      if (story.location.locationName.isNotEmpty)
        'at ${story.location.locationName}',
    ];
    return parts.join('. ');
  }

  Widget _buildTopBar(UserStory story) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.sm, AppSpacing.sm, AppSpacing.xs, 0),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Row(
                children: [
                  for (var i = 0; i < _stories.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: ClipRRect(
                          borderRadius: AppRadius.pillAll,
                          child: AnimatedBuilder(
                            animation: _progress,
                            builder: (context, _) => LinearProgressIndicator(
                              minHeight: 3,
                              value: i < _index
                                  ? 1
                                  : i == _index
                                      ? _progress.value
                                      : 0,
                              backgroundColor:
                                  Colors.white.withValues(alpha: 0.35),
                              valueColor:
                                  const AlwaysStoppedAnimation(Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: !_isOwner,
                  label: _isOwner
                      ? 'Your story, ${_timeAgo(story.timestamp)}'
                      : '$_name, ${_timeAgo(story.timestamp)}. '
                          'Opens their profile',
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: _isOwner ? null : _openProfile,
                    borderRadius: AppRadius.pillAll,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: Row(
                        children: [
                          UserAvatar(photoUrl: story.userPhoto, radius: 18),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Text(
                              _isOwner ? 'Your story' : _name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall?.copyWith(
                                color: Colors.white,
                                shadows: _textShadow,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            _timeAgo(story.timestamp),
                            style: context.text.bodySmall?.copyWith(
                              color: Colors.white70,
                              shadows: _textShadow,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _deleting
                  ? const SizedBox.square(
                      dimension: AppSizes.minTapTarget,
                      child: Center(
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        ),
                      ),
                    )
                  : IconButton(
                      tooltip: _isOwner ? 'Story options' : 'More options',
                      onPressed: _showOptions,
                      icon: const Icon(Icons.more_horiz_rounded,
                          color: Colors.white),
                    ),
              IconButton(
                tooltip: 'Close',
                onPressed: _close,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCaption(UserStory story) {
    final text = (story.storyText ?? '').trim();
    final place = story.location.locationName;
    if (text.isEmpty && place.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (text.isNotEmpty)
              Text(
                text,
                style: context.text.bodyLarge
                    ?.copyWith(color: Colors.white, shadows: _textShadow),
              ),
            if (place.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: Colors.white, size: 16),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(
                          color: Colors.white70, shadows: _textShadow),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSeenBy(UserStory story) {
    final count = _viewCounts.putIfAbsent(
      story.id,
      () => (widget.viewCount ?? StoryService.viewCount)(story.id),
    );
    return FutureBuilder<int>(
      future: count,
      builder: (context, snapshot) {
        final count = snapshot.data;
        if (count == null) return const SizedBox.shrink();
        return _seenByPill(count);
      },
    );
  }

  Widget _seenByPill(int count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: GlassPill(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.visibility_outlined,
                color: Colors.white, size: 18),
            const SizedBox(width: AppSpacing.sm),
            Text(
              count == 0
                  ? 'No views yet'
                  : 'Seen by $count ${count == 1 ? 'person' : 'people'}',
              style: context.text.labelMedium?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  static const _textShadow = [Shadow(color: Colors.black54, blurRadius: 4)];

  static String _timeAgo(DateTime time) {
    final d = DateTime.now().difference(time);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}

/// The story photo. Calls [onReady] once a frame (or the error fallback)
/// is on screen, so the timer doesn't run while it loads.
class _StoryPhoto extends StatelessWidget {
  final String url;
  final VoidCallback onReady;

  const _StoryPhoto({super.key, required this.url, required this.onReady});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) {
      onReady();
      return const _PhotoError();
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, sync) {
        if (frame == null) {
          return const Center(
            child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: Colors.white70),
            ),
          );
        }
        onReady();
        return child;
      },
      errorBuilder: (_, __, ___) {
        onReady();
        return const _PhotoError();
      },
    );
  }
}

class _PhotoError extends StatelessWidget {
  const _PhotoError();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: storyCanvas,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            SizedBox(height: AppSpacing.sm),
            Text('This story couldn\'t load',
                style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _Scrims extends StatelessWidget {
  const _Scrims();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x80000000),
            Colors.transparent,
            Colors.transparent,
            Color(0x99000000),
          ],
          stops: [0, 0.22, 0.65, 1],
        ),
      ),
    );
  }
}
