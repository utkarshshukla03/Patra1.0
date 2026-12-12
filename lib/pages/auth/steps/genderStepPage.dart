import 'package:flutter/material.dart';
import '../../../config/profile_options.dart';
import 'signup_widgets.dart';

class GenderStepPage extends StatefulWidget {
  final Function(String) onNext;
  final VoidCallback onBack;

  const GenderStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<GenderStepPage> createState() => _GenderStepPageState();
}

class _GenderStepPageState extends State<GenderStepPage> {
  String? selectedGender;

  final List<ProfileOption> genderOptions = ProfileOptions.genders;

  Widget _buildOptionChip({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color : Colors.grey[100],
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: isSelected ? color : Colors.grey[300]!,
              width: 1.5,
            ),
          ),
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: isSelected ? Colors.white : color, size: 18),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: selectedGender != null
              ? () => widget.onNext(selectedGender!)
              : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: 16),
          const SignupHeading(
            title: 'I am a',
            subtitle: 'This helps us show you to the right people',
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: genderOptions.map((option) {
              return _buildOptionChip(
                label: option.value,
                icon: option.icon,
                color: option.color,
                isSelected: selectedGender == option.value,
                onTap: () => setState(() => selectedGender = option.value),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
