import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'steps/usernameStepPage.dart';
import 'steps/genderStepPage.dart';
import 'steps/dobStepPage.dart';
import 'steps/lookingForStepPage.dart';
import 'steps/hobbiesStepPage.dart';
import 'steps/photosStepPage.dart';
import 'steps/bioLocationStepPage.dart';
import 'steps/signup_widgets.dart';
import '../../services/profile_service.dart';

/// Profile setup for a signed-in user with a verified email. Shown by
/// AuthGate until the profile is complete, so an interrupted signup resumes
/// here on the next login. Finishing it switches AuthGate to the main app.
class MultiStepSignUpFlow extends StatefulWidget {
  const MultiStepSignUpFlow({Key? key}) : super(key: key);

  @override
  State<MultiStepSignUpFlow> createState() => _MultiStepSignUpFlowState();
}

class _MultiStepSignUpFlowState extends State<MultiStepSignUpFlow> {
  static const int _usernameStep = 0;

  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 7;

  // Data collection variables
  String username = '';
  String selectedGender = '';
  DateTime? dateOfBirth;
  List<String> lookingFor = [];
  List<String> selectedHobbies = [];
  List<XFile> selectedPhotos = [];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToStep(int step) {
    setState(() {
      _currentStep = step;
    });
    _pageController.animateToPage(
      step,
      duration: Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1) _goToStep(_currentStep + 1);
  }

  void _previousStep() {
    if (_currentStep > 0) _goToStep(_currentStep - 1);
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
            'Your progress on this screen will be lost. You can finish setting up your profile next time you log in.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep going')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out')),
        ],
      ),
    );
    if (confirmed == true) await FirebaseAuth.instance.signOut();
  }

  Future<String?> _onUsernameEntered(String value) async {
    try {
      if (!await ProfileService.isUsernameAvailable(value)) {
        return 'That username is already taken. Try another one.';
      }
    } catch (e) {
      return 'Could not check username. Check your connection.';
    }
    username = value;
    _nextStep();
    return null;
  }

  Future<void> _completeSignup(String bio, String location) async {
    if (dateOfBirth == null) {
      _showError('Please add your date of birth.');
      _goToStep(3);
      return;
    }

    try {
      final failedUploads = await ProfileService.completeProfile(
        username: username,
        gender: selectedGender,
        dateOfBirth: dateOfBirth!,
        lookingFor: lookingFor,
        interests: selectedHobbies,
        photos: selectedPhotos,
        bio: bio,
        location: location,
      );
      // AuthGate now switches to the main app.
      if (failedUploads > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '$failedUploads photo(s) could not be uploaded. You can add them from your profile.'),
          ),
        );
      }
    } on UsernameTakenException catch (e) {
      _showError(e.toString());
      _goToStep(_usernameStep);
    } catch (e) {
      print('Error completing profile: $e');
      _showError('Could not create your profile. Please try again.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Widget _buildProgressIndicator() {
    // Account creation and the email code were steps 1 and 2.
    return SignupProgressHeader(
      step: SignupSteps.firstProfileStep + _currentStep,
      actionLabel: 'Sign out',
      onAction: _confirmSignOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // System back goes to the previous step instead of leaving setup.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _previousStep();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              _buildProgressIndicator(),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: NeverScrollableScrollPhysics(), // Disable swipe
                  onPageChanged: (index) {
                    setState(() {
                      _currentStep = index;
                    });
                  },
                  // _KeepAlive keeps each step's input when going back.
                  children: [
                    // Step 1: Username
                    _KeepAlive(
                      child: UsernameStepPage(
                        onNext: _onUsernameEntered,
                        onBack: _previousStep,
                        showBackButton: false,
                      ),
                    ),

                    // Step 2: Gender
                    _KeepAlive(
                      child: GenderStepPage(
                        onNext: (genderValue) {
                          selectedGender = genderValue;
                          _nextStep();
                        },
                        onBack: _previousStep,
                      ),
                    ),

                    // Step 3: Date of Birth
                    _KeepAlive(
                      child: DobStepPage(
                        onNext: (dobValue) {
                          dateOfBirth = dobValue;
                          _nextStep();
                        },
                        onBack: _previousStep,
                      ),
                    ),

                    // Step 4: Looking For
                    _KeepAlive(
                      child: LookingForStepPage(
                        onNext: (lookingForValue) {
                          lookingFor = lookingForValue;
                          _nextStep();
                        },
                        onBack: _previousStep,
                      ),
                    ),

                    // Step 5: Hobbies
                    _KeepAlive(
                      child: HobbiesStepPage(
                        onNext: (hobbies) {
                          selectedHobbies = hobbies;
                          _nextStep();
                        },
                        onBack: _previousStep,
                      ),
                    ),

                    // Step 6: Photos
                    _KeepAlive(
                      child: PhotosStepPage(
                        onNext: (photos) {
                          selectedPhotos = photos;
                          _nextStep();
                        },
                        onBack: _previousStep,
                      ),
                    ),

                    // Step 7: Bio & Location
                    _KeepAlive(
                      child: BioLocationStepPage(
                        onComplete: _completeSignup,
                        onBack: _previousStep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  final Widget child;

  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
