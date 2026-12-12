import 'package:flutter/material.dart';

import '../../../resources/auth_method.dart';
import '../../../theme/theme.dart';
import '../../../utils/profile_utils.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

/// Sign-up step 1: college email and a password.
///
/// Errors appear under the field they belong to and stay until that field
/// is edited. The password rules are a live checklist rather than a popup.
class EmailPasswordStepPage extends StatefulWidget {
  /// Creates the account. Returns an error message, or null on success.
  final Future<String?> Function(String email, String password) onNext;
  final VoidCallback onBack;
  final bool showBackButton;

  const EmailPasswordStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
    this.showBackButton = true,
  });

  @override
  State<EmailPasswordStepPage> createState() => _EmailPasswordStepPageState();
}

class _EmailPasswordStepPageState extends State<EmailPasswordStepPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _isLoading = false;
  bool _submitted = false;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  /// Errors that aren't about one field (no connection, etc.).
  String? _formError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    final email = _email.text.trim();
    final password = _password.text;
    final confirm = _confirm.text;

    setState(() {
      _submitted = true;
      _formError = null;
      _emailError = email.isEmpty
          ? 'Enter your college email'
          : !ProfileUtils.isCollegeEmail(email)
              ? AuthMethods.collegeEmailError
              : null;
      _passwordError = password.isEmpty
          ? 'Create a password'
          : !AuthMethods.isStrongPassword(password)
              ? 'Your password doesn\'t meet the rules below yet'
              : null;
      _confirmError = confirm.isEmpty
          ? 'Type your password again'
          : password != confirm
              ? 'Passwords don\'t match'
              : null;
    });
    if (_emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    final error = await widget.onNext(email, password);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (error == null) return;
      final lower = error.toLowerCase();
      if (lower.contains('password')) {
        _passwordError = error;
      } else if (lower.contains('email')) {
        _emailError = error;
      } else {
        _formError = error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final password = _password.text;
    return SignupStepBody(
      actions: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SignupActions(
            primary: SignupPrimaryButton(
              label: 'Create account',
              isLoading: _isLoading,
              onPressed: _submit,
            ),
          ),
          if (widget.showBackButton)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppButton.text(
                label: 'Already have an account? Log in',
                onPressed: _isLoading ? null : widget.onBack,
              ),
            ),
        ],
      ),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.showBackButton)
              SignupBackButton(onPressed: _isLoading ? null : widget.onBack)
            else
              const SizedBox(height: AppSpacing.xl),
            const SizedBox(height: AppSpacing.sm),
            const SignupHeading(
              title: 'Create your account',
              subtitle: 'Use your @${ProfileUtils.collegeDomain} email. '
                  'We\'ll send a link to it to confirm you\'re a student.',
            ),
            const SizedBox(height: AppSpacing.xl),
            AppTextField(
              controller: _email,
              label: 'College email',
              hint: 'yourname@${ProfileUtils.collegeDomain}',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              errorText: _emailError,
              enabled: !_isLoading,
              onChanged: (_) {
                if (_emailError != null || _formError != null) {
                  setState(() => _emailError = _formError = null);
                }
              },
              onSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              controller: _password,
              focusNode: _passwordFocus,
              label: 'Password',
              hint: 'Create a password',
              prefixIcon: Icons.lock_outline_rounded,
              isPassword: true,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              errorText: _passwordError,
              enabled: !_isLoading,
              onChanged: (_) => setState(() {
                _passwordError = null;
                _formError = null;
              }),
              onSubmitted: (_) => _confirmFocus.requestFocus(),
            ),
            const SizedBox(height: AppSpacing.sm),
            PasswordRules(password: password, showMissing: _submitted),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              controller: _confirm,
              focusNode: _confirmFocus,
              label: 'Confirm password',
              hint: 'Type it again',
              prefixIcon: Icons.lock_outline_rounded,
              isPassword: true,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              errorText: _confirmError,
              enabled: !_isLoading,
              onChanged: (_) {
                if (_confirmError != null) setState(() => _confirmError = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            if (_formError != null) ...[
              const SizedBox(height: AppSpacing.lg),
              AuthErrorBanner(message: _formError!),
            ],
          ],
        ),
      ),
    );
  }
}

/// The password rules, ticked off as they're met. After a failed submit
/// ([showMissing]) unmet rules turn red.
class PasswordRules extends StatelessWidget {
  final String password;
  final bool showMissing;

  const PasswordRules({
    super.key,
    required this.password,
    this.showMissing = false,
  });

  static List<(String, bool)> check(String password) => [
        (
          'At least ${AuthMethods.minPasswordLength} characters',
          password.length >= AuthMethods.minPasswordLength
        ),
        ('An upper-case letter', RegExp(r'[A-Z]').hasMatch(password)),
        ('A lower-case letter', RegExp(r'[a-z]').hasMatch(password)),
        ('A number', RegExp(r'[0-9]').hasMatch(password)),
      ];

  @override
  Widget build(BuildContext context) {
    final patra = context.patra;
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (rule, met) in check(password))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Semantics(
              label: '$rule, ${met ? 'done' : 'not yet'}',
              excludeSemantics: true,
              child: Row(
                children: [
                  Icon(
                    met
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: met
                        ? patra.success
                        : showMissing
                            ? colors.error
                            : patra.textTertiary,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      rule,
                      style: context.text.bodySmall?.copyWith(
                        color: !met && showMissing
                            ? colors.error
                            : patra.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
