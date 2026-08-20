import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'steps/usernameStepPage.dart';
import 'steps/emailPasswordStepPage.dart';
import 'steps/genderStepPage.dart';
import 'steps/dobStepPage.dart';
import 'steps/lookingForStepPage.dart';
import 'steps/hobbiesStepPage.dart';
import 'steps/photosStepPage.dart';
import 'steps/bioLocationStepPage.dart';
import 'steps/promptsStepPage.dart';
import '../../resources/auth_method.dart';
import '../../widgets/main_navigation_wrapper.dart';
import '../../services/cloudinary_service.dart';

class MultiStepSignUpFlow extends StatefulWidget {
  const MultiStepSignUpFlow({Key? key}) : super(key: key);

  @override
  State<MultiStepSignUpFlow> createState() => _MultiStepSignUpFlowState();
}

class _MultiStepSignUpFlowState extends State<MultiStepSignUpFlow> {
  static const Color _classicNavy = Color(0xFF1A1A1A); // Minimal Hinge Charcoal
  static const Color _classicGold = Color(0xFFB5735A); // Classic Hinge Terracotta
  static const Color _classicCream = Color(0xFFFCFAF6); // Premium Hinge Cream/Warm Off-white

  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 9;

  // Data collection variables with validation states
  Map<String, dynamic> _registrationData = {
    'email': '',
    'password': '',
    'username': '',
    'gender': '',
    'dateOfBirth': null,
    'lookingFor': <String>[],
    'hobbies': <String>[],
    'photos': <XFile>[],
    'bio': '',
    'location': '',
    'prompts': <Map<String, String>>[], // Prompts list
  };

  // Step validation states
  Map<int, bool> _stepValidationStates = {
    0: false, // Email & Password
    1: false, // Username
    2: false, // Gender
    3: false, // Date of Birth
    4: false, // Looking For
    5: false, // Hobbies
    6: false, // Photos
    7: false, // Prompts
    8: false, // Bio & Location (Final Step)
  };

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep < _totalSteps - 1) {
      setState(() {
        _currentStep++;
      });
      _pageController.nextPage(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
      _pageController.previousPage(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  // Store data for current step and validate
  void _storeStepData(int stepIndex, Map<String, dynamic> data) {
    setState(() {
      _registrationData.addAll(data);
      _stepValidationStates[stepIndex] = true;
    });

    // Auto-save progress (you could add local storage here)
    _saveProgress();
  }

  void _saveProgress() {
    // Here you could implement local storage to save registration progress
    // SharedPreferences.getInstance().then((prefs) {
    //   prefs.setString('registration_data', jsonEncode(_registrationData));
    //   prefs.setString('step_validation', jsonEncode(_stepValidationStates));
    // });
    print('Progress saved for step $_currentStep');
  }

  bool _canProceedToFinalRegistration() {
    // Check if all required steps are validated
    for (int i = 0; i < _totalSteps - 1; i++) {
      // Exclude last step (bio/location - optional)
      if (_stepValidationStates[i] != true) {
        return false;
      }
    }
    return true;
  }

  void _skipToHome() {
    // Check if user has provided any meaningful data that should be saved
    bool hasSignificantData =
        _stepValidationStates[0] == true && // Has email/password
            (_stepValidationStates[6] == true || // Has photos
                _registrationData['bio'].isNotEmpty || // Has bio
                _registrationData['location'].isNotEmpty || // Has location
                _stepValidationStates[5] == true); // Has hobbies

    if (hasSignificantData) {
      _showSkipWithDataDialog();
    } else {
      _showSkipConfirmationDialog();
    }
  }

  void _showSkipWithDataDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: 20, vertical: 100),
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: _classicNavy.withOpacity(0.92),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    spreadRadius: 2,
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_upload,
                    size: 50,
                    color: _classicGold,
                  ),
                  SizedBox(height: 20),
                  Text(
                    'Save Your Progress?',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 15),
                  Text(
                    'You\'ve uploaded photos and profile data. Would you like us to save it to your account?',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withOpacity(0.9),
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 30),
                  Column(
                    children: [
                      // Save and continue button
                      GestureDetector(
                        onTap: () async {
                          Navigator.of(context).pop();
                          await _completeSignupWithCurrentData();
                        },
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [_classicNavy, _classicGold],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              'Save & Continue to App',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 10),
                      // Skip without saving
                      GestureDetector(
                        onTap: () async {
                          Navigator.of(context).pop();
                          // Keep core identity but clear optional details since they clicked "without saving"
                          setState(() {
                            _registrationData['photos'] = <XFile>[];
                            _registrationData['hobbies'] = <String>[];
                            _registrationData['bio'] = '';
                            _registrationData['location'] = '';
                          });
                          await _completeSignupWithCurrentData();
                        },
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            border: Border.all(
                                color: Colors.white.withOpacity(0.3)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Center(
                            child: Text(
                              'Skip Without Saving',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSkipConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: 20, vertical: 100),
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: EdgeInsets.all(25),
              decoration: BoxDecoration(
                color: _classicNavy.withOpacity(0.92),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    spreadRadius: 2,
                    blurRadius: 20,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.insights,
                    size: 50,
                    color: _classicGold,
                  ),
                  SizedBox(height: 20),
                  Text(
                    'Complete Your Story',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 15),
                  Text(
                    'Complete profiles get more matches. You can always finish your profile later in settings.',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white.withOpacity(0.9),
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 30),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            Navigator.of(context).pop();
                            await _completeSignupWithCurrentData();
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: Colors.white.withOpacity(0.3)),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                'Maybe Later',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 15),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).pop();
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [_classicNavy, _classicGold],
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                'Complete Now',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _completeSignupWithCurrentData() async {
    // Only require email and password to create account
    if (!_stepValidationStates[0]!) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Email and password are required to create account'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      // Show loading state if needed
    });

    try {
      // Create account with email/password
      String result = await AuthMethods().signUpUser(
        email: _registrationData['email'],
        password: _registrationData['password'],
        username: _registrationData['username'].isNotEmpty
            ? _registrationData['username']
            : _registrationData['email']
                .split('@')[0], // Use email prefix as fallback username
      );

      if (result == "Success") {
        final CloudinaryService cloudinaryService = CloudinaryService();
        List<String> imageUrls = [];

        // Upload photos if any were selected
        List<XFile> photos = _registrationData['photos'];
        if (photos.isNotEmpty) {
          try {
            imageUrls =
                await cloudinaryService.uploadMultipleImagesFromXFiles(photos);
            print('Successfully uploaded ${imageUrls.length} photos');
          } catch (e) {
            print('Error uploading photos: $e');
            // Continue even if photo upload fails
          }
        }

        // Complete profile setup with all available data
        try {
          // Format prompts for database upload if exists
          List<Map<String, String>>? promptsList;
          if (_registrationData['prompts'] != null &&
              (_registrationData['prompts'] as List).isNotEmpty) {
            promptsList = List<Map<String, String>>.from(
                _registrationData['prompts']);
          }

          bool profileUpdateSuccess =
              await cloudinaryService.completeProfileSetup(
            interests: _registrationData['hobbies'].isNotEmpty
                ? _registrationData['hobbies']
                : null,
            bio: _registrationData['bio'].isNotEmpty
                ? _registrationData['bio']
                : null,
            location: _registrationData['location'].isNotEmpty
                ? _registrationData['location']
                : null,
            photoUrls: imageUrls.isNotEmpty ? imageUrls : null,
            gender: _registrationData['gender'].isNotEmpty
                ? _registrationData['gender']
                : null,
            orientation: _registrationData['lookingFor'].isNotEmpty
                ? _registrationData['lookingFor']
                : null,
            dateOfBirth: _registrationData['dateOfBirth'],
            prompts: promptsList,
          );

          if (profileUpdateSuccess) {
            print('Profile setup completed successfully with available data');
          } else {
            print('Profile setup failed but continuing...');
          }
        } catch (e) {
          print('Error completing profile setup: $e');
          // Continue even if profile update fails
        }

        // Navigate to home
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainNavigationWrapper(),
          ),
        );
      } else {
        // Show error
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating account: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        // Clear loading state if needed
      });
    }
  }

  Future<void> _completeSignup() async {
    if (!_canProceedToFinalRegistration()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Please complete all required steps first'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      // Show loading state if needed
    });

    try {
      // Create account with collected data
      String result = await AuthMethods().signUpUser(
        email: _registrationData['email'],
        password: _registrationData['password'],
        username: _registrationData['username'],
      );

      if (result == "Success") {
        final CloudinaryService cloudinaryService = CloudinaryService();
        List<String> imageUrls = [];

        // Upload photos if any were selected
        List<XFile> photos = _registrationData['photos'];
        if (photos.isNotEmpty) {
          try {
            imageUrls =
                await cloudinaryService.uploadMultipleImagesFromXFiles(photos);
            print('Successfully uploaded ${imageUrls.length} photos');
          } catch (e) {
            print('Error uploading photos: $e');
            // Continue even if photo upload fails
          }
        }

        // Complete profile setup with all collected data
        try {
          // Format prompts for database upload if exists
          List<Map<String, String>>? promptsList;
          if (_registrationData['prompts'] != null &&
              (_registrationData['prompts'] as List).isNotEmpty) {
            promptsList = List<Map<String, String>>.from(
                _registrationData['prompts']);
          }

          bool profileUpdateSuccess =
              await cloudinaryService.completeProfileSetup(
            interests: _registrationData['hobbies'],
            bio: _registrationData['bio'].isNotEmpty
                ? _registrationData['bio']
                : null,
            location: _registrationData['location'].isNotEmpty
                ? _registrationData['location']
                : null,
            photoUrls: imageUrls.isNotEmpty ? imageUrls : null,
            gender: _registrationData['gender'].isNotEmpty
                ? _registrationData['gender']
                : null,
            orientation: _registrationData['lookingFor'].isNotEmpty
                ? _registrationData['lookingFor']
                : null,
            dateOfBirth: _registrationData['dateOfBirth'],
            prompts: promptsList,
          );

          if (profileUpdateSuccess) {
            print('Profile setup completed successfully');
          } else {
            print('Profile setup failed but continuing...');
          }
        } catch (e) {
          print('Error completing profile setup: $e');
          // Continue even if profile update fails
        }

        // Clear saved progress
        // SharedPreferences.getInstance().then((prefs) {
        //   prefs.remove('registration_data');
        //   prefs.remove('step_validation');
        // });

        // Navigate to home
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => MainNavigationWrapper(),
          ),
        );
      } else {
        // Show error
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creating account: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        // Clear loading state if needed
      });
    }
  }

  Widget _buildProgressIndicator() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 25, vertical: 15),
      child: Column(
        children: [
          // Sleek silent progress bar with validation states
          Row(
            children: List.generate(_totalSteps, (index) {
              bool isCompleted = _stepValidationStates[index] == true;
              bool isCurrent = index == _currentStep;

              return Expanded(
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 2),
                  height: 4,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? _classicGold // Current is highlighted in Terracotta
                        : isCompleted
                            ? _classicNavy // Completed is Charcoal
                            : Colors.grey.withOpacity(0.2), // Remainder is subtle grey
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),

          SizedBox(height: 12),

          // Clean action bar with step complete checkmark
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _stepValidationStates[_currentStep] == true
                  ? Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green,
                          size: 16,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Step completed',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.green[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    )
                  : SizedBox.shrink(),
              const SizedBox.shrink(), // Removed Skip button
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _classicCream,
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
                children: [
                  // Step 1: Email & Password
                  EmailPasswordStepPage(
                    onNext: (emailValue, passwordValue) {
                      _storeStepData(0, {
                        'email': emailValue,
                        'password': passwordValue,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                    showBackButton: false,
                  ),

                  // Step 2: Username
                  UsernameStepPage(
                    onNext: (usernameValue) {
                      _storeStepData(1, {
                        'username': usernameValue,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 3: Gender
                  GenderStepPage(
                    onNext: (genderValue) {
                      _storeStepData(2, {
                        'gender': genderValue,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 4: Date of Birth
                  DobStepPage(
                    onNext: (dobValue) {
                      _storeStepData(3, {
                        'dateOfBirth': dobValue,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 5: Looking For
                  LookingForStepPage(
                    onNext: (lookingForValue) {
                      _storeStepData(4, {
                        'lookingFor': lookingForValue,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 6: Hobbies
                  HobbiesStepPage(
                    onNext: (hobbies) {
                      _storeStepData(5, {
                        'hobbies': hobbies,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 7: Photos
                  PhotosStepPage(
                    onNext: (photos) {
                      _storeStepData(6, {
                        'photos': photos,
                      });
                      _nextStep();
                    },
                    onBack: _previousStep,
                  ),

                  // Step 8: Prompts (index 7)
                  PromptsStepPage(
                    onNext: (promptList) {
                      _storeStepData(7, {
                        'prompts': promptList,
                      });
                      _nextStep(); // Proceed to About You (Bio) step
                    },
                    onBack: _previousStep,
                  ),

                  // Step 9: About You (Bio - Final Step - index 8)
                  BioLocationStepPage(
                    onComplete: (bioValue) async {
                      _storeStepData(8, {
                        'bio': bioValue,
                        'location': '',
                      });
                      await _completeSignup(); // Triggers final account registration on complete
                    },
                    onBack: _previousStep,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
