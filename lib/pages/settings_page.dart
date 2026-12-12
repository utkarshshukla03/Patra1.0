import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import '../resources/auth_method.dart';
import '../services/account_service.dart';
import '../services/like_service.dart';
import '../theme/theme.dart';
import '../widgets/ui/ui.dart';
import 'blocked_users_page.dart';

/// What [SettingsPage] returns when the user taps "Edit profile", so the
/// profile page can switch into edit mode.
const String settingsResultEditProfile = 'edit';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _signingOut = false;

  String? get _email => FirebaseAuth.instance.currentUser?.email;

  @override
  Widget build(BuildContext context) {
    final email = _email;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            SettingsGroup(
              title: 'Account',
              children: [
                SettingsTile(
                  icon: Icons.edit_outlined,
                  title: 'Edit profile',
                  subtitle: 'Photos, bio, interests',
                  onTap: () =>
                      Navigator.pop(context, settingsResultEditProfile),
                ),
                SettingsTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Change password',
                  subtitle: email == null
                      ? 'We\'ll email you a reset link'
                      : 'We\'ll email a reset link to $email',
                  onTap: email == null ? null : () => _sendPasswordReset(email),
                ),
              ],
            ),
            SettingsGroup(
              title: 'Privacy & safety',
              children: [
                SettingsTile(
                  icon: Icons.block_rounded,
                  title: 'Blocked people',
                  subtitle: 'See and unblock people you blocked',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const BlockedUsersPage(),
                    ),
                  ),
                ),
              ],
            ),
            SettingsGroup(
              title: 'About',
              children: [
                SettingsTile(
                  icon: Icons.info_outline_rounded,
                  title: 'About Patra',
                  subtitle: 'Version and open-source licences',
                  onTap: _showAbout,
                ),
              ],
            ),
            // Testing tools: never shown in release builds.
            if (kDebugMode)
              SettingsGroup(
                title: 'Testing (debug only)',
                children: [
                  SettingsTile(
                    icon: Icons.restart_alt_rounded,
                    title: 'Reset passed profiles',
                    subtitle: 'Show people you passed on in Discover again',
                    onTap: _showResetPassesDialog,
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.lg),
            AppButton.secondary(
              label: 'Sign out',
              icon: Icons.logout_rounded,
              expand: true,
              isLoading: _signingOut,
              onPressed: _signingOut ? null : _signOut,
            ),
            const SizedBox(height: AppSpacing.sm),
            Center(
              child: TextButton(
                onPressed: _signingOut ? null : _deleteAccount,
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.error,
                  minimumSize: const Size(
                    AppSizes.minTapTarget,
                    AppSizes.minTapTarget,
                  ),
                ),
                child: const Text('Delete account'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendPasswordReset(String email) async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Reset your password?',
      message: 'We\'ll email a link to $email. Open it to choose a new '
          'password. You\'ll stay signed in here.',
      confirmLabel: 'Send link',
    );
    if (!confirmed || !mounted) return;

    final result = await AuthMethods().resetPassword(email: email);
    if (!mounted) return;
    if (result == 'Success') {
      AppSnackbar.success(context, 'Reset link sent. Check your email.');
    } else {
      AppSnackbar.error(context, result);
    }
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Patra',
      applicationVersion: 'Version 1.0.0',
      children: const [
        SizedBox(height: AppSpacing.md),
        Text('Meet people on your campus.'),
      ],
    );
  }

  Future<void> _signOut() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Sign out?',
      message: 'You can sign back in any time with your college email.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed || !mounted) return;

    setState(() => _signingOut = true);
    try {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      // AuthGate shows the login page once signed out.
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      debugPrint('Sign out failed: $e');
      if (!mounted) return;
      setState(() => _signingOut = false);
      AppSnackbar.error(context, 'Couldn\'t sign out. Try again.');
    }
  }

  Future<void> _deleteAccount() async {
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const DeleteAccountDialog(),
    );
    if (deleted != true || !mounted) return;
    // Signed out now; AuthGate shows the login page.
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _showResetPassesDialog() async {
    final controller = TextEditingController(text: 'Noida');
    final location = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset passed profiles'),
        content: AppTextField(
          controller: controller,
          label: 'Location',
          hint: 'e.g. Noida',
          helperText: 'Leave empty to reset everyone you passed on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (location == null || !mounted) return;

    try {
      final count = await LikeService.resetPasses(locationContains: location);
      if (!mounted) return;
      final where = location.trim().isEmpty ? '' : ' in "${location.trim()}"';
      AppSnackbar.show(
        context,
        count == 0
            ? 'No passed profiles$where to reset'
            : 'Reset $count passed profile${count == 1 ? '' : 's'}$where. '
                'Pull to refresh Discover.',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackbar.error(context, 'Could not reset passes: $e');
    }
  }
}

/// A titled card of settings rows.
class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const SettingsGroup({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.xs,
                bottom: AppSpacing.sm,
              ),
              child: Text(
                title,
                style: context.text.labelLarge
                    ?.copyWith(color: context.patra.textSecondary),
              ),
            ),
          ),
          Material(
            color: colors.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.lgAll,
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: AppSpacing.screen + 40),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One row in a [SettingsGroup]: icon, title, optional subtitle, chevron.
class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ListTile(
      onTap: onTap,
      enabled: onTap != null,
      minVerticalPadding: AppSpacing.md,
      leading: Icon(icon, color: colors.onSurfaceVariant),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: context.patra.textTertiary,
      ),
    );
  }
}

/// Asks for the password, then deletes the account. Stays open with the
/// error under the field if the password is wrong. Pops true once deleted.
class DeleteAccountDialog extends StatefulWidget {
  /// Deletes the account; returns null on success or a message to show.
  /// Defaults to [AccountService.deleteAccount]; tests pass their own.
  final Future<String?> Function(String password)? deleteAccount;

  const DeleteAccountDialog({super.key, this.deleteAccount});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final password = _password.text;
    if (password.isEmpty || _deleting) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    final delete = widget.deleteAccount ??
        (String p) => AccountService.deleteAccount(password: p);
    String? error;
    try {
      error = await delete(password);
    } catch (e) {
      debugPrint('Delete account failed: $e');
      error = 'Couldn\'t delete your account. Try again.';
    }
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _deleting = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final canDelete = _password.text.isNotEmpty && !_deleting;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        title: const Text('Delete your account?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Your profile, stories, likes and matches will be deleted '
                'and you\'ll be signed out. This can\'t be undone.',
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                controller: _password,
                label: 'Password',
                hint: 'Enter your password to confirm',
                isPassword: true,
                enabled: !_deleting,
                autofocus: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                errorText: _error,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _delete(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          AppButton.destructive(
            label: 'Delete',
            size: AppButtonSize.small,
            isLoading: _deleting,
            onPressed: canDelete ? _delete : null,
          ),
        ],
      ),
    );
  }
}
