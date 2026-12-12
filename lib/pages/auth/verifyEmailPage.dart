import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../utils/api_logger.dart';
import '../../utils/profile_utils.dart';
import '../../theme/theme.dart';
import '../../widgets/ui/ui.dart';
import 'steps/signup_widgets.dart';

/// Shown to signed-in users whose college email isn't verified yet.
///
/// Firebase Auth emails a verification link to their @thapar.edu address.
/// Once they open it, this screen notices (it re-checks every few seconds,
/// when the app comes back to the foreground, and on "I've verified"),
/// refreshes the ID token so Firestore rules see `email_verified == true`,
/// and AuthGate moves on to profile setup.
class VerifyEmailPage extends StatefulWidget {
  final String uid;
  final String email;

  /// Email a link as soon as the screen opens (off in screenshot tests).
  final bool sendEmailOnOpen;

  const VerifyEmailPage({
    super.key,
    required this.uid,
    required this.email,
    this.sendEmailOnOpen = true,
  });

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage>
    with WidgetsBindingObserver {
  static const int _resendSeconds = 60;
  static const Duration _autoCheckEvery = Duration(seconds: 5);

  // Users who already got an email during this app session, so rebuilding or
  // reopening this screen doesn't send another one.
  static final Set<String> _emailSentFor = {};

  Timer? _resendTimer;
  Timer? _autoCheckTimer;
  int _resendIn = 0;
  bool _isSending = false;
  bool _isChecking = false;
  String? _error;
  String? _info;

  String get _email => widget.email;
  bool get _isCollegeEmail => ProfileUtils.isCollegeEmail(_email);

  @override
  void initState() {
    super.initState();
    if (!_isCollegeEmail) return;
    WidgetsBinding.instance.addObserver(this);
    if (widget.sendEmailOnOpen && !_emailSentFor.contains(widget.uid)) {
      _sendLink();
    } else if (_emailSentFor.contains(widget.uid)) {
      _info = 'We sent a verification link to $_email';
    }
    _autoCheckTimer =
        Timer.periodic(_autoCheckEvery, (_) => _check(silent: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resendTimer?.cancel();
    _autoCheckTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the mail app: check straight away.
    if (state == AppLifecycleState.resumed) _check(silent: true);
  }

  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    setState(() => _resendIn = seconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _resendIn--);
      if (_resendIn <= 0) timer.cancel();
    });
  }

  Future<void> _sendLink() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _isSending || _resendIn > 0) return;
    setState(() {
      _isSending = true;
      _error = null;
      _info = null;
    });

    String? error;
    try {
      await ApiLogger.track(
        'Auth',
        'sendEmailVerification',
        user.sendEmailVerification,
        request: {'email': _email},
      );
    } on FirebaseAuthException catch (e) {
      error = e.code == 'too-many-requests'
          ? 'Too many emails sent. Wait a few minutes, then try again.'
          : 'Could not send the email. Please try again.';
    } catch (_) {
      error = 'Could not send the email. Check your connection.';
    }
    if (!mounted) return;

    setState(() {
      _isSending = false;
      if (error == null) {
        _emailSentFor.add(widget.uid);
        _info = 'We sent a verification link to $_email';
      } else {
        _error = error;
      }
    });
    _startResendCountdown(error == null ? _resendSeconds : 30);
  }

  /// Reloads the account to see whether the link was opened. When it was,
  /// the ID token is refreshed and AuthGate (listening to userChanges)
  /// replaces this screen. [silent] checks don't show "not verified yet".
  Future<void> _check({bool silent = false}) async {
    if (_isChecking) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (!silent) {
      setState(() {
        _isChecking = true;
        _error = null;
      });
    }
    _isChecking = true;

    try {
      await user.reload();
      final refreshed = FirebaseAuth.instance.currentUser;
      if (refreshed != null && refreshed.emailVerified) {
        _autoCheckTimer?.cancel();
        // Firestore rules read email_verified from the token.
        await refreshed.getIdToken(true);
        ApiLogger.write('● Auth › email verified for ${refreshed.uid}');
        return;
      }
      if (!silent && mounted) {
        setState(() => _error =
            "Not verified yet. Open the link in the email, then tap \"I've verified\".");
      }
    } catch (_) {
      if (!silent && mounted) {
        setState(() => _error = 'Could not check. Check your connection.');
      }
    } finally {
      _isChecking = false;
      if (mounted && !silent) setState(() {});
    }
  }

  Future<void> _useAnotherEmail() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Use a different email?',
      message: 'You\'ll be signed out so you can sign up again with the '
          'right @${ProfileUtils.collegeDomain} address.',
      confirmLabel: 'Sign out',
    );
    if (confirmed) await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCollegeEmail) {
      return Scaffold(
        body: SafeArea(
          child: AppEmptyState(
            icon: Icons.school_outlined,
            title: 'College email required',
            message: 'Patra is only for students with an '
                '@${ProfileUtils.collegeDomain} email, so $_email can\'t be '
                'used. Sign out, then sign up with your college email.',
            actionLabel: 'Sign out',
            onAction: () => FirebaseAuth.instance.signOut(),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SignupProgressHeader(
              step: SignupSteps.verifyEmail,
              actionLabel: 'Wrong email?',
              onAction: _useAnotherEmail,
            ),
            Expanded(
              child: SignupStepBody(
                actions: SignupActions(
                  primary: SignupPrimaryButton(
                    label: "I've verified",
                    isLoading: _isChecking,
                    onPressed: () => _check(),
                  ),
                ),
                child: _buildLinkInstructions(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkInstructions() {
    final colors = context.colors;
    final patra = context.patra;
    final canResend = !_isSending && _resendIn <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xl),
        ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.mark_email_unread_outlined,
                size: 36, color: colors.primary),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        SignupHeading(
          title: 'Check your college email',
          subtitle: 'We sent a verification link to $_email',
        ),
        const SizedBox(height: AppSpacing.xl),
        _step(
            1,
            'Open the email from Patra. The sender is '
            'noreply@patra-dating-app.firebaseapp.com.'),
        _step(2, 'Tap the link. A page will say your email is verified.'),
        _step(3, "Come back here. We'll move on automatically."),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AuthErrorBanner(message: _error!),
        ] else if (_info != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: SignupNote(
              icon: Icons.check_circle_outline_rounded,
              text: _info!,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text("Didn't get it?",
                style: context.text.bodyMedium
                    ?.copyWith(color: patra.textSecondary)),
            AppButton.text(
              label: _isSending
                  ? 'Sending…'
                  : _resendIn > 0
                      ? 'Resend in ${_resendIn}s'
                      : 'Resend link',
              size: AppButtonSize.small,
              onPressed: canResend ? _sendLink : null,
            ),
          ],
        ),
        Text(
          'It can take a minute to arrive. Check your spam or junk folder '
          'too.',
          style: context.text.bodySmall?.copyWith(color: patra.textSecondary),
        ),
      ],
    );
  }

  Widget _step(int number, String text) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Semantics(
        label: 'Step $number. $text',
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 12,
              backgroundColor: colors.primary,
              child: Text(
                '$number',
                style:
                    context.text.labelMedium?.copyWith(color: colors.onPrimary),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(text, style: context.text.bodyLarge)),
          ],
        ),
      ),
    );
  }
}
