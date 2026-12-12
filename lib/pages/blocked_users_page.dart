import 'package:flutter/material.dart';

import '../services/safety_service.dart';
import '../theme/theme.dart';
import '../utils/text_utils.dart';
import '../widgets/ui/ui.dart';
import '../widgets/user_avatar.dart';

/// People the current user blocked, with a way to unblock them.
class BlockedUsersPage extends StatefulWidget {
  /// Loads the list. Defaults to [SafetyService.getUsersIBlocked]; tests
  /// pass their own.
  final Future<List<BlockedUser>> Function()? loadBlocked;

  /// Removes a block. Defaults to [SafetyService.unblockUser].
  final Future<bool> Function(String userId)? unblock;

  const BlockedUsersPage({super.key, this.loadBlocked, this.unblock});

  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  List<BlockedUser>? _blocked;
  bool _failed = false;
  final Set<String> _unblocking = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _blocked = null;
    });
    try {
      final load = widget.loadBlocked ?? SafetyService.getUsersIBlocked;
      final blocked = await load();
      if (mounted) setState(() => _blocked = List.of(blocked));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _nameOf(BlockedUser user) => user.username.isEmpty
      ? 'Deleted account'
      : TextUtils.formatUsername(user.username);

  Future<void> _unblock(BlockedUser user) async {
    final name = _nameOf(user);
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Unblock $name?',
      message: 'You may see each other in Home and Discover again. '
          'If you were matched, the match won\'t come back.',
      confirmLabel: 'Unblock',
    );
    if (!confirmed || !mounted) return;

    setState(() => _unblocking.add(user.userId));
    final unblock = widget.unblock ?? SafetyService.unblockUser;
    final ok = await unblock(user.userId);
    if (!mounted) return;
    setState(() {
      _unblocking.remove(user.userId);
      if (ok) _blocked?.removeWhere((b) => b.userId == user.userId);
    });
    if (ok) {
      AppSnackbar.show(context, '$name unblocked');
    } else {
      AppSnackbar.error(context, 'Couldn\'t unblock $name. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked people')),
      body: SafeArea(top: false, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_failed) {
      return AppErrorState(
        message: 'We couldn\'t load the people you blocked.',
        onRetry: _load,
      );
    }
    final blocked = _blocked;
    if (blocked == null) {
      return const AppSkeletonList(
          itemCount: 4, label: 'Loading blocked people');
    }
    if (blocked.isEmpty) {
      return const AppEmptyState(
        icon: Icons.block_rounded,
        title: 'No one blocked',
        message: 'When you block someone, they can\'t see you and you '
            'won\'t see them. They\'re listed here so you can undo it.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: blocked.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final user = blocked[index];
        final busy = _unblocking.contains(user.userId);
        return ListTile(
          key: ValueKey(user.userId),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          leading: UserAvatar(photoUrl: user.photoUrl, radius: 22),
          title:
              Text(_nameOf(user), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: AppButton.secondary(
            label: 'Unblock',
            size: AppButtonSize.small,
            isLoading: busy,
            onPressed: busy ? null : () => _unblock(user),
          ),
        );
      },
    );
  }
}
