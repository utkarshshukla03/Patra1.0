import 'package:flutter/material.dart';

import '../models/like_request.dart';
import '../pages/profile_modal.dart';
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import '../utils/time_format.dart';
import 'ui/ui.dart';
import 'user_avatar.dart';

/// One incoming like: who, when, and Pass / Like back. Tap the card to see
/// the full profile (with the same two actions); the ⋯ menu reports or
/// blocks without having to match first.
class RequestCard extends StatefulWidget {
  final LikeRequest request;

  /// Resolve to true when the action went through; the list then drops
  /// the card. On false the card stays and the buttons work again.
  final Future<bool> Function() onAccept;
  final Future<bool> Function() onDismiss;

  const RequestCard({
    super.key,
    required this.request,
    required this.onAccept,
    required this.onDismiss,
  });

  @override
  State<RequestCard> createState() => _RequestCardState();
}

enum _Busy { none, accepting, dismissing }

class _RequestCardState extends State<RequestCard> {
  _Busy _busy = _Busy.none;

  LikeRequest get _request => widget.request;
  String get _name => TextUtils.formatUsername(_request.fromUserName);
  bool get _isSuperLike => _request.type == RequestType.superlike;

  Future<void> _run(_Busy kind, Future<bool> Function() action) async {
    // One action at a time: a double tap must not like back twice.
    if (_busy != _Busy.none) return;
    setState(() => _busy = kind);
    final ok = await action();
    if (mounted && !ok) setState(() => _busy = _Busy.none);
  }

  void _accept() => _run(_Busy.accepting, widget.onAccept);
  void _dismiss() => _run(_Busy.dismissing, widget.onDismiss);

  void _openProfile() {
    ProfileModal.showForUserId(
      context,
      _request.fromUserId,
      onPass: _dismiss,
      onLike: _accept,
      likeLabel: 'Like back',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final patra = context.patra;
    final text = context.text;
    final age = _request.fromUserAge;
    final bio = _request.fromUserBio.trim();
    final busy = _busy != _Busy.none;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: colors.outlineVariant),
          boxShadow: AppShadows.card,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadius.lgAll,
            onTap: _openProfile,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.xs, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        label: 'Open $_name’s profile',
                        button: true,
                        child: UserAvatar(
                          photoUrl: _request.fromUserPhoto,
                          radius: 28,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              age == null ? _name : '$_name, $age',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (_isSuperLike) const AppBadge.superLike(),
                                Text(
                                  '${_isSuperLike ? 'Super liked' : 'Liked'} '
                                  'you · ${TimeFormat.short(_request.timestamp)}',
                                  style: text.bodySmall
                                      ?.copyWith(color: patra.textTertiary),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SafetyMenuButton(
                        userId: _request.fromUserId,
                        userName: _name,
                      ),
                    ],
                  ),
                  if (bio.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.md),
                      child: Text(
                        bio,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium
                            ?.copyWith(color: patra.textSecondary),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppButton.secondary(
                            label: 'Pass',
                            expand: true,
                            isLoading: _busy == _Busy.dismissing,
                            onPressed: busy ? null : _dismiss,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: AppButton(
                            label: 'Like back',
                            icon: Icons.favorite_rounded,
                            expand: true,
                            isLoading: _busy == _Busy.accepting,
                            onPressed: busy ? null : _accept,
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
      ),
    );
  }
}
