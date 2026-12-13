import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../resources/auth_method.dart';
import '../services/account_service.dart';
import '../theme/theme.dart';
import '../widgets/ui/ui.dart';
import 'auth/steps/emailPasswordStepPage.dart' show PasswordRules;
import 'auth/steps/signup_widgets.dart' show AuthErrorBanner;

/// Change password: the current password, then the new one twice.
///
/// Pops true once the password has changed (the caller shows the
/// confirmation). [changePassword], [sendReset] and [email] default to
/// [AccountService], [AuthMethods] and the signed-in user; tests pass
/// their own.
class ChangePasswordPage extends StatefulWidget {
  final Future<PasswordChangeError?> Function(String current, String next)?
      changePassword;
  final Future<String> Function(String email)? sendReset;
  final String? email;

  const ChangePasswordPage({
    super.key,
    this.changePassword,
    this.sendReset,
    this.email,
  });

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _nextFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _saving = false;
  bool _sendingReset = false;
  bool _showMissingRules = false;
  String? _currentError;
  String? _nextError;
  String? _confirmError;
  String? _formError;

  String? get _email =>
      widget.email ?? FirebaseAuth.instance.currentUser?.email;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    _nextFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_currentError == null &&
        _nextError == null &&
        _confirmError == null &&
        _formError == null) {
      return;
    }
    setState(() {
      _currentError = _nextError = _confirmError = _formError = null;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final current = _current.text;
    final next = _next.text;
    final confirm = _confirm.text;

    String? currentError;
    String? nextError;
    String? confirmError;
    if (current.isEmpty) currentError = 'Enter your current password.';
    if (!AuthMethods.isStrongPassword(next)) {
      nextError = 'Your new password needs everything below.';
    } else if (next == current) {
      nextError = 'Choose a password different from your current one.';
    }
    if (confirm != next) confirmError = 'Passwords don\'t match.';

    if (currentError != null || nextError != null || confirmError != null) {
      setState(() {
        _currentError = currentError;
        _nextError = nextError;
        _confirmError = confirmError;
        _formError = null;
        _showMissingRules = true;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final change = widget.changePassword ??
        (String c, String n) =>
            AccountService.changePassword(currentPassword: c, newPassword: n);
    final error = await change(current, next);
    if (!mounted) return;

    if (error == null) {
      // Lets password managers save the new password.
      TextInput.finishAutofillContext();
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _saving = false;
      switch (error.field) {
        case PasswordChangeField.current:
          _currentError = error.message;
        case PasswordChangeField.newPassword:
          _nextError = error.message;
        case PasswordChangeField.form:
          _formError = error.message;
      }
    });
  }

  Future<void> _forgotPassword() async {
    final email = _email;
    if (email == null) return;
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Reset your password?',
      message: 'We\'ll email a link to $email. Open it to choose a new '
          'password. You\'ll stay signed in here.',
      confirmLabel: 'Send link',
    );
    if (!confirmed || !mounted) return;

    setState(() => _sendingReset = true);
    final send =
        widget.sendReset ?? (String e) => AuthMethods().resetPassword(email: e);
    final result = await send(email);
    if (!mounted) return;
    setState(() => _sendingReset = false);
    if (result == 'Success') {
      AppSnackbar.success(context, 'Reset link sent. Check your email.');
    } else {
      AppSnackbar.error(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Change password')),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Enter your current password, then choose a new one.',
                        style: context.text.bodyLarge
                            ?.copyWith(color: patra.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      AppTextField(
                        controller: _current,
                        label: 'Current password',
                        isPassword: true,
                        enabled: !_saving,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.password],
                        errorText: _currentError,
                        onChanged: (_) => _clearErrors(),
                        onSubmitted: (_) => _nextFocus.requestFocus(),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: AppButton.text(
                          label: 'Forgot your password?',
                          size: AppButtonSize.small,
                          isLoading: _sendingReset,
                          onPressed: _saving || _email == null
                              ? null
                              : _forgotPassword,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        controller: _next,
                        focusNode: _nextFocus,
                        label: 'New password',
                        isPassword: true,
                        enabled: !_saving,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        errorText: _nextError,
                        onChanged: (_) {
                          _clearErrors();
                          setState(() {}); // Refresh the rule checklist.
                        },
                        onSubmitted: (_) => _confirmFocus.requestFocus(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PasswordRules(
                        password: _next.text,
                        showMissing: _showMissingRules,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        controller: _confirm,
                        focusNode: _confirmFocus,
                        label: 'Confirm new password',
                        isPassword: true,
                        enabled: !_saving,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        errorText: _confirmError,
                        onChanged: (_) => _clearErrors(),
                        onSubmitted: (_) => _submit(),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      if (_formError != null) ...[
                        AuthErrorBanner(message: _formError!),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      AppButton(
                        label: 'Update password',
                        expand: true,
                        isLoading: _saving,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
