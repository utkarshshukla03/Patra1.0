import 'package:flutter/material.dart';
import 'dart:math';

class UsernameStepPage extends StatefulWidget {
  final Function(String) onNext;
  final VoidCallback onBack;
  final bool showBackButton;

  const UsernameStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
    this.showBackButton = true,
  }) : super(key: key);

  @override
  State<UsernameStepPage> createState() => _UsernameStepPageState();
}

class _UsernameStepPageState extends State<UsernameStepPage>
    with TickerProviderStateMixin {
  final TextEditingController _usernameController = TextEditingController();
  late String _randomPrompt;
  bool _hasError = false;
  String _errorText = '';

  // Animation controllers
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  final List<String> _psychologicalPrompts = [
    "What should we call you while you're here?",
    "How do your friends usually introduce you?",
    "If someone wants to grab your attention, what name do they shout?",
    "The name that feels most you is…?",
    "What do you want your matches to see first?",
    "How do people who love you call you?",
    "The vibe you want to give people with your name is…?",
    "What's your 'go-to' name in social circles?",
    "What name feels most natural when you hear it?",
    "If this app became your favorite story, what name would you use as the main character?",
  ];

  @override
  void initState() {
    super.initState();
    _randomPrompt =
        _psychologicalPrompts[Random().nextInt(_psychologicalPrompts.length)];

    // Initialize animations
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0.0, end: 10.0).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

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
    _usernameController.dispose();
    _shakeController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    setState(() {
      _hasError = true;
      _errorText = message;
    });

    _shakeController.forward().then((_) {
      _shakeController.reverse();
    });

    // Clear error after 4 seconds
    Future.delayed(Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _hasError = false;
          _errorText = '';
        });
      }
    });
  }

  bool _hasEmoji(String text) {
    return text.runes.any((rune) {
      return (rune >= 0x1F300 && rune <= 0x1F5FF) || // Misc Symbols and Pictographs
             (rune >= 0x1F600 && rune <= 0x1F64F) || // Emoticons
             (rune >= 0x1F680 && rune <= 0x1F6FF) || // Transport and Map Symbols
             (rune >= 0x1F900 && rune <= 0x1F9FF) || // Supplemental Symbols and Pictographs
             (rune >= 0x1F1E6 && rune <= 0x1F1FF) || // Flags
             (rune >= 0x2600 && rune <= 0x26FF) ||   // Miscellaneous Symbols
             (rune >= 0x2700 && rune <= 0x27BF) ||   // Dingbats
             (rune >= 0xFE00 && rune <= 0xFE0F) ||   // Variation Selectors
             (rune >= 0x1FA70 && rune <= 0x1FAFF);   // Symbols and Pictographs Extended-A
    });
  }

  void _validateAndProceed() {
    String username = _usernameController.text.trim();

    if (username.isEmpty) {
      _showError("Please enter a username");
      return;
    }

    if (!RegExp(r'[a-zA-Z]').hasMatch(username)) {
      _showError("Username must contain at least one letter");
      return;
    }

    if (_hasEmoji(username)) {
      _showError("Username cannot contain emojis");
      return;
    }

    // Store the data immediately and proceed
    widget.onNext(username);
  }

  void _validateRealTime() {
    String username = _usernameController.text.trim();

    // Clear any existing errors for real-time validation
    if (_hasError) {
      setState(() {
        _hasError = false;
        _errorText = '';
      });
    }

    if (username.isNotEmpty && !RegExp(r'[a-zA-Z]').hasMatch(username)) {
      _showError("Username must contain at least one letter");
    } else if (username.isNotEmpty && _hasEmoji(username)) {
      _showError("Username cannot contain emojis");
    }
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
                      SizedBox(height: isKeyboardOpen ? 10 : 40),

                      // Back button (if needed)
                      if (widget.showBackButton)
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

                      SizedBox(height: isKeyboardOpen ? 10 : (widget.showBackButton ? 20 : 60)),

                      // App name/branding
                      if (!isKeyboardOpen)
                        Center(
                          child: Column(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB5735A), // Classic Hinge Terracotta
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFB5735A).withOpacity(0.2),
                                      spreadRadius: 1,
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.person_add,
                                  size: 40,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 15),
                              Text(
                                'PremPatra',
                                style: TextStyle(
                                  fontFamily: 'StyleScript',
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey[800],
                                ),
                              ),
                            ],
                          ),
                        ),

                      SizedBox(height: isKeyboardOpen ? 15 : 60),

                      // Psychological prompt heading
                      Text(
                        _randomPrompt,
                        style: TextStyle(
                          fontSize: isKeyboardOpen ? 22 : 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),

                      SizedBox(height: isKeyboardOpen ? 15 : 40),

                      // Username input field with animation
                      AnimatedBuilder(
                        animation: _shakeAnimation,
                        builder: (context, child) {
                          return Transform.translate(
                            offset: Offset(_shakeAnimation.value, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3EFE9), // Classic Hinge Light Cream/Warm Grey
                                    borderRadius: BorderRadius.circular(20),
                                    border: _hasError
                                        ? Border.all(color: Colors.red, width: 2)
                                        : Border.all(
                                            color: const Color(0xFFE5DFD5),
                                            width: 1),
                                  ),
                                  child: TextField(
                                    controller: _usernameController,
                                    style: TextStyle(
                                      fontSize: 18,
                                      color: Colors.grey[800],
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: InputDecoration(
                                      border: InputBorder.none,
                                      hintText: 'Enter your username',
                                      hintStyle: TextStyle(
                                        color: Colors.grey[500],
                                        fontSize: 18,
                                      ),
                                      prefixIcon: Icon(
                                        Icons.person_outline,
                                        color: _hasError
                                            ? Colors.red
                                            : const Color(0xFFB5735A), // Hinge Terracotta Prefix Icon
                                        size: 24,
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 20,
                                      ),
                                    ),
                                    onChanged: (value) {
                                      // Immediate validation as user types
                                      _validateRealTime();
                                    },
                                    onSubmitted: (value) => _validateAndProceed(),
                                  ),
                                ),

                                // Error message
                                if (_hasError && _errorText.isNotEmpty)
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(left: 20, top: 8),
                                    child: Text(
                                      _errorText,
                                      style: const TextStyle(
                                        color: Colors.red,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),

                      // Helpful tip
                      if (!isKeyboardOpen) ...[
                        const SizedBox(height: 30),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFFB5735A).withOpacity(0.05),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xFFB5735A).withOpacity(0.2)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.lightbulb_outline,
                                color: Color(0xFFB5735A),
                                size: 24,
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Text(
                                  'Choose any name you like! This is how your matches will see you on Patra.',
                                  style: TextStyle(
                                    color: const Color(0xFFB5735A).withOpacity(0.9),
                                    fontSize: 14,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const Spacer(),

                      // Continue button
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: isKeyboardOpen ? 10 : 30),
                        child: GestureDetector(
                          onTap: _validateAndProceed,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFB5735A),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Center(
                              child: Text(
                                'Continue',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
