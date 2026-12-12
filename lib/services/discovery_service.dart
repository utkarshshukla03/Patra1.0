import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'like_service.dart';
import 'matches_service.dart';
import 'safety_service.dart';
import '../utils/firestore_logger.dart';

/// Pages through completed profiles for the swipe deck, skipping the current
/// user and anyone they already swiped on, matched with, or blocked.
///
/// Create one instance per feed; call [reset] to start over.
class DiscoveryService {
  static const int _pageSize = 50;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _exhausted = false;
  Set<String>? _excludedIds;

  bool get hasMore => !_exhausted;

  void reset() {
    _cursor = null;
    _exhausted = false;
    _excludedIds = null;
  }

  /// Exclude a user locally right after swiping, without re-querying.
  void markSeen(String userId) => _excludedIds?.add(userId);

  Future<Set<String>> _loadExcludedIds(String me) async {
    final results = await Future.wait([
      LikeService.getSwipedUserIds(),
      MatchesService.getMatchedUserIds(),
      SafetyService.getBlockedUserIds(),
    ]);
    return {me, for (final ids in results) ...ids};
  }

  /// Returns up to [count] new profiles (raw Firestore maps). Returns an empty
  /// list once everyone has been seen.
  Future<List<Map<String, dynamic>>> nextBatch({int count = 20}) async {
    final user = _auth.currentUser;
    if (user == null || _exhausted) return [];

    final excluded = _excludedIds ??= await _loadExcludedIds(user.uid);
    final results = <Map<String, dynamic>>[];

    while (results.length < count && !_exhausted) {
      Query<Map<String, dynamic>> query = _firestore
          .collection('users')
          .where('isProfileComplete', isEqualTo: true)
          .orderBy(FieldPath.documentId)
          .limit(_pageSize);
      if (_cursor != null) query = query.startAfterDocument(_cursor!);

      final snapshot = await query.loggedGet();
      if (snapshot.docs.length < _pageSize) _exhausted = true;
      if (snapshot.docs.isEmpty) break;
      _cursor = snapshot.docs.last;

      for (final doc in snapshot.docs) {
        if (excluded.contains(doc.id)) continue;
        results.add({...doc.data(), 'uid': doc.data()['uid'] ?? doc.id});
      }
    }

    return results;
  }
}
