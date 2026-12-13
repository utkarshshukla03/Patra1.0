import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/user.dart' as user_model;
import '../services/qr_share_service.dart' show ConnectionKind;
import '../theme/theme.dart';
import '../utils/firestore_logger.dart';
import '../utils/text_utils.dart';
import '../widgets/ui/ui.dart';
import 'chat_thread_page.dart';

/// Full profile in a bottom sheet: photos, details, and optional
/// Pass / Super like / Like actions, plus a ⋯ menu with Report and Block.
///
/// Open it with [ProfileModal.show] (when you have the user) or
/// [ProfileModal.showForUserId] (when you only have their id).
class ProfileModal extends StatefulWidget {
  final user_model.User user;

  /// Swipe actions. Each one closes the sheet, then runs. Leave all null to
  /// show the profile without actions (e.g. from a chat).
  final VoidCallback? onPass;
  final VoidCallback? onSuperLike;
  final VoidCallback? onLike;

  /// Label for the like button, e.g. "Like back" for incoming likes.
  final String likeLabel;

  /// Set when the two are matched, so a block also ends the match.
  final String? matchId;

  /// Runs after this person is blocked from the sheet (the sheet has
  /// already closed). Use it to drop them from the screen underneath.
  final VoidCallback? onRemoved;

  /// Where the viewer already stands with this person. For
  /// [ConnectionKind.liked], [ConnectionKind.matched] and
  /// [ConnectionKind.unmatched] the bottom bar says so instead of offering
  /// Like; a match (with [matchId]) offers "Send a message".
  final ConnectionKind? connection;

  /// The user previewing their own profile: hides the ⋯ menu and
  /// shows a note that this is how others see them.
  final bool isPreview;

  const ProfileModal({
    super.key,
    required this.user,
    this.onPass,
    this.onSuperLike,
    this.onLike,
    this.likeLabel = 'Like',
    this.matchId,
    this.onRemoved,
    this.connection,
    this.isPreview = false,
  });

  static Future<void> show(
    BuildContext context, {
    required user_model.User user,
    VoidCallback? onPass,
    VoidCallback? onSuperLike,
    VoidCallback? onLike,
    String likeLabel = 'Like',
    String? matchId,
    VoidCallback? onRemoved,
    ConnectionKind? connection,
    bool isPreview = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ProfileModal(
        user: user,
        onPass: onPass,
        onSuperLike: onSuperLike,
        onLike: onLike,
        likeLabel: likeLabel,
        matchId: matchId,
        onRemoved: onRemoved,
        connection: connection,
        isPreview: isPreview,
      ),
    );
  }

  /// Loads the person's current public profile, then opens it. Shows a
  /// message instead if it can't be loaded or no longer exists.
  static Future<void> showForUserId(
    BuildContext context,
    String userId, {
    VoidCallback? onPass,
    VoidCallback? onSuperLike,
    VoidCallback? onLike,
    String likeLabel = 'Like',
    String? matchId,
    VoidCallback? onRemoved,
    ConnectionKind? connection,
  }) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .loggedGet();
      if (!context.mounted) return;
      if (!doc.exists) {
        AppSnackbar.show(context, 'This profile is no longer available.');
        return;
      }
      await show(
        context,
        user: user_model.User.fromSnap(doc),
        onPass: onPass,
        onSuperLike: onSuperLike,
        onLike: onLike,
        likeLabel: likeLabel,
        matchId: matchId,
        onRemoved: onRemoved,
        connection: connection,
      );
    } catch (e) {
      debugPrint('Could not load profile $userId: $e');
      if (context.mounted) {
        AppSnackbar.error(context, "Couldn't load this profile. Try again.");
      }
    }
  }

  @override
  State<ProfileModal> createState() => _ProfileModalState();
}

class _ProfileModalState extends State<ProfileModal> {
  final PageController _pageController = PageController();
  int _photoIndex = 0;

  user_model.User get _user => widget.user;
  String get _name => TextUtils.formatUsername(_user.username);

  List<String> get _photos {
    final urls = [
      ...?_user.photoUrls,
      if (_user.photoUrls == null || _user.photoUrls!.isEmpty)
        _user.primaryPhotoUrl,
    ];
    return [
      for (final url in urls)
        if (url.trim().isNotEmpty) url
    ];
  }

  bool get _hasActions =>
      widget.onPass != null ||
      widget.onSuperLike != null ||
      widget.onLike != null;

  bool get _hasStatus => switch (widget.connection) {
        ConnectionKind.liked ||
        ConnectionKind.matched ||
        ConnectionKind.unmatched =>
          true,
        _ => false,
      };

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPhoto(int index) {
    if (index < 0 || index >= _photos.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,
        duration: AppDurations.normal,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _act(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  /// ⋯ menu: Report, Block (and Unmatch for a match), Cancel.
  Future<void> _openSafetyMenu() async {
    final removed = await showSafetyMenu(
      context,
      userId: _user.uid,
      userName: _name,
      matchId: widget.matchId,
    );
    if (removed) _closeAfterBlock();
  }

  void _closeAfterBlock() {
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onRemoved?.call();
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPhotos(),
                  _buildDetails(),
                ],
              ),
            ),
          ),
          if (_hasActions) _buildActions() else if (_hasStatus) _buildStatus(),
        ],
      ),
    );
  }

  Widget _buildPhotos() {
    final photos = _photos;
    final count = photos.isEmpty ? 1 : photos.length;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: LayoutBuilder(builder: (context, constraints) {
        final height = (constraints.maxWidth * 1.25)
            .clamp(0.0, MediaQuery.sizeOf(context).height * 0.55);
        return Semantics(
          label: photos.length > 1
              ? '$_name, photo ${_photoIndex + 1} of ${photos.length}'
              : '$_name, photo',
          image: true,
          customSemanticsActions: photos.length > 1
              ? {
                  const CustomSemanticsAction(label: 'Next photo'): () =>
                      _goToPhoto(_photoIndex + 1),
                  const CustomSemanticsAction(label: 'Previous photo'): () =>
                      _goToPhoto(_photoIndex - 1),
                }
              : null,
          child: ClipRRect(
            borderRadius: AppRadius.lgAll,
            child: SizedBox(
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: count,
                      onPageChanged: (i) => setState(() => _photoIndex = i),
                      itemBuilder: (_, i) => GestureDetector(
                        // Tap the left or right side to step through photos.
                        onTapUp: (details) {
                          final right = details.localPosition.dx >
                              constraints.maxWidth / 2;
                          _goToPhoto(_photoIndex + (right ? 1 : -1));
                        },
                        child: AppNetworkPhoto(
                            url: photos.isEmpty ? '' : photos[i]),
                      ),
                    ),
                  ),
                  if (photos.length > 1)
                    Positioned(
                      top: AppSpacing.sm,
                      left: AppSpacing.md,
                      // Leave room for the ⋯ and close buttons.
                      right: widget.isPreview ? 64 : 116,
                      child: ExcludeSemantics(
                        child: Row(
                          children: [
                            for (var i = 0; i < photos.length; i++) ...[
                              if (i > 0) const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Container(
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: i == _photoIndex
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.45),
                                    borderRadius: AppRadius.pillAll,
                                    boxShadow: const [
                                      BoxShadow(
                                          color: Color(0x33000000),
                                          blurRadius: 4),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    top: AppSpacing.xs,
                    right: AppSpacing.xs,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!widget.isPreview) ...[
                          AppCircleButton(
                            icon: Icons.more_horiz_rounded,
                            tooltip: 'More options for $_name',
                            onPressed: _openSafetyMenu,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                        ],
                        AppCircleButton(
                          icon: Icons.keyboard_arrow_down_rounded,
                          tooltip: 'Close profile',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDetails() {
    final text = context.text;
    final patra = context.patra;
    final age = _user.ageLabel;
    final location = _user.location?.trim() ?? '';
    final bio = _user.bio?.trim() ?? '';
    final lookingFor = _user.orientation ?? const <String>[];
    final interests = _user.interests ?? const <String>[];
    final gender = _user.gender?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen, AppSpacing.lg, AppSpacing.screen, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(
                    age.isEmpty ? _name : '$_name, $age',
                    style: text.headlineSmall?.copyWith(fontSize: 28),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const VerifiedMark(size: 22),
            ],
          ),
          if (location.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(Icons.location_on_outlined,
                    size: 18, color: patra.textSecondary),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    location,
                    style: text.bodyLarge?.copyWith(color: patra.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          if (bio.isNotEmpty)
            _Section(
              title: 'About',
              child: Text(bio, style: text.bodyLarge?.copyWith(height: 1.5)),
            ),
          if (lookingFor.isNotEmpty)
            _Section(
              title: 'Looking for',
              child: _Tags(labels: lookingFor),
            ),
          if (interests.isNotEmpty)
            _Section(
              title: 'Interests',
              child: _Tags(labels: interests),
            ),
          if (gender.isNotEmpty && gender != 'Prefer not to say')
            _Section(
              title: 'Basics',
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppTag(label: gender, icon: Icons.person_outline_rounded),
                ],
              ),
            ),
          if (widget.isPreview) ...[
            const SizedBox(height: AppSpacing.xl),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: Text(
                'This is how other people see your profile.',
                textAlign: TextAlign.center,
                style: context.text.bodySmall
                    ?.copyWith(color: context.patra.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _openChat() {
    final matchId = widget.matchId;
    if (matchId == null) return;
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute(
      builder: (_) => ChatThreadPage(
        matchId: matchId,
        otherUserId: _user.uid,
        otherUserName: _name,
        otherUserPhoto: _photos.firstOrNull ?? '',
      ),
    ));
  }

  /// Bottom bar when there's nothing to do but say where things stand:
  /// already liked, matched (with "Send a message"), or unmatched.
  Widget _buildStatus() {
    final patra = context.patra;
    final colors = context.colors;
    final (IconData icon, Color iconColor, String title, String message) =
        switch (widget.connection!) {
      ConnectionKind.matched => (
          Icons.favorite_rounded,
          patra.like,
          'You\'re matched with $_name',
          'Say hi and make a plan to meet up again.',
        ),
      ConnectionKind.unmatched => (
          Icons.heart_broken_outlined,
          patra.textSecondary,
          'You\'re no longer matched',
          'One of you ended the match, so you can\'t like or message '
              '$_name again.',
        ),
      _ => (
          Icons.favorite_rounded,
          patra.like,
          'You liked $_name',
          'If they like you back, it\'s a match.',
        ),
    };
    final canMessage =
        widget.connection == ConnectionKind.matched && widget.matchId != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.screen, AppSpacing.md,
              AppSpacing.screen, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Row(
                  children: [
                    Icon(icon, color: iconColor),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleSmall),
                          Text(
                            message,
                            style: context.text.bodySmall
                                ?.copyWith(color: patra.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (canMessage) ...[
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Send a message',
                  icon: Icons.chat_bubble_rounded,
                  expand: true,
                  onPressed: _openChat,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActions() {
    final patra = context.patra;
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.onPass != null)
                AppCircleButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Pass',
                  color: patra.pass,
                  size: 60,
                  onPressed: () => _act(widget.onPass!),
                ),
              if (widget.onSuperLike != null) ...[
                const SizedBox(width: AppSpacing.xl),
                AppCircleButton(
                  icon: Icons.star_rounded,
                  tooltip: 'Super like',
                  color: patra.superLike,
                  size: 52,
                  onPressed: () => _act(widget.onSuperLike!),
                ),
              ],
              if (widget.onLike != null) ...[
                const SizedBox(width: AppSpacing.xl),
                AppCircleButton(
                  icon: Icons.favorite_rounded,
                  tooltip: widget.likeLabel,
                  color: patra.like,
                  size: 60,
                  onPressed: () => _act(widget.onLike!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.text.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _Tags extends StatelessWidget {
  final List<String> labels;

  const _Tags({required this.labels});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [for (final label in labels) AppTag(label: label)],
    );
  }
}
