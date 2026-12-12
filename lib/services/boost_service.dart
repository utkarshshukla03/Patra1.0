import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/firestore_logger.dart';

/// The current user's boost: running until [activeUntil], and when the next
/// one can start ([nextAvailableAt]).
class BoostStatus {
  final DateTime? startedAt;

  const BoostStatus({this.startedAt});

  DateTime? get activeUntil => startedAt?.add(BoostService.duration);
  DateTime? get nextAvailableAt => startedAt?.add(BoostService.cooldown);

  bool isActive(DateTime now) =>
      activeUntil != null && activeUntil!.isAfter(now);

  bool canBoost(DateTime now) =>
      nextAvailableAt == null || !nextAvailableAt!.isAfter(now);
}

/// Result of [BoostService.activate]; [error] is null on success.
class BoostResult {
  final String? error;

  const BoostResult({this.error});

  bool get isSuccess => error == null;
}

/// Profile boosts, enforced by firestore.rules (no Cloud Functions needed).
///
/// Starting a boost is one batched write: `users/{uid}.boostStartedAt` and
/// `boosts/{uid}.lastBoostAt`, both server timestamps. The rules accept it
/// only for a complete, verified profile and only once per [cooldown]. A
/// profile counts as boosted for [duration] after `boostStartedAt`.
class BoostService {
  BoostService._();

  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Field on users/{uid}: when the current boost started (server time).
  static const String field = 'boostStartedAt';

  /// How long a boost lasts.
  static const Duration duration = Duration(minutes: 30);

  /// Time between boosts. Must match boostCooldown() in firestore.rules,
  /// which is what actually enforces it.
  static const Duration cooldown = Duration(hours: 24);

  static const String durationLabel = '30 minutes';
  static const String cooldownLabel = 'one free boost every 24 hours';

  /// Live boost status of the signed-in user (from boosts/{uid}).
  static Stream<BoostStatus> watchMine() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const BoostStatus());
    return _firestore
        .collection('boosts')
        .doc(uid)
        .loggedSnapshots()
        .map((snap) {
      if (!snap.exists) return const BoostStatus();
      final started = snap.data()?['lastBoostAt'];
      return BoostStatus(
        // Null right after our own write, until the server time arrives.
        startedAt: started is Timestamp ? started.toDate() : DateTime.now(),
      );
    });
  }

  /// Starts a boost for the signed-in user.
  static Future<BoostResult> activate() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const BoostResult(error: 'Please sign in first.');

    final batch = _firestore.batch()
      ..update(_firestore.collection('users').doc(uid), {
        field: FieldValue.serverTimestamp(),
      })
      ..set(
        _firestore.collection('boosts').doc(uid),
        {
          'lastBoostAt': FieldValue.serverTimestamp(),
          'totalBoosts': FieldValue.increment(1),
        },
        SetOptions(merge: true),
      );

    try {
      await batch.loggedCommit('activateBoost');
      return const BoostResult();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // The rules refused: cooldown not over, profile incomplete or email
        // not verified.
        return const BoostResult(
          error: "You can't boost right now. Your free boost comes back "
              '24 hours after the last one, and your profile must be '
              'complete.',
        );
      }
      return const BoostResult(
          error: 'Could not start your boost. Check your connection.');
    } catch (_) {
      return const BoostResult(
          error: 'Could not start your boost. Check your connection.');
    }
  }

  /// Whether a profile document is boosted right now.
  static bool isBoosted(Map<String, dynamic> data, [DateTime? now]) {
    final started = data[field];
    return started is Timestamp &&
        started.toDate().add(duration).isAfter(now ?? DateTime.now());
  }

  /// Profiles boosted right now (single-field range query, no composite
  /// index needed). Callers filter out completeness/exclusions.
  static Future<QuerySnapshot<Map<String, dynamic>>> fetchBoosted({
    int limit = 40,
  }) {
    final since = DateTime.now().subtract(duration);
    return _firestore
        .collection('users')
        .where(field, isGreaterThan: Timestamp.fromDate(since))
        .limit(limit)
        .loggedGet();
  }
}
