import 'package:flutter/material.dart';
import '../../../config/profile_options.dart';
import 'signup_widgets.dart';

class LookingForStepPage extends StatefulWidget {
  final Function(List<String>) onNext;
  final VoidCallback onBack;

  const LookingForStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<LookingForStepPage> createState() => _LookingForStepPageState();
}

class _LookingForStepPageState extends State<LookingForStepPage> {
  List<String> selectedPreferences = [];

  final List<ProfileOption> lookingForOptions = ProfileOptions.lookingFor;

  void _togglePreference(String preference) {
    setState(() {
      selectedPreferences =
          ProfileOptions.toggleLookingFor(selectedPreferences, preference);
    });
  }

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
    final onlyOpen =
        selectedPreferences.length == 1 && selectedPreferences.contains(ProfileOptions.openToAll);
    return SignupStepBody(
      actions: SignupActions(
        primary: SignupPrimaryButton(
          label: 'Continue',
          onPressed: selectedPreferences.isNotEmpty
              ? () => widget.onNext(List.of(selectedPreferences))
              : null,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SignupBackButton(onPressed: widget.onBack),
          const SizedBox(height: 16),
          SignupHeading(
            title: 'I\'m looking for',
            subtitle: selectedPreferences.isEmpty
                ? 'What kind of connection are you seeking? You can choose more than one.'
                : onlyOpen
                    ? 'Open to all connections'
                    : '${selectedPreferences.length} selected',
            subtitleColor:
                selectedPreferences.isEmpty ? null : Colors.pink[600],
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: lookingForOptions.map((option) {
              return _buildOptionChip(
                label: option.value,
                icon: option.icon,
                color: option.color,
                isSelected: selectedPreferences.contains(option.value),
                onTap: () => _togglePreference(option.value),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
