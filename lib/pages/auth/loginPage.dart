import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../resources/auth_method.dart';
import '../../theme/theme.dart';
import '../../utils/profile_utils.dart';
import '../../widgets/ui/ui.dart';
import 'createAccountPage.dart';
import 'steps/signup_widgets.dart';

/// Log in with a college email and password. On success AuthGate (the app
/// root) switches screens by itself.
class LoginPage extends StatefulWidget {
  /// Signs in; returns "Success" or an error message. Defaults to
  /// [AuthMethods.loginUser]; tests pass their own.
  final Future<String> Function(String email, String password)? signIn;

  /// Emails a reset link; returns "Success" or an error message. Defaults
  /// to [AuthMethods.resetPassword].
  final Future<String> Function(String email)? sendReset;

  const LoginPage({super.key, this.signIn, this.sendReset});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _isLoading = false;
  bool _sendingReset = false;
  String? _emailError;
  String? _passwordError;
  String? _formError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String? _checkEmail(String email) {
    if (email.isEmpty) return 'Enter your college email';
    if (!ProfileUtils.isCollegeEmail(email)) {
      return AuthMethods.collegeEmailError;
    }
    return null;
  }

  Future<void> _logIn() async {
    if (_isLoading) return;
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _formError = null;
      _emailError = _checkEmail(email);
      _passwordError = password.isEmpty ? 'Enter your password' : null;
    });
    if (_emailError != null || _passwordError != null) return;

    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    final signIn = widget.signIn ??
        (String e, String p) => AuthMethods().loginUser(email: e, password: p);
    final result = await signIn(email, password);
    if (!mounted) return;

    if (result == 'Success') {
      // Lets password managers offer to save the login.
      TextInput.finishAutofillContext();
      return;
    }
    setState(() {
      _isLoading = false;
      if (result.contains('Invalid email or password')) {
        // Firebase doesn't say which one is wrong, on purpose.
        _passwordError = 'Email or password is incorrect.';
      } else if (result.toLowerCase().contains('valid email') ||
          result.contains('@${ProfileUtils.collegeDomain}')) {
        _emailError = result;
      } else {
        _formError = result;
      }
    });
  }

  // Firebase emails a secure reset link; the password is changed from that
  // link, never inside the app.
  Future<void> _forgotPassword() async {
    if (_sendingReset) return;
    final email = _email.text.trim();
    final error = _checkEmail(email);
    if (error != null) {
      setState(() => _emailError = email.isEmpty
          ? 'Enter your email above, then tap "Forgot password?"'
          : error);
      return;
    }

    setState(() {
      _sendingReset = true;
      _emailError = null;
      _formError = null;
    });
    final sendReset =
        widget.sendReset ?? (String e) => AuthMethods().resetPassword(email: e);
    final result = await sendReset(email);
    if (!mounted) return;
    setState(() => _sendingReset = false);

    if (result != 'Success') {
      setState(() => _formError = result);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check your email'),
        content: Text(
          'If there\'s an account for $email, we\'ve sent a link to reset '
          'your password. Open it, choose a new password, then log in here.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _createAccount() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const CreateAccountPage(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final compact = height < 760;
    // Size the artwork to the screen so the form and "Create an account"
    // both fit without scrolling on common phones.
    final artHeight = (height * 0.18).clamp(96.0, 200.0);

    const verticalPadding = AppSpacing.lg;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: verticalPadding,
            ),
            child: AutofillGroup(
              // At least screen height. Spare height is split into three
              // equal gaps (the empty box makes the extra one): two above
              // "New to Patra?" and one below, plus a fixed 24px under the
              // button, so it sits low without hugging the edge. On short
              // screens everything scrolls.
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: viewport.maxHeight - verticalPadding * 2,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AuthWidth(child: _buildForm(context, compact, artHeight)),
                    const SizedBox.shrink(),
                    AuthWidth(child: _buildSignUp(context)),
                    // Keeps the button clear of the bottom edge.
                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, bool compact, double artHeight) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: compact ? AppSpacing.sm : AppSpacing.xxl),
        Semantics(
          header: true,
          child: Text(
            'Patra',
            textAlign: TextAlign.center,
            style: context.text.displaySmall?.copyWith(
              fontSize: 48,
              color: colors.primary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Meet people on your campus',
          textAlign: TextAlign.center,
          style: context.text.bodyLarge
              ?.copyWith(color: context.patra.textSecondary),
        ),
        ExcludeSemantics(
          child: SizedBox(
            height: artHeight,
            child: Image.asset(
              'assets/Talk.webp',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          controller: _email,
          label: 'College email',
          hint: 'yourname@${ProfileUtils.collegeDomain}',
          prefixIcon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [
            AutofillHints.email,
            AutofillHints.username,
          ],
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
          hint: 'Your password',
          prefixIcon: Icons.lock_outline_rounded,
          isPassword: true,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          errorText: _passwordError,
          enabled: !_isLoading,
          onChanged: (_) {
            if (_passwordError != null || _formError != null) {
              setState(() => _passwordError = _formError = null);
            }
          },
          onSubmitted: (_) => _logIn(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton.text(
            label: 'Forgot password?',
            size: AppButtonSize.small,
            isLoading: _sendingReset,
            onPressed: _isLoading ? null : _forgotPassword,
          ),
        ),
        if (_formError != null) ...[
          AuthErrorBanner(message: _formError!),
          const SizedBox(height: AppSpacing.lg),
        ] else
          const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'Log in',
          expand: true,
          isLoading: _isLoading,
          onPressed: _logIn,
        ),
      ],
    );
  }

  Widget _buildSignUp(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.xxl),
        // The dividers share all the leftover width, so the label
        // stays centred. Its width is capped so it wraps instead
        // of overflowing at large text sizes.
        LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              const Expanded(child: Divider()),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.6,
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    'New to Patra?',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium
                        ?.copyWith(color: context.patra.textSecondary),
                  ),
                ),
              ),
              const Expanded(child: Divider()),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton.secondary(
          label: 'Create an account',
          expand: true,
          onPressed: _isLoading ? null : _createAccount,
        ),
      ],
    );
  }
}
