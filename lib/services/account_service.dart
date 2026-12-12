import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/api_logger.dart';
import '../utils/firestore_logger.dart';

/// Account-level operations (deletion).
class AccountService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Deletes the current user's account and the data they own.
  ///
  /// Re-authenticates first (Firebase requires a recent login to delete an
  /// account) so we never end up with data deleted but the account left
  /// behind. Returns null on success or an error message.
  ///
  /// Not covered from the client (needs a server job / Cloud Function):
  /// Cloudinary images, other people's likes/messages that reference this
  /// user.
  static Future<String?> deleteAccount({required String password}) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) return 'You are not signed in.';

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        return 'Incorrect password.';
      }
      return 'Could not confirm your password. Please try again.';
    }

    final uid = user.uid;
    try {
      final userDoc = await _firestore.collection('users').doc(uid).loggedGet();
      final username = userDoc.data()?['username'];

      final batch = _BatchWriter(_firestore);

      // Swipes I made.
      for (final collection in ['likes', 'super_likes', 'dislikes']) {
        final snapshot = await _firestore
            .collection(collection)
            .where('fromUserId', isEqualTo: uid)
            .loggedGet();
        for (final doc in snapshot.docs) {
          await batch.delete(doc.reference);
        }
      }

      // End my matches so the other person can't keep messaging.
      for (final field in ['user1Id', 'user2Id']) {
        final snapshot = await _firestore
            .collection('matches')
            .where(field, isEqualTo: uid)
            .loggedGet();
        for (final doc in snapshot.docs) {
          if (doc.data()['isActive'] == true) {
            await batch.update(doc.reference, {
              'isActive': false,
              'unmatchedBy': uid,
              'unmatchedAt': FieldValue.serverTimestamp(),
            });
          }
        }
      }

      // My stories (they include my location).
      final stories = await _firestore
          .collection('stories')
          .where('userId', isEqualTo: uid)
          .loggedGet();
      for (final doc in stories.docs) {
        await batch.delete(doc.reference);
      }

      // My notifications and blocks.
      final notifications = await _firestore
          .collection('match_notifications')
          .where('toUserId', isEqualTo: uid)
          .loggedGet();
      for (final doc in notifications.docs) {
        await batch.delete(doc.reference);
      }
      final blocks = await _firestore
          .collection('blocks')
          .where('blockerId', isEqualTo: uid)
          .loggedGet();
      for (final doc in blocks.docs) {
        await batch.delete(doc.reference);
      }

      // Profile, private details and username reservation.
      if (username is String && username.isNotEmpty) {
        final reservation =
            await _firestore.collection('usernames').doc(username).loggedGet();
        if (reservation.data()?['uid'] == uid) {
          await batch.delete(reservation.reference);
        }
      }
      await batch.delete(_firestore
          .collection('users')
          .doc(uid)
          .collection('private')
          .doc('details'));
      await batch.delete(_firestore.collection('users').doc(uid));
      await batch.commit();

      await ApiLogger.track('Auth', 'deleteUser', user.delete);
      return null;
    } catch (e) {
      print('❌ Error deleting account: $e');
      return 'Could not delete your account. Please try again.';
    }
  }
}

/// Splits writes into batches of at most 450 operations (Firestore limit 500).
class _BatchWriter {
  final FirebaseFirestore _firestore;
  WriteBatch _batch;
  int _count = 0;

  _BatchWriter(this._firestore) : _batch = _firestore.batch();

  Future<void> _flushIfFull() async {
    if (_count < 450) return;
    await _batch.loggedCommit('deleteAccount');
    _batch = _firestore.batch();
    _count = 0;
  }

  Future<void> delete(DocumentReference ref) async {
    _batch.delete(ref);
    _count++;
    await _flushIfFull();
  }

  Future<void> update(DocumentReference ref, Map<String, dynamic> data) async {
    _batch.update(ref, data);
    _count++;
    await _flushIfFull();
  }

  Future<void> commit() async {
    if (_count > 0) await _batch.loggedCommit('deleteAccount');
  }
}
