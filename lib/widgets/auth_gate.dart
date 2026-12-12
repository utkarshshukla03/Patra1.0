import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'ui/ui.dart';
import '../pages/auth/loginPage.dart';
import '../pages/auth/multiStepSignUpFlow.dart';
import '../pages/auth/verifyEmailPage.dart';
import '../services/profile_service.dart';
import '../utils/profile_utils.dart';
import 'main_navigation_wrapper.dart';
import '../utils/firestore_logger.dart';

/// Root of the app. Decides what to show from the auth state:
///
///   signed out                 -> LoginPage
///   email not verified / not a college email -> VerifyEmailPage
///   profile missing/incomplete -> profile setup (resumes an unfinished signup)
///   otherwise                  -> MainNavigationWrapper
///
/// Screens never push the main app or the login page themselves; they change
/// the auth/profile state and this widget rebuilds.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // userChanges also fires after reload()/token refresh, which is how the
      // verify-email screen moves on.
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _SplashScreen();
        }
        final user = snapshot.data;
        if (user == null) return const LoginPage();
        // Unverified, or verified on a non-college domain (legacy accounts):
        // the verify page explains and offers sign-out.
        if (!user.emailVerified ||
            !ProfileUtils.isCollegeEmail(user.email ?? '')) {
          return VerifyEmailPage(
            key: ValueKey(user.uid),
            uid: user.uid,
            email: user.email ?? '',
          );
        }
        return _ProfileGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  final String uid;

  const _ProfileGate({super.key, required this.uid});

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _profileStream;
  bool _maintenanceStarted = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _profileStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.uid)
        .loggedSnapshots();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorScreen(
            message: 'Could not load your profile.',
            onRetry: () => setState(_subscribe),
          );
        }
        if (!snapshot.hasData) return const _SplashScreen();

        final data = snapshot.data!.data();
        if (data == null || data['isProfileComplete'] != true) {
          return const MultiStepSignUpFlow();
        }

        if (!_maintenanceStarted) {
          _maintenanceStarted = true;
          ProfileService.runMaintenance(data);
        }
        return const MainNavigationWrapper();
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Semantics(
          label: 'Loading Patra',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Text(
                  'Patra',
                  style: context.text.displaySmall?.copyWith(
                    fontSize: 48,
                    color: context.colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: AppEmptyState(
          icon: Icons.wifi_off_rounded,
          title: message,
          message: 'Check your connection and try again.',
          actionLabel: 'Try again',
          onAction: onRetry,
          secondaryActionLabel: 'Sign out',
          onSecondaryAction: () => FirebaseAuth.instance.signOut(),
        ),
      ),
    );
  }
}
