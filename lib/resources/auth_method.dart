import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/profile_utils.dart';
import '../utils/api_logger.dart';
import '../utils/firestore_logger.dart';

class AuthMethods {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const int minPasswordLength = 8;

  static const String collegeEmailError =
      'Please use your @${ProfileUtils.collegeDomain} email address';

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Stream of auth changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Same rules as the sign-up form: 8+ chars with upper, lower and a digit.
  static bool isStrongPassword(String password) {
    return password.length >= minPasswordLength &&
        RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[0-9]').hasMatch(password);
  }

  // Login user with email and password. Navigation is handled by AuthGate.
  Future<String> loginUser({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = ProfileUtils.normalizeEmail(email);
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return "Please fill in all fields";
    }
    if (!ProfileUtils.isCollegeEmail(normalizedEmail)) {
      return collegeEmailError;
    }

    try {
      await ApiLogger.track(
        'Auth',
        'signInWithEmailAndPassword',
        () => _auth.signInWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        ),
        request: {'email': normalizedEmail}, // password is never logged
        describeResult: (c) =>
            {'uid': c.user?.uid, 'emailVerified': c.user?.emailVerified},
      );
      return "Success";
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        // Same message for unknown email and wrong password, so the login
        // form can't be used to find out who has an account.
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return "Invalid email or password. Please check your credentials.";
        case 'invalid-email':
          return "Please enter a valid email address.";
        case 'user-disabled':
          return "This account has been disabled. Contact support.";
        case 'too-many-requests':
          return "Too many failed attempts. Please try again later.";
        case 'network-request-failed':
          return "No internet connection. Please try again.";
        default:
          return "Login failed. Please try again.";
      }
    } catch (e) {
      print('Unexpected login error: $e');
      return "Login failed. Please try again.";
    }
  }

  /// Creates the Firebase account. AuthGate then shows VerifyEmailPage, which
  /// emails a one-time code to the college address (EmailOtpService). The
  /// profile itself is created after the email is verified (see
  /// ProfileService.completeProfile), so a half-finished signup can always be
  /// resumed by logging in.
  Future<String> createAccount({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = ProfileUtils.normalizeEmail(email);
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return "Please fill in all fields";
    }
    if (!ProfileUtils.isCollegeEmail(normalizedEmail)) {
      return collegeEmailError;
    }
    if (!isStrongPassword(password)) {
      return "Password must be at least $minPasswordLength characters with "
          "upper-case, lower-case letters and a number";
    }

    try {
      await ApiLogger.track(
        'Auth',
        'createUserWithEmailAndPassword',
        () => _auth.createUserWithEmailAndPassword(
          email: normalizedEmail,
          password: password,
        ),
        request: {'email': normalizedEmail}, // password is never logged
        describeResult: (c) => {'uid': c.user?.uid},
      );
      return "Success";
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'weak-password':
          return "Password is too weak. Please choose a stronger password.";
        case 'email-already-in-use':
          return "An account already exists with this email. Please log in instead.";
        case 'invalid-email':
          return "Please enter a valid email address.";
        case 'operation-not-allowed':
          return "Email/password accounts are not enabled. Contact support.";
        case 'network-request-failed':
          return "No internet connection. Please try again.";
        default:
          return "Sign up failed. Please try again.";
      }
    } catch (e) {
      print('Sign up error: $e');
      return "Sign up failed. Please try again.";
    }
  }

  // Sign out user
  Future<String> signOut() async {
    try {
      await ApiLogger.track('Auth', 'signOut', _auth.signOut);
      return "Success";
    } catch (e) {
      return "Error signing out: $e";
    }
  }

  // Check if user is logged in
  bool isUserLoggedIn() {
    return _auth.currentUser != null;
  }

  // Get current user email
  String? getCurrentUserEmail() {
    return _auth.currentUser?.email;
  }

  // Get current user ID
  String? getCurrentUserId() {
    return _auth.currentUser?.uid;
  }

  /// Sends Firebase's password reset link. The user resets the password from
  /// the link in the email; the app never handles the new password.
  Future<String> resetPassword({required String email}) async {
    final normalizedEmail = ProfileUtils.normalizeEmail(email);
    if (normalizedEmail.isEmpty) {
      return "Please enter your email address";
    }
    if (!ProfileUtils.isCollegeEmail(normalizedEmail)) {
      return collegeEmailError;
    }

    try {
      await ApiLogger.track(
        'Auth',
        'sendPasswordResetEmail',
        () => _auth.sendPasswordResetEmail(email: normalizedEmail),
        request: {'email': normalizedEmail},
      );
      return "Success";
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        // Don't reveal whether an account exists.
        case 'user-not-found':
          return "Success";
        case 'invalid-email':
          return "Please enter a valid email address";
        case 'too-many-requests':
          return "Too many requests. Please try again later.";
        default:
          return "Could not send reset email. Please try again.";
      }
    } catch (e) {
      return "Could not send reset email. Please try again.";
    }
  }

  // Get user profile data from Firestore
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      String? uid = getCurrentUserId();
      if (uid == null) return null;

      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).loggedGet();

      if (userDoc.exists) {
        return userDoc.data() as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      print('Error getting user profile: $e');
      return null;
    }
  }

  // Update user profile with new information
  Future<String> updateUserProfile({
    String? bio,
    String? location,
    String? gender,
    List<String>? interests,
    List<String>? orientation,
    List<String>? photoUrls,
  }) async {
    try {
      String? uid = getCurrentUserId();
      if (uid == null) return "No user logged in";

      Map<String, dynamic> updateData = {
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Only update fields that are provided. Age is derived from the private
      // date of birth (ProfileService.runMaintenance), so it isn't editable.
      if (bio != null) updateData['bio'] = bio;
      if (location != null) updateData['location'] = location;
      if (gender != null) updateData['gender'] = gender;
      if (interests != null) updateData['interests'] = interests;
      if (orientation != null) updateData['orientation'] = orientation;
      if (photoUrls != null) {
        updateData['photoUrls'] = photoUrls;
        // Keep the primary photo in sync; several screens read photoUrl.
        updateData['photoUrl'] = photoUrls.isNotEmpty ? photoUrls.first : '';
      }

      await _firestore.collection('users').doc(uid).loggedUpdate(updateData);

      return "Success";
    } catch (e) {
      print('Error updating user profile: $e');
      return "Could not update profile. Please try again.";
    }
  }
}
