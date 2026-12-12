import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/email_otp_service.dart';
import '../../utils/profile_utils.dart';
import 'steps/signup_widgets.dart';

/// Shown to signed-in users whose college email isn't verified yet.
///
/// A 6-digit code is emailed to their @thapar.edu address; entering it marks
/// the account verified and AuthGate moves on to profile setup.
class VerifyEmailPage extends StatefulWidget {
  final String uid;
  final String email;

  /// Email a code as soon as the screen opens (off in screenshot tests).
  final bool sendCodeOnOpen;

  const VerifyEmailPage({
    super.key,
    required this.uid,
    required this.email,
    this.sendCodeOnOpen = true,
  });

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  static const int _codeLength = 6;
  static const int _resendSeconds = 60;

  // Users who already got a code during this app session, so rebuilding or
  // reopening this screen doesn't send another email.
  static final Set<String> _codeSentFor = {};

  final TextEditingController _codeController = TextEditingController();
  Timer? _resendTimer;
  int _resendIn = 0;
  bool _isSending = false;
  bool _isVerifying = false;
  String? _error;
  String? _info;

  String get _email => widget.email;
  bool get _isCollegeEmail => ProfileUtils.isCollegeEmail(_email);

  @override
  void initState() {
    super.initState();
    if (widget.sendCodeOnOpen &&
        _isCollegeEmail &&
        !_codeSentFor.contains(widget.uid)) {
      _sendCode();
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _codeController.dispose();
    super.dispose();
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

  Future<void> _sendCode() async {
    if (_isSending || _resendIn > 0) return;
    setState(() {
      _isSending = true;
      _error = null;
      _info = null;
    });

    final result = await EmailOtpService.sendCode();
    if (!mounted) return;

    setState(() {
      _isSending = false;
      if (result.isSuccess) {
        _codeSentFor.add(widget.uid);
        _info = 'We sent a 6-digit code to $_email';
      } else {
        _error = result.error;
      }
    });
    _startResendCountdown(
        result.isSuccess ? _resendSeconds : (result.retryAfterSeconds ?? 0));
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != _codeLength) {
      setState(() => _error = 'Enter the 6-digit code from the email.');
      return;
    }
    if (_isVerifying) return;

    setState(() {
      _isVerifying = true;
      _error = null;
    });
    final result = await EmailOtpService.verifyCode(code);
    if (!mounted) return;

    // On success AuthGate replaces this screen.
    setState(() {
      _isVerifying = false;
      if (!result.isSuccess) {
        _error = result.error;
        _codeController.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isCollegeEmail) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: _buildNotCollege(),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            SignupProgressHeader(
              step: SignupSteps.verifyEmail,
              actionLabel: 'Change email',
              onAction: () => FirebaseAuth.instance.signOut(),
            ),
            Expanded(
                child: SignupStepBody(
                    actions: SignupActions(
                      primary: SignupPrimaryButton(
                        label: 'Verify',
                        isLoading: _isVerifying,
                        onPressed: _verify,
                      ),
                    ),
                    child: _buildCodeEntry())),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeEntry() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 40),
        SignupHeading(
          title: 'Check your college email',
          subtitle: 'Enter the 6-digit code we sent to\n$_email',
        ),
        const SizedBox(height: 32),
        TextField(
          controller: _codeController,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: _codeLength,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
              fontSize: 28, letterSpacing: 12, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            counterText: '',
            hintText: '------',
            hintStyle: TextStyle(color: Colors.grey[400], letterSpacing: 12),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color:
                    _error != null ? Colors.red : Colors.grey.withOpacity(0.3),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                  color: _error != null ? Colors.red : Colors.pink, width: 2),
            ),
          ),
          onChanged: (value) {
            if (_error != null) setState(() => _error = null);
            if (value.length == _codeLength) _verify();
          },
          onSubmitted: (_) => _verify(),
        ),
        if (_error != null || _info != null)
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 4),
            child: Text(
              _error ?? _info!,
              style: TextStyle(
                fontSize: 14,
                color: _error != null ? Colors.red : Colors.grey.shade700,
                fontWeight: _error != null ? FontWeight.w500 : null,
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text("Didn't get it?", style: TextStyle(color: Colors.grey[600])),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.pink),
              onPressed: (_isSending || _resendIn > 0) ? null : _sendCode,
              child: Text(_isSending
                  ? 'Sending...'
                  : _resendIn > 0
                      ? 'Resend in ${_resendIn}s'
                      : 'Resend code'),
            ),
          ],
        ),
        Text(
          'It can take a minute to arrive. Check your spam or junk folder too.',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _buildNotCollege() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.block, size: 72, color: Colors.pink),
        const SizedBox(height: 24),
        const Text(
          'College email required',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(
          'Patra is only for students with an @${ProfileUtils.collegeDomain} email. '
          'This account ($_email) can\'t be used. Please sign out and sign up '
          'with your college email.',
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 16, color: Colors.grey.shade700, height: 1.4),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: () => FirebaseAuth.instance.signOut(),
          child: const Text('Sign out'),
        ),
      ],
    );
  }
}
