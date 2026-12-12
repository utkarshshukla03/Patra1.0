import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/match.dart';
import '../utils/stream_utils.dart';
import '../utils/firestore_logger.dart';

class MatchesService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static CollectionReference<Map<String, dynamic>> get _matches =>
      _firestore.collection('matches');

  /// Live list of the current user's active matches, newest activity first.
  ///
  /// Listens to both sides of the match (user1Id and user2Id) so a new match
  /// shows up immediately for both people. Legacy duplicate matches for the
  /// same pair are collapsed into one.
  static Stream<List<Match>> getUserMatches() {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return Stream.value([]);
    final me = currentUser.uid;

    List<Match> asUser1 = [];
    List<Match> asUser2 = [];

    List<Match> parse(QuerySnapshot<Map<String, dynamic>> snapshot) => snapshot
        .docs
        .map((doc) => Match.fromFirestore(doc))
        .where((match) => match.isActive)
        .toList();

    List<Match> combined() {
      final byOtherUser = <String, Match>{};
      for (final match in [...asUser1, ...asUser2]) {
        final otherId = match.getOtherUserId(me);
        final existing = byOtherUser[otherId];
        if (existing == null || _activity(match).isAfter(_activity(existing))) {
          byOtherUser[otherId] = match;
        }
      }
      final all = byOtherUser.values.toList()
        ..sort((a, b) => _activity(b).compareTo(_activity(a)));
      return all;
    }

    return mergeStreams<QuerySnapshot<Map<String, dynamic>>, List<Match>>(
      [
        _matches.where('user1Id', isEqualTo: me).loggedSnapshots(),
        _matches.where('user2Id', isEqualTo: me).loggedSnapshots(),
      ],
      (index, snapshot) {
        if (index == 0) {
          asUser1 = parse(snapshot);
        } else {
          asUser2 = parse(snapshot);
        }
        return combined();
      },
    );
  }

  static DateTime _activity(Match match) =>
      match.lastMessageAt ?? match.matchedAt;

  /// Ids of everyone the current user has ever matched with (including
  /// unmatched), used to keep them out of the discovery feed.
  static Future<Set<String>> getMatchedUserIds() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return {};
    final me = currentUser.uid;

    final results = await Future.wait([
      _matches.where('user1Id', isEqualTo: me).loggedGet(),
      _matches.where('user2Id', isEqualTo: me).loggedGet(),
    ]);
    return {
      for (final snapshot in results)
        for (final doc in snapshot.docs)
          Match.fromFirestore(doc).getOtherUserId(me),
    };
  }

  /// Unmatch: the conversation is frozen and disappears for both people.
  static Future<bool> unmatch(String matchId) async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;
      await _matches.doc(matchId).loggedUpdate({
        'isActive': false,
        'unmatchedBy': currentUser.uid,
        'unmatchedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      print('❌ Error unmatching: $e');
      return false;
    }
  }
}
