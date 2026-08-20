import 'package:flutter/material.dart';

class BioLocationStepPage extends StatefulWidget {
  final Function(String) onComplete;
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
    _fadeController.dispose();
    super.dispose();
  }

  void _completeSignup() async {
    setState(() {
      _isLoading = true;
    });

    // Add a small delay for better UX
    await Future.delayed(const Duration(milliseconds: 500));

    widget.onComplete(
      _bioController.text.trim(),
    );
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
        color: const Color(0xFFF3EFE9), // Light Warm Grey/Cream
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5DFD5), width: 1),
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
            color: const Color(0xFFB5735A), // Beautiful Terracotta Prefix Icon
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
    final bool isKeyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    return FadeTransition(
      opacity: _fadeAnimation,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 25.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Back button
                      GestureDetector(
                        onTap: widget.onBack,
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.arrow_back_ios,
                            color: Colors.grey[600],
                            size: 24,
                          ),
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Heading
                      Text(
                        'About You',
                        style: TextStyle(
                          fontSize: isKeyboardOpen ? 24 : 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 20 : 35),

                      _buildTextField(
                        controller: _bioController,
                        hintText: 'Tell us a bit about yourself...',
                        icon: Icons.person_outline,
                        maxLines: isKeyboardOpen ? 2 : 5,
                        maxLength: 500,
                      ),

                      const Spacer(),

                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Complete button (Full width)
                      GestureDetector(
                        onTap: _isLoading ? null : _completeSignup,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: _isLoading
                                ? Colors.grey[300]
                                : const Color(0xFFB5735A),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Center(
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'Complete Setup',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Icon(
                                        Icons.check_circle,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 10 : 30),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
