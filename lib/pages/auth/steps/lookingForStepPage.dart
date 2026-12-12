import 'package:flutter/material.dart';

import '../../../config/profile_options.dart';
import '../../../theme/theme.dart';
import '../../../widgets/ui/ui.dart';
import 'signup_widgets.dart';

class LookingForStepPage extends StatefulWidget {
  final ValueChanged<List<String>> onNext;
  final VoidCallback onBack;

  const LookingForStepPage({
    super.key,
    required this.onNext,
    required this.onBack,
  });

  @override
  State<LookingForStepPage> createState() => _LookingForStepPageState();
}

class _LookingForStepPageState extends State<LookingForStepPage> {
  List<String> _selected = [];

  @override
  Widget build(BuildContext context) {
    final onlyOpen =
        _selected.length == 1 && _selected.contains(ProfileOptions.openToAll);
    return SignupStepBody(
      actions: SignupActions(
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
            title: 'What are you looking for?',
            subtitle: _selected.isEmpty
                ? 'Choose as many as you like.'
                : onlyOpen
                    ? 'Open to all connections'
                    : '${_selected.length} selected',
            emphasizeSubtitle: _selected.isNotEmpty,
          ),
          const SizedBox(height: AppSpacing.xl),
          SignupChipWrap(children: [
            for (final option in ProfileOptions.lookingFor)
              AppSelectableChip(
                label: option.value,
                icon: option.icon,
                selected: _selected.contains(option.value),
                onSelected: (_) => setState(() => _selected =
                    ProfileOptions.toggleLookingFor(_selected, option.value)),
              ),
          ]),
        ],
      ),
    );
  }
}
