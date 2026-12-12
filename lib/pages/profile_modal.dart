import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/user.dart' as user_model;
import '../theme/theme.dart';
import '../utils/firestore_logger.dart';
import '../utils/text_utils.dart';
import '../widgets/ui/ui.dart';

/// Full profile in a bottom sheet: photos, details, and optional
/// Pass / Super like / Like actions, plus Report and Block.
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

  /// The user previewing their own profile: hides Report and Block and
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

  Future<void> _report() async {
    final blocked = await SafetyActions.report(context,
        userId: _user.uid, userName: _name, matchId: widget.matchId);
    if (blocked) _closeAfterBlock();
  }

  Future<void> _block() async {
    final blocked = await SafetyActions.block(context,
        userId: _user.uid, userName: _name, matchId: widget.matchId);
    if (blocked) _closeAfterBlock();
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
          if (_hasActions) _buildActions(),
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
                      right: 64,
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
                    child: AppCircleButton(
                      icon: Icons.keyboard_arrow_down_rounded,
                      tooltip: 'Close profile',
                      onPressed: () => Navigator.of(context).pop(),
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
          const SizedBox(height: AppSpacing.xl),
          const Divider(),
          const SizedBox(height: AppSpacing.sm),
          if (widget.isPreview)
            Center(
              child: Text(
                'This is how other people see your profile.',
                textAlign: TextAlign.center,
                style: context.text.bodySmall
                    ?.copyWith(color: context.patra.textSecondary),
              ),
            )
          else
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.sm,
                children: [
                  AppButton.text(
                    label: 'Report $_name',
                    icon: Icons.flag_outlined,
                    size: AppButtonSize.small,
                    onPressed: _report,
                  ),
                  AppButton.text(
                    label: 'Block',
                    icon: Icons.block_rounded,
                    size: AppButtonSize.small,
                    onPressed: _block,
                  ),
                ],
              ),
            ),
        ],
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
