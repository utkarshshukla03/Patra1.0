import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'boost_service.dart';
import 'like_service.dart';
import 'matches_service.dart';
import 'safety_service.dart';
import '../utils/firestore_logger.dart';

/// Pages through completed profiles for the swipe deck, skipping the current
/// user and anyone they already swiped on, matched with, or blocked.
/// Boosted profiles come first.
///
/// Create one instance per feed; call [reset] to start over.
class DiscoveryService {
  static const int _pageSize = 50;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _exhausted = false;
  Set<String>? _excludedIds;
  bool _boostedLoaded = false;
  final Set<String> _boostedIds = {};

  bool get hasMore => !_exhausted;

  /// Whether [userId] was put in the deck because they are boosted.
  bool isBoosted(String userId) => _boostedIds.contains(userId);

  void reset() {
    _cursor = null;
    _exhausted = false;
    _excludedIds = null;
    _boostedLoaded = false;
    _boostedIds.clear();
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

    // Boosted profiles go to the front of the first batch. Their ids join
    // the excluded set so the paging below doesn't show them twice.
    if (!_boostedLoaded) {
      _boostedLoaded = true;
      try {
        final boosted = await BoostService.fetchBoosted();
        for (final doc in boosted.docs) {
          final data = doc.data();
          if (excluded.contains(doc.id) ||
              data['isProfileComplete'] != true ||
              !BoostService.isBoosted(data)) {
            continue;
          }
          excluded.add(doc.id);
          _boostedIds.add(doc.id);
          results.add({...data, 'uid': data['uid'] ?? doc.id});
        }
      } catch (_) {
        // Boosts are a bonus; the regular deck still loads without them.
      }
    }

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
