import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/api_logger.dart';

/// Result of an OTP call: [error] is null on success.
class OtpResult {
  final String? error;
  final int? retryAfterSeconds;

  const OtpResult({this.error, this.retryAfterSeconds});

  bool get isSuccess => error == null;
}

/// Verifies the user's college email with a 6-digit code sent by the
/// `sendEmailOtp` / `verifyEmailOtp` Cloud Functions (see functions/).
class EmailOtpService {
  static final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Emails a new code to the signed-in user's college address.
  static Future<OtpResult> sendCode() async {
    try {
      await ApiLogger.track(
        'CloudFunction',
        'sendEmailOtp',
        () => _functions.httpsCallable('sendEmailOtp').call(),
        describeResult: (r) => r.data,
      );
      return const OtpResult();
    } on FirebaseFunctionsException catch (e) {
      final details = e.details;
      return OtpResult(
        error: e.message ?? 'Could not send the code. Please try again.',
        retryAfterSeconds:
            details is Map ? (details['retryAfterSeconds'] as num?)?.toInt() : null,
      );
    } catch (e) {
      return const OtpResult(
          error: 'Could not send the code. Check your connection.');
    }
  }

  /// Checks [code]. On success the account is verified and the ID token is
  /// refreshed so Firestore rules see `email_verified == true` right away
  /// (this also makes AuthGate move on).
  static Future<OtpResult> verifyCode(String code) async {
    try {
      await ApiLogger.track(
        'CloudFunction',
        'verifyEmailOtp',
        () => _functions
            .httpsCallable('verifyEmailOtp')
            .call(<String, dynamic>{'code': code.trim()}),
        // The code itself is not logged.
        request: const {'code': '******'},
        describeResult: (r) => r.data,
      );

      final user = FirebaseAuth.instance.currentUser;
      await user?.reload();
      await FirebaseAuth.instance.currentUser?.getIdToken(true);
      return const OtpResult();
    } on FirebaseFunctionsException catch (e) {
      return OtpResult(
          error: e.message ?? 'Could not verify the code. Please try again.');
    } catch (e) {
      return const OtpResult(
          error: 'Could not verify the code. Check your connection.');
    }
  }
}
