import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/profile_utils.dart';
import '../utils/stream_utils.dart';
import '../utils/firestore_logger.dart';

class LikeService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static CollectionReference<Map<String, dynamic>> get _likes =>
      _firestore.collection('likes');
  static CollectionReference<Map<String, dynamic>> get _superLikes =>
      _firestore.collection('super_likes');
  static CollectionReference<Map<String, dynamic>> get _dislikes =>
      _firestore.collection('dislikes');
  static CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection('matches');

  static final StreamController<String> _swiped =
      StreamController<String>.broadcast();

  /// Ids of people the current user just liked, super liked or passed on,
  /// from anywhere in the app. Lists of pending likes use it to drop
  /// someone as soon as they've been answered.
  static Stream<String> get swipedUserIds => _swiped.stream;

  static Future<bool> _announce(String userId, Future<bool> result) async {
    final ok = await result;
    if (ok) _swiped.add(userId);
    return ok;
  }

  /// Like another user. If they already liked (or super liked) us, a match is
  /// created atomically together with the like. Returns false on failure.
  static Future<bool> sendLike(String targetUserId) => _announce(
      targetUserId, _sendPositiveSwipe(targetUserId, superLike: false));

  /// Super like another user. This is a stronger request, not an automatic
  /// match: the other person still has to like back.
  static Future<bool> sendSuperLike(String targetUserId) => _announce(
      targetUserId, _sendPositiveSwipe(targetUserId, superLike: true));

  static Future<bool> _sendPositiveSwipe(
    String targetUserId, {
    required bool superLike,
  }) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null || targetUserId == currentUser.uid) return false;
      final String me = currentUser.uid;

      final myLikeRef =
          (superLike ? _superLikes : _likes).doc('${me}_$targetUserId');
      final reverseLikeRef = _likes.doc('${targetUserId}_$me');
      final reverseSuperLikeRef = _superLikes.doc('${targetUserId}_$me');
      final matchId = ProfileUtils.pairId(me, targetUserId);
      final matchRef = _matches.doc(matchId);

      // Matches created before deterministic ids existed have random ids.
      // Don't create a second match for a pair that already has one.
      final hasLegacyMatch = await _hasLegacyMatch(me, targetUserId);

      await _firestore.loggedTransaction('likeUser', (tx) async {
        // All reads first (Firestore transaction requirement).
        final myUserDoc = await tx.get(_firestore.collection('users').doc(me));
        final targetUserDoc =
            await tx.get(_firestore.collection('users').doc(targetUserId));
        final existingMyLike = await tx.get(myLikeRef);
        final reverseLike = await tx.get(reverseLikeRef);
        final reverseSuperLike = await tx.get(reverseSuperLikeRef);
        final existingMatch = await tx.get(matchRef);

        if (!myUserDoc.exists || !targetUserDoc.exists) {
          throw StateError('User profile not found');
        }

        final mySnapshot = ProfileUtils.publicSnapshot(myUserDoc.data()!);
        final targetSnapshot =
            ProfileUtils.publicSnapshot(targetUserDoc.data()!);

        if (!existingMyLike.exists) {
          tx.set(myLikeRef, {
            'fromUserId': me,
            'toUserId': targetUserId,
            'type': superLike ? 'superlike' : 'like',
            'timestamp': FieldValue.serverTimestamp(),
            'fromUserData': mySnapshot,
          });
        }

        final isMutual = reverseLike.exists || reverseSuperLike.exists;
        if (!isMutual || existingMatch.exists || hasLegacyMatch) return;

        final bool meFirst = me.compareTo(targetUserId) < 0;
        tx.set(matchRef, {
          'user1Id': meFirst ? me : targetUserId,
          'user2Id': meFirst ? targetUserId : me,
          'users': meFirst ? [me, targetUserId] : [targetUserId, me],
          'user1Data': meFirst ? mySnapshot : targetSnapshot,
          'user2Data': meFirst ? targetSnapshot : mySnapshot,
          'matchedAt': FieldValue.serverTimestamp(),
          'isActive': true,
          'lastMessage': null,
          'lastMessageAt': null,
        });

        // One notification per person, with deterministic ids so they can't
        // be duplicated.
        final notifications = _firestore.collection('match_notifications');
        tx.set(notifications.doc('${matchId}_$me'), {
          'matchId': matchId,
          'fromUserId': targetUserId,
          'toUserId': me,
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false,
          'fromUserData': targetSnapshot,
          'toUserData': mySnapshot,
        });
        tx.set(notifications.doc('${matchId}_$targetUserId'), {
          'matchId': matchId,
          'fromUserId': me,
          'toUserId': targetUserId,
          'createdAt': FieldValue.serverTimestamp(),
          'isRead': false,
          'fromUserData': mySnapshot,
          'toUserData': targetSnapshot,
        });
      });

      return true;
    } catch (e) {
      print('❌ Error sending ${superLike ? 'super like' : 'like'}: $e');
      return false;
    }
  }

  static Future<bool> _hasLegacyMatch(String me, String other) async {
    final asUser1 = await _matches
        .where('user1Id', isEqualTo: me)
        .where('user2Id', isEqualTo: other)
        .limit(1)
        .loggedGet();
    if (asUser1.docs.isNotEmpty) return true;
    final asUser2 = await _matches
        .where('user1Id', isEqualTo: other)
        .where('user2Id', isEqualTo: me)
        .limit(1)
        .loggedGet();
    return asUser2.docs.isNotEmpty;
  }

  /// Record a pass. Also used to dismiss an incoming request.
  static Future<bool> sendDislike(String targetUserId) =>
      _announce(targetUserId, _sendDislike(targetUserId));

  static Future<bool> _sendDislike(String targetUserId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      await _dislikes.doc('${currentUser.uid}_$targetUserId').loggedSet({
        'fromUserId': currentUser.uid,
        'toUserId': targetUserId,
        'timestamp': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      print('❌ Error sending dislike: $e');
      return false;
    }
  }

  /// Testing helper: forget the current user's passes so those people show up
  /// in Discover again. With [locationContains], only passes on people whose
  /// profile location contains that text (case-insensitive). Returns how many
  /// passes were removed.
  static Future<int> resetPasses({String? locationContains}) async {
    final me = _auth.currentUser?.uid;
    if (me == null) return 0;

    final passes =
        await _dislikes.where('fromUserId', isEqualTo: me).loggedGet();
    var toRemove = passes.docs;

    final filter = locationContains?.trim().toLowerCase() ?? '';
    if (filter.isNotEmpty) {
      final profiles = await Future.wait(passes.docs.map((pass) {
        final target = pass.data()['toUserId'];
        return target is String
            ? _firestore.collection('users').doc(target).loggedGet()
            : Future<DocumentSnapshot<Map<String, dynamic>>?>.value(null);
      }));
      toRemove = [
        for (var i = 0; i < passes.docs.length; i++)
          if ((profiles[i]?.data()?['location'] as String? ?? '')
              .toLowerCase()
              .contains(filter))
            passes.docs[i],
      ];
    }

    // Firestore batches hold at most 500 writes.
    for (var start = 0; start < toRemove.length; start += 400) {
      final batch = _firestore.batch();
      for (final pass in toRemove.skip(start).take(400)) {
        batch.delete(pass.reference);
      }
      await batch.loggedCommit('reset passes');
    }
    return toRemove.length;
  }

  /// Ids of everyone the current user has already liked, super liked or
  /// passed on. Three queries total, regardless of how many users exist.
  static Future<Set<String>> getSwipedUserIds() async {
    final swipes = await getSwipesByType();
    return {...swipes.liked, ...swipes.passed};
  }

  /// The current user's swipes split into liked (likes and super likes) and
  /// passed (dislikes).
  static Future<({Set<String> liked, Set<String> passed})>
      getSwipesByType() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return (liked: <String>{}, passed: <String>{});

    final results = await Future.wait([
      _likes.where('fromUserId', isEqualTo: currentUser.uid).loggedGet(),
      _superLikes.where('fromUserId', isEqualTo: currentUser.uid).loggedGet(),
      _dislikes.where('fromUserId', isEqualTo: currentUser.uid).loggedGet(),
    ]);

    Set<String> targets(Iterable<QuerySnapshot<Map<String, dynamic>>> snaps) =>
        {
          for (final snapshot in snaps)
            for (final doc in snapshot.docs)
              if (doc.data()['toUserId'] is String)
                doc.data()['toUserId'] as String,
        };

    return (liked: targets(results.take(2)), passed: targets([results[2]]));
  }

  /// Raw stream of incoming likes and super likes (newest first). Use
  /// RequestsService to get the filtered list of pending requests.
  static Stream<List<Map<String, dynamic>>> getLikesReceived() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);

    List<Map<String, dynamic>> likes = [];
    List<Map<String, dynamic>> superLikes = [];

    List<Map<String, dynamic>> toMaps(
        QuerySnapshot<Map<String, dynamic>> snapshot, String type) {
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'fromUserId': data['fromUserId'],
          'fromUserData': data['fromUserData'],
          'timestamp': data['timestamp'],
          'type': type,
        };
      }).toList();
    }

    List<Map<String, dynamic>> combined() {
      final all = [...superLikes, ...likes];
      all.sort((a, b) {
        final aTime = a['timestamp'] as Timestamp?;
        final bTime = b['timestamp'] as Timestamp?;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return -1; // pending writes are newest
        if (bTime == null) return 1;
        return bTime.compareTo(aTime);
      });
      return all;
    }

    return mergeStreams<QuerySnapshot<Map<String, dynamic>>,
        List<Map<String, dynamic>>>(
      [
        _likes.where('toUserId', isEqualTo: currentUser.uid).loggedSnapshots(),
        _superLikes
            .where('toUserId', isEqualTo: currentUser.uid)
            .loggedSnapshots(),
      ],
      (index, snapshot) {
        if (index == 0) {
          likes = toMaps(snapshot, 'like');
        } else {
          superLikes = toMaps(snapshot, 'superlike');
        }
        return combined();
      },
    );
  }

  /// Whether the current user already swiped on [targetUserId].
  static Future<bool> hasAlreadySwiped(String targetUserId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return false;
    final id = '${currentUser.uid}_$targetUserId';
    try {
      final results = await Future.wait([
        _likes.doc(id).loggedGet(),
        _superLikes.doc(id).loggedGet(),
        _dislikes.doc(id).loggedGet(),
      ]);
      return results.any((doc) => doc.exists);
    } catch (e) {
      print('❌ Error checking swipe status: $e');
      return false;
    }
  }
}
