import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

class UsernameStepPage extends StatefulWidget {
  static const int minLength = 2;
  static const int maxLength = 20;

  /// Returns an error message (e.g. username taken) or null to continue.
  final Future<String?> Function(String) onNext;
  final VoidCallback onBack;
  final bool showBackButton;

  const UsernameStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
    this.showBackButton = true,
  });

  /// Null when [username] is allowed, otherwise why not.
  static String? validate(String username) {
    if (username.isEmpty) return 'Enter a username';
    if (username.length < minLength) {
      return 'Use at least $minLength characters';
    }
    if (username.length > maxLength) {
      return 'Use $maxLength characters or fewer';
    }
    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
      return 'Use only letters, numbers and underscores';
    }
    return null;
  }

  @override
  State<UsernameStepPage> createState() => _UsernameStepPageState();
}

class _UsernameStepPageState extends State<UsernameStepPage> {
  final _controller = TextEditingController();
  String? _error;
  bool _isChecking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isChecking) return;
    final username = _controller.text.trim();
    final error = UsernameStepPage.validate(username);
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() {
      _isChecking = true;
      _error = null;
    });
    final serverError = await widget.onNext(username);
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _error = serverError;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          isLoading: _isChecking,
          onPressed: _submit,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showBackButton)
            SignupBackButton(onPressed: widget.onBack)
          else
            const SizedBox(height: AppSpacing.xl),
          const SizedBox(height: AppSpacing.sm),
          const SignupHeading(
            title: 'What should we call you?',
            subtitle: 'This is the name people see on your profile.',
          ),
          const SizedBox(height: AppSpacing.xl),
          AppTextField(
            controller: _controller,
            label: 'Username',
            hint: 'e.g. riya_k',
            prefixIcon: Icons.alternate_email_rounded,
            helperText: 'Letters, numbers and underscores.',
            errorText: _error,
            enabled: !_isChecking,
            maxLength: UsernameStepPage.maxLength,
            showCounter: true,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.done,
            // Stop characters that aren't allowed instead of rejecting later.
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_]')),
            ],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SignupNote(
            icon: Icons.lightbulb_outline_rounded,
            boxed: true,
            text: 'Pick something your friends would recognise. You can\'t '
                'change it later.',
          ),
        ],
      ),
    );
  }
}
