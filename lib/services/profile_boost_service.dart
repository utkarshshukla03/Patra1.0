import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfileBoostService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Boost configuration
  static const double BOOST_PRICE_RUPEES = 19.0;
  static const Duration BOOST_DURATION = Duration(hours: 24);

  /// Check if current user has an active boost
  static Future<bool> isBoostActive() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!userDoc.exists) return false;

      final data = userDoc.data()!;
      final boostExpiryTime = data['boostExpiryTime'] as Timestamp?;

      if (boostExpiryTime == null) return false;

      // Check if boost is still active
      return boostExpiryTime.toDate().isAfter(DateTime.now());
    } catch (e) {
      print('❌ Error checking boost status: $e');
      return false;
    }
  }

  /// Get boost expiry time for current user
  static Future<DateTime?> getBoostExpiryTime() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return null;

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!userDoc.exists) return null;

      final data = userDoc.data()!;
      final boostExpiryTime = data['boostExpiryTime'] as Timestamp?;

      return boostExpiryTime?.toDate();
    } catch (e) {
      print('❌ Error getting boost expiry time: $e');
      return null;
    }
  }

  /// Activate boost after payment confirmation
  static Future<bool> activateBoost({
    required String transactionId,
    required String upiTransactionRef,
    double paidAmount = BOOST_PRICE_RUPEES,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('User not authenticated');
      }

      final boostStartTime = DateTime.now();
      final boostEndTime = boostStartTime.add(BOOST_DURATION);

      // Update user document with boost information
      await _firestore.collection('users').doc(currentUser.uid).update({
        'isBoostActive': true,
        'boostStartTime': Timestamp.fromDate(boostStartTime),
        'boostExpiryTime': Timestamp.fromDate(boostEndTime),
        'lastBoostPurchase': Timestamp.fromDate(boostStartTime),
        'totalBoostsPurchased': FieldValue.increment(1),
      });

      // Create boost transaction record
      await _firestore.collection('boostTransactions').add({
        'userId': currentUser.uid,
        'transactionId': transactionId,
        'upiTransactionRef': upiTransactionRef,
        'amount': paidAmount,
        'currency': 'INR',
        'boostStartTime': Timestamp.fromDate(boostStartTime),
        'boostEndTime': Timestamp.fromDate(boostEndTime),
        'status': 'confirmed',
        'createdAt': Timestamp.fromDate(boostStartTime),
        'platform': 'mobile_app',
      });

      print('✅ Boost activated successfully until: $boostEndTime');
      return true;
    } catch (e) {
      print('❌ Error activating boost: $e');
      return false;
    }
  }

  /// Create pending boost transaction (before payment)
  static Future<String?> createPendingBoostTransaction() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return null;

      final transactionRef = _firestore.collection('boostTransactions').doc();
      final pendingTransaction = {
        'userId': currentUser.uid,
        'transactionId': transactionRef.id,
        'amount': BOOST_PRICE_RUPEES,
        'currency': 'INR',
        'status': 'pending',
        'createdAt': Timestamp.now(),
        'expiresAt': Timestamp.fromDate(
          DateTime.now()
              .add(Duration(minutes: 15)), // 15 min to complete payment
        ),
        'platform': 'mobile_app',
      };

      await transactionRef.set(pendingTransaction);
      return transactionRef.id;
    } catch (e) {
      print('❌ Error creating pending transaction: $e');
      return null;
    }
  }

  /// Confirm payment and activate boost
  static Future<bool> confirmPaymentAndActivateBoost({
    required String transactionId,
    required String upiTransactionRef,
    required String paymentScreenshot, // Base64 or URL
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      // Update pending transaction with payment proof
      await _firestore
          .collection('boostTransactions')
          .doc(transactionId)
          .update({
        'upiTransactionRef': upiTransactionRef,
        'paymentScreenshot': paymentScreenshot,
        'status': 'payment_submitted',
        'paymentSubmittedAt': Timestamp.now(),
      });

      // For now, auto-approve (in production, you'd verify payment manually/automatically)
      final success = await activateBoost(
        transactionId: transactionId,
        upiTransactionRef: upiTransactionRef,
      );

      if (success) {
        // Update transaction status to confirmed
        await _firestore
            .collection('boostTransactions')
            .doc(transactionId)
            .update({
          'status': 'confirmed',
          'confirmedAt': Timestamp.now(),
        });
      }

      return success;
    } catch (e) {
      print('❌ Error confirming payment: $e');
      return false;
    }
  }

  /// Get boost statistics for user
  static Future<Map<String, dynamic>> getBoostStats() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return {};

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!userDoc.exists) return {};

      final data = userDoc.data()!;
      final isActive = await isBoostActive();
      final expiryTime = await getBoostExpiryTime();

      return {
        'isBoostActive': isActive,
        'boostExpiryTime': expiryTime,
        'totalBoostsPurchased': data['totalBoostsPurchased'] ?? 0,
        'lastBoostPurchase':
            (data['lastBoostPurchase'] as Timestamp?)?.toDate(),
        'timeRemaining': isActive && expiryTime != null
            ? expiryTime.difference(DateTime.now())
            : Duration.zero,
      };
    } catch (e) {
      print('❌ Error getting boost stats: $e');
      return {};
    }
  }

  /// Deactivate expired boosts (called periodically)
  static Future<void> deactivateExpiredBoosts() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!userDoc.exists) return;

      final data = userDoc.data()!;
      final boostExpiryTime = data['boostExpiryTime'] as Timestamp?;
      final isBoostActive = data['isBoostActive'] as bool? ?? false;

      if (isBoostActive &&
          boostExpiryTime != null &&
          boostExpiryTime.toDate().isBefore(DateTime.now())) {
        await _firestore.collection('users').doc(currentUser.uid).update({
          'isBoostActive': false,
        });

        print('✅ Expired boost deactivated for user: ${currentUser.uid}');
      }
    } catch (e) {
      print('❌ Error deactivating expired boost: $e');
    }
  }

  /// Get all boosted profiles (for discovery service)
  static Future<List<String>> getBoostedUserIds() async {
    try {
      final boostedUsersSnapshot = await _firestore
          .collection('users')
          .where('isBoostActive', isEqualTo: true)
          .get();

      final now = DateTime.now();
      return boostedUsersSnapshot.docs.where((doc) {
        final data = doc.data();
        final expiry = data['boostExpiryTime'] as Timestamp?;
        if (expiry == null) return false;
        return expiry.toDate().isAfter(now);
      }).map((doc) => doc.id).toList();
    } catch (e) {
      print('❌ Error getting boosted users: $e');
      return [];
    }
  }

  /// Get boost transaction history
  static Future<List<Map<String, dynamic>>> getBoostTransactionHistory() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return [];

      final transactionsSnapshot = await _firestore
          .collection('boostTransactions')
          .where('userId', isEqualTo: currentUser.uid)
          .orderBy('createdAt', descending: true)
          .limit(10)
          .get();

      return transactionsSnapshot.docs
          .map((doc) => {'id': doc.id, ...doc.data()})
          .toList();
    } catch (e) {
      print('❌ Error getting transaction history: $e');
      return [];
    }
  }
}
