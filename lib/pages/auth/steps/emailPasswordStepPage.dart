import 'package:flutter/material.dart';
import 'dart:async';

class EmailPasswordStepPage extends StatefulWidget {
  final Function(String, String) onNext;
  final VoidCallback onBack;
  final bool showBackButton;

  const EmailPasswordStepPage({
    Key? key,
    required this.onNext,
    required this.onBack,
    this.showBackButton = true,
  }) : super(key: key);

  @override
  State<EmailPasswordStepPage> createState() => _EmailPasswordStepPageState();
}

class _EmailPasswordStepPageState extends State<EmailPasswordStepPage>
    with TickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // Focus nodes for better focus management
  final FocusNode _emailFocusNode = FocusNode();
  final FocusNode _passwordFocusNode = FocusNode();
  final FocusNode _confirmPasswordFocusNode = FocusNode();

  // Debounce timer to reduce rapid state changes
  Timer? _debounceTimer;

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;

  // Error states
  bool _hasEmailError = false;
  bool _hasPasswordError = false;
  bool _hasConfirmPasswordError = false;
  String _emailErrorText = '';
  String _passwordErrorText = '';
  String _confirmPasswordErrorText = '';

  // Animation controllers
  late AnimationController _emailShakeController;
  late AnimationController _passwordShakeController;
  late AnimationController _confirmPasswordShakeController;
  late AnimationController _fadeController;

  late Animation<double> _emailShakeAnimation;
  late Animation<double> _passwordShakeAnimation;
  late Animation<double> _confirmPasswordShakeAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize animation controllers
    _emailShakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _passwordShakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _confirmPasswordShakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    // Initialize animations
    _emailShakeAnimation = Tween<double>(begin: 0.0, end: 10.0).animate(
      CurvedAnimation(parent: _emailShakeController, curve: Curves.elasticIn),
    );
    _passwordShakeAnimation = Tween<double>(begin: 0.0, end: 10.0).animate(
      CurvedAnimation(
          parent: _passwordShakeController, curve: Curves.elasticIn),
    );
    _confirmPasswordShakeAnimation =
        Tween<double>(begin: 0.0, end: 10.0).animate(
      CurvedAnimation(
          parent: _confirmPasswordShakeController, curve: Curves.elasticIn),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeInOut),
    );

    // Start fade in animation
    _fadeController.forward();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    _emailShakeController.dispose();
    _passwordShakeController.dispose();
    _confirmPasswordShakeController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  void _shakeEmailField(String errorMessage) {
    setState(() {
      _hasEmailError = true;
      _emailErrorText = errorMessage;
    });
    _emailShakeController.forward().then((_) {
      _emailShakeController.reverse();
    });

    Future.delayed(Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _hasEmailError = false;
          _emailErrorText = '';
        });
      }
    });
  }

  void _shakePasswordField(String errorMessage) {
    setState(() {
      _hasPasswordError = true;
      _passwordErrorText = errorMessage;
    });
    _passwordShakeController.forward().then((_) {
      _passwordShakeController.reverse();
    });

    Future.delayed(Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _hasPasswordError = false;
          _passwordErrorText = '';
        });
      }
    });
  }

  void _shakeConfirmPasswordField(String errorMessage) {
    setState(() {
      _hasConfirmPasswordError = true;
      _confirmPasswordErrorText = errorMessage;
    });
    _confirmPasswordShakeController.forward().then((_) {
      _confirmPasswordShakeController.reverse();
    });

    Future.delayed(Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _hasConfirmPasswordError = false;
          _confirmPasswordErrorText = '';
        });
      }
    });
  }

  bool _validatePassword(String password) {
    if (password.length < 8) return false;
    if (!password.contains(RegExp(r'[A-Z]'))) return false;
    if (!password.contains(RegExp(r'[a-z]'))) return false;
    if (!password.contains(RegExp(r'[0-9]'))) return false;
    return true;
  }

  void _debouncedSetState(VoidCallback callback) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(callback);
      }
    });
  }

  void _showPasswordRequirementsDialog() {
    final dialogNavigator = Navigator.of(context);
    bool isDialogClosed = false;

    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (BuildContext dialogCtx) {
        return GestureDetector(
          onTap: () => Navigator.of(dialogCtx).pop(),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: GestureDetector(
                onTap: () {}, // Prevent dialog from closing when tapping inside
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 30),
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.2),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_outline,
                        color: Colors.white,
                        size: 40,
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        'Password Requirements',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 15),
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 0.5,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildRequirementItem('At least 8 characters long'),
                            const SizedBox(height: 8),
                            _buildRequirementItem(
                                'Contains uppercase letter (A-Z)'),
                            const SizedBox(height: 8),
                            _buildRequirementItem(
                                'Contains lowercase letter (a-z)'),
                            const SizedBox(height: 8),
                            _buildRequirementItem(
                                'Contains at least one number (0-9)'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Tap anywhere to dismiss',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.7),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ).then((_) {
      isDialogClosed = true;
    });

    // Auto dismiss after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !isDialogClosed) {
        dialogNavigator.pop();
      }
    });
  }

  Widget _buildRequirementItem(String text) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.8),
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 14,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  void _validateAndProceed() {
    setState(() {
      _hasEmailError = false;
      _hasPasswordError = false;
      _hasConfirmPasswordError = false;
      _emailErrorText = '';
      _passwordErrorText = '';
      _confirmPasswordErrorText = '';
    });

    String email = _emailController.text.trim();
    String password = _passwordController.text;
    String confirmPassword = _confirmPasswordController.text;

    bool hasError = false;

    // Email validation
    if (email.isEmpty) {
      _shakeEmailField("Please enter your email address");
      hasError = true;
    } else if (!email.endsWith('@thapar.edu')) {
      _shakeEmailField("Please use your @thapar.edu email address");
      hasError = true;
    } else if (!RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
      _shakeEmailField("Please enter a valid email address");
      hasError = true;
    }

    // Password validation
    if (password.isEmpty) {
      _shakePasswordField("Please enter a password");
      hasError = true;
    } else if (!_validatePassword(password)) {
      _showPasswordRequirementsDialog();
      hasError = true;
    }

    // Confirm password validation
    if (confirmPassword.isEmpty) {
      _shakeConfirmPasswordField("Please confirm your password");
      hasError = true;
    } else if (password != confirmPassword) {
      _shakeConfirmPasswordField("Passwords don't match");
      hasError = true;
    }

    if (!hasError) {
      widget.onNext(email, password);
    }
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    required bool hasError,
    required String errorText,
    required Animation<double> shakeAnimation,
    FocusNode? focusNode,
    bool isPassword = false,
    bool? isPasswordVisible,
    VoidCallback? togglePasswordVisibility,
  }) {
    return AnimatedBuilder(
      animation: shakeAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(shakeAnimation.value, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EFE9), // Classic Hinge Light Cream/Warm Grey
                  borderRadius: BorderRadius.circular(20),
                  border: hasError
                      ? Border.all(color: Colors.red, width: 2)
                      : Border.all(
                          color: const Color(0xFFE5DFD5), width: 1),
                ),
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  obscureText: isPassword && !(isPasswordVisible ?? false),
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[800],
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: hintText,
                    hintStyle: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 16,
                    ),
                    prefixIcon: Icon(
                      icon,
                      color: hasError ? Colors.red : const Color(0xFFB5735A), // Hinge Terracotta Prefix Icon
                      size: 24,
                    ),
                    suffixIcon: isPassword
                        ? IconButton(
                            icon: Icon(
                              (isPasswordVisible ?? false)
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                              color: hasError ? Colors.red : const Color(0xFFB5735A),
                            ),
                            onPressed: togglePasswordVisibility,
                          )
                        : null,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 18,
                    ),
                  ),
                  onChanged: (value) {
                    if (hasError) {
                      setState(() {
                        if (controller == _emailController) {
                          _hasEmailError = false;
                          _emailErrorText = '';
                        } else if (controller == _passwordController) {
                          _hasPasswordError = false;
                          _passwordErrorText = '';
                        } else if (controller == _confirmPasswordController) {
                          _hasConfirmPasswordError = false;
                          _confirmPasswordErrorText = '';
                        }
                      });
                    }
                  },
                ),
              ),

              // Error message
              if (hasError && errorText.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 20, top: 8),
                  child: Text(
                    errorText,
                    style: TextStyle(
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
                      SizedBox(height: isKeyboardOpen ? 10 : 40),

                      // Back button (conditional)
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

                      // Heading
                      Text(
                        'Your Credentials',
                        style: TextStyle(
                          fontSize: isKeyboardOpen ? 22 : 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[800],
                          height: 1.3,
                        ),
                      ),

                      if (!isKeyboardOpen) ...[
                        const SizedBox(height: 15),
                        Text(
                          'We\'ll use your Thapar email to keep your account secure',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                            height: 1.4,
                          ),
                        ),
                      ],

                      SizedBox(height: isKeyboardOpen ? 15 : 40),

                      // Email field
                      _buildTextField(
                        controller: _emailController,
                        hintText: 'Enter your @thapar.edu email',
                        icon: Icons.email_outlined,
                        hasError: _hasEmailError,
                        errorText: _emailErrorText,
                        shakeAnimation: _emailShakeAnimation,
                        focusNode: _emailFocusNode,
                      ),

                      SizedBox(height: isKeyboardOpen ? 12 : 25),

                      // Password field
                      _buildTextField(
                        controller: _passwordController,
                        hintText: 'Create a strong password',
                        icon: Icons.lock_outline,
                        hasError: _hasPasswordError,
                        errorText: _passwordErrorText,
                        shakeAnimation: _passwordShakeAnimation,
                        focusNode: _passwordFocusNode,
                        isPassword: true,
                        isPasswordVisible: _isPasswordVisible,
                        togglePasswordVisibility: () {
                          setState(() {
                            _isPasswordVisible = !_isPasswordVisible;
                          });
                        },
                      ),

                      SizedBox(height: isKeyboardOpen ? 12 : 25),

                      // Confirm password field
                      _buildTextField(
                        controller: _confirmPasswordController,
                        hintText: 'Confirm your password',
                        icon: Icons.lock_outline,
                        hasError: _hasConfirmPasswordError,
                        errorText: _confirmPasswordErrorText,
                        shakeAnimation: _confirmPasswordShakeAnimation,
                        focusNode: _confirmPasswordFocusNode,
                        isPassword: true,
                        isPasswordVisible: _isConfirmPasswordVisible,
                        togglePasswordVisibility: () {
                          setState(() {
                            _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
                          });
                        },
                      ),

                      const Spacer(),

                      SizedBox(height: isKeyboardOpen ? 10 : 20),

                      // Continue button
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: isKeyboardOpen ? 10 : 30),
                        child: GestureDetector(
                          onTap: _isLoading ? null : _validateAndProceed,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 18),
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
                                  : const Text(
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
