import 'package:flutter/material.dart';

import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

/// Last sign-up step: optional bio and location, then the profile is saved.
class BioLocationStepPage extends StatefulWidget {
  static const int maxBioLength = 500;

  final Future<void> Function(String bio, String location) onComplete;
  final VoidCallback onBack;

  const BioLocationStepPage({
    super.key,
    required this.onComplete,
    required this.onBack,
  });

  @override
  State<BioLocationStepPage> createState() => _BioLocationStepPageState();
}

class _BioLocationStepPageState extends State<BioLocationStepPage> {
  final _bio = TextEditingController();
  final _location = TextEditingController();
  final _locationFocus = FocusNode();
  bool _isLoading = false;

  @override
  void dispose() {
    _bio.dispose();
    _location.dispose();
    _locationFocus.dispose();
    super.dispose();
  }

  Future<void> _finish({bool skip = false}) async {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await widget.onComplete(
        skip ? '' : _bio.text.trim(),
        skip ? '' : _location.text.trim(),
      );
    } finally {
      // On success this page is replaced; on failure let the user retry.
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignupStepBody(
      actions: SignupActions(
        secondary: SignupSecondaryButton(
          label: 'Skip',
          onPressed: _isLoading ? null : () => _finish(skip: true),
        ),
        primary: SignupPrimaryButton(
          label: 'Finish',
          icon: Icons.check_rounded,
          isLoading: _isLoading,
          onPressed: _finish,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: _isLoading ? null : widget.onBack),
          const SizedBox(height: AppSpacing.sm),
          const SignupHeading(
            title: 'Tell people a little about you',
            subtitle: 'Both are optional, and you can change them later '
                'from your profile.',
          ),
          const SizedBox(height: AppSpacing.xl),
          AppTextField(
            controller: _bio,
            label: 'About you',
            hint: 'What do you love? What makes you laugh?',
            enabled: !_isLoading,
            minLines: 3,
            maxLines: 6,
            maxLength: BioLocationStepPage.maxBioLength,
            showCounter: true,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: _location,
            focusNode: _locationFocus,
            label: 'Where you\'re based',
            hint: 'e.g. Patiala, or your home city',
            prefixIcon: Icons.location_on_outlined,
            helperText: 'Shown on your profile. Don\'t add your hostel or '
                'room number.',
            enabled: !_isLoading,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _finish(),
          ),
        ],
      ),
    );
  }
}
