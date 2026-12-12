import 'package:flutter/material.dart';

import '../../../config/profile_options.dart';
import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

class GenderStepPage extends StatefulWidget {
  final ValueChanged<String> onNext;
  final VoidCallback onBack;

  const GenderStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
  });

  @override
  State<GenderStepPage> createState() => _GenderStepPageState();
}

class _GenderStepPageState extends State<GenderStepPage> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: selected == null ? null : () => widget.onNext(selected),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: AppSpacing.sm),
          const SignupHeading(
            title: 'How do you identify?',
            subtitle: 'Shown on your profile. You can change it later.',
          ),
          const SizedBox(height: AppSpacing.xl),
          SignupChipWrap(children: [
            for (final option in ProfileOptions.genders)
              AppSelectableChip(
                label: option.value,
                icon: option.icon,
                selected: selected == option.value,
                onSelected: (_) => setState(() => _selected = option.value),
              ),
          ]),
        ],
      ),
    );
  }
}
