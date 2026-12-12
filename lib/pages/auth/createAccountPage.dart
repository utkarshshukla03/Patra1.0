import 'package:flutter/material.dart';
import '../../resources/auth_method.dart';
import 'steps/emailPasswordStepPage.dart';
import 'steps/signup_widgets.dart';

/// First step of sign-up: creates the Firebase account with a college email
/// and sends the verification link. AuthGate then shows the verify-email
/// screen, followed by profile setup.
class CreateAccountPage extends StatelessWidget {
  const CreateAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const SignupProgressHeader(step: SignupSteps.createAccount),
            Expanded(
              child: EmailPasswordStepPage(
                showBackButton: true,
                onBack: () => Navigator.of(context).pop(),
                onNext: (email, password) async {
                  final result = await AuthMethods()
                      .createAccount(email: email, password: password);
                  if (result != 'Success') return result;
                  // Signed in now; return to the root so AuthGate can take over.
                  if (context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
