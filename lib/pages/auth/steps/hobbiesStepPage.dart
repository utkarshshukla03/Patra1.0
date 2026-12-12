import 'package:flutter/material.dart';
import '../../../config/profile_options.dart';
import 'signup_widgets.dart';

class HobbiesStepPage extends StatefulWidget {
  final Function(List<String>) onNext;
  final VoidCallback onBack;

  const HobbiesStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
  }) : super(key: key);

  @override
  State<HobbiesStepPage> createState() => _HobbiesStepPageState();
}

class _HobbiesStepPageState extends State<HobbiesStepPage>
    with TickerProviderStateMixin {
  List<String> selectedHobbies = [];
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final List<ProfileOption> trendingHobbies = ProfileOptions.interests;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    // Start fade in animation
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  void _toggleHobby(String hobby) {
    final next = ProfileOptions.toggleInterest(selectedHobbies, hobby);
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'You can pick up to ${ProfileOptions.maxInterests} interests.'),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    setState(() => selectedHobbies = next);
  }

  void _proceedToNext() {
    widget.onNext(List.of(selectedHobbies));
  }

  Widget _buildHobbyChip(ProfileOption hobby) {
    bool isSelected = selectedHobbies.contains(hobby.value);

    return Semantics(
      button: true,
      selected: isSelected,
      label: hobby.value,
      child: GestureDetector(
        onTap: () => _toggleHobby(hobby.value),
        child: AnimatedContainer(
          duration: Duration(milliseconds: 200),
          margin: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? hobby.color.withOpacity(0.1)
                : Colors.grey.withOpacity(0.05),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: isSelected ? hobby.color : Colors.grey.withOpacity(0.3),
              width: isSelected ? 2 : 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: hobby.color.withOpacity(0.2),
                      spreadRadius: 1,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hobby.icon,
                size: 20,
                color: isSelected ? hobby.color : Colors.grey[600],
              ),
              SizedBox(width: 8),
              Text(
                hobby.value,
                style: TextStyle(
                  color: isSelected ? hobby.color : Colors.grey[700],
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SignupStepBody(
        actions: SignupActions(
          secondary: SignupSecondaryButton(
            label: 'Skip',
            onPressed: () => widget.onNext([]),
          ),
          primary: SignupPrimaryButton(
            label: 'Continue',
            onPressed: selectedHobbies.isNotEmpty ? _proceedToNext : null,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SignupBackButton(onPressed: widget.onBack),
            const SizedBox(height: 16),
            SignupHeading(
              title: 'What do you love doing outside class?',
              subtitle: selectedHobbies.isEmpty
                  ? 'Pick up to ${ProfileOptions.maxInterests} interests. They help you find people like you.'
                  : '${selectedHobbies.length}/${ProfileOptions.maxInterests} selected',
              subtitleColor: selectedHobbies.isEmpty ? null : Colors.pink[600],
            ),
            const SizedBox(height: 24),
            Wrap(
              children: trendingHobbies
                  .map((hobby) => _buildHobbyChip(hobby))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
