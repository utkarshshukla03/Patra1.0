import 'package:flutter/material.dart';
import 'signup_widgets.dart';

class BioLocationStepPage extends StatefulWidget {
  final Future<void> Function(String, String) onComplete;
  final VoidCallback onBack;

  const BioLocationStepPage({
    Key? key,
    required this.onComplete,
    required this.onBack,
  }) : super(key: key);

  @override
  State<BioLocationStepPage> createState() => _BioLocationStepPageState();
}

class _BioLocationStepPageState extends State<BioLocationStepPage>
    with TickerProviderStateMixin {
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  bool _isLoading = false;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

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
    _bioController.dispose();
    _locationController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _completeSignup({bool skip = false}) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
    });

    try {
      await widget.onComplete(
        skip ? '' : _bioController.text.trim(),
        skip ? '' : _locationController.text.trim(),
      );
    } finally {
      // On success this page is replaced; on failure let the user retry.
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    int maxLines = 1,
    int? maxLength,
    String? helperText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLength,
        style: TextStyle(
          fontSize: 16,
          color: Colors.grey[800],
          fontWeight: FontWeight.w500,
          height: 1.4,
        ),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: hintText,
          helperText: helperText,
          helperStyle: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
          ),
          hintStyle: TextStyle(
            color: Colors.grey[500],
            fontSize: 16,
          ),
          prefixIcon: Icon(
            icon,
            color: Colors.grey[600],
            size: 24,
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 20,
            vertical: maxLines > 1 ? 20 : 18,
          ),
          counterStyle: TextStyle(
            color: Colors.grey[500],
            fontSize: 12,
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
            onPressed: _isLoading ? null : () => _completeSignup(skip: true),
          ),
          primary: SignupPrimaryButton(
            label: 'Finish',
            icon: Icons.check_circle,
            isLoading: _isLoading,
            onPressed: _completeSignup,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SignupBackButton(onPressed: _isLoading ? () {} : widget.onBack),
            const SizedBox(height: 16),
            const SignupHeading(
              title: 'Tell us a little about yourself',
              subtitle:
                  'Both are optional, and you can change them later from your profile.',
            ),
            const SizedBox(height: 32),

            // Bio field
            Text(
              'About you',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _bioController,
              hintText:
                  'What\'s your story? What do you love? What makes you laugh?',
              icon: Icons.person_outline,
              maxLines: 5,
              maxLength: 500,
            ),

            const SizedBox(height: 24),

            // Location field
            Text(
              'Where you\'re based',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _locationController,
              hintText: 'e.g. Patiala, or your home city',
              icon: Icons.location_on_outlined,
              helperText:
                  'Shown on your profile. Don\'t add your hostel or room number.',
            ),
          ],
        ),
      ),
    );
  }
}
