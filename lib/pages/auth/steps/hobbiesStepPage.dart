import 'package:flutter/material.dart';

import '../../../config/profile_options.dart';
import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

class HobbiesStepPage extends StatefulWidget {
  final ValueChanged<List<String>> onNext;
  final VoidCallback onBack;

  const HobbiesStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
  });

  @override
  State<HobbiesStepPage> createState() => _HobbiesStepPageState();
}

class _HobbiesStepPageState extends State<HobbiesStepPage> {
  List<String> _selected = [];

  void _toggle(String interest) {
    final next = ProfileOptions.toggleInterest(_selected, interest);
    if (next == null) {
      AppSnackbar.show(context,
          'You can pick up to ${ProfileOptions.maxInterests} interests.');
      return;
    }
    setState(() => _selected = next);
  }

  @override
  Widget build(BuildContext context) {
    return SignupStepBody(
      actions: SignupActions(
        secondary: SignupSecondaryButton(
          label: 'Skip',
          onPressed: () => widget.onNext(const []),
        ),
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: _selected.isEmpty
              ? null
              : () => widget.onNext(List.of(_selected)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: AppSpacing.sm),
          SignupHeading(
            title: 'What do you love doing outside class?',
            subtitle: _selected.isEmpty
                ? 'Pick up to ${ProfileOptions.maxInterests}. Shared '
                    'interests make it easier to start a chat.'
                : '${_selected.length}/${ProfileOptions.maxInterests} '
                    'selected',
            emphasizeSubtitle: _selected.isNotEmpty,
          ),
          const SizedBox(height: AppSpacing.xl),
          SignupChipWrap(children: [
            for (final option in ProfileOptions.interests)
              AppSelectableChip(
                label: option.value,
                icon: option.icon,
                selected: _selected.contains(option.value),
                onSelected: (_) => _toggle(option.value),
              ),
          ]),
        ],
      ),
    );
  }
}
