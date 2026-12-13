import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/profile_utils.dart';
import 'cloudinary_service.dart';
import '../utils/firestore_logger.dart';

class UsernameTakenException implements Exception {
  @override
  String toString() => 'That username is already taken.';
}

/// Profile creation and maintenance.
///
/// Public profile: users/{uid}. Private data (email, date of birth):
/// users/{uid}/private/details, readable only by the owner.
/// Username reservations: usernames/{lowercaseName} -> {uid}.
class ProfileService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _firestore.collection('users').doc(uid);

  static DocumentReference<Map<String, dynamic>> _privateRef(String uid) =>
      _userRef(uid).collection('private').doc('details');

  static DocumentReference<Map<String, dynamic>> _usernameRef(String name) =>
      _firestore.collection('usernames').doc(name.toLowerCase());

  /// Whether [username] is free (or already reserved by the current user).
  static Future<bool> isUsernameAvailable(String username) async {
    final me = _auth.currentUser?.uid;
    final lower = username.trim().toLowerCase();

    final reservation = await _usernameRef(lower).loggedGet();
    if (reservation.exists) return reservation.data()?['uid'] == me;

    // Accounts created before reservations existed only have the field.
    final legacy = await _firestore
        .collection('users')
        .where('username', isEqualTo: lower)
        .limit(1)
        .loggedGet();
    return legacy.docs.isEmpty || legacy.docs.first.id == me;
  }

  /// Creates the full profile at the end of onboarding.
  ///
  /// Photos are uploaded first; then the username reservation, public profile
  /// and private details are written in one transaction. Throws
  /// [UsernameTakenException] if someone else took the username meanwhile.
  /// Returns how many of the selected photos failed to upload.
  static Future<int> completeProfile({
    required String username,
    required String gender,
    required DateTime dateOfBirth,
    required List<String> lookingFor,
    required List<String> interests,
    required List<XFile> photos,
    required String bio,
    required String location,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Not signed in');

    final age = ProfileUtils.calculateAge(dateOfBirth);
    if (age == null || age < ProfileUtils.minimumAge) {
      throw ArgumentError('You must be at least ${ProfileUtils.minimumAge}.');
    }

    final photoUrls = await CloudinaryService().uploadMultipleImagesFromXFiles(
      photos,
      folder: CloudinaryService.profileFolder(user.uid),
    );
    final failedUploads = photos.length - photoUrls.length;

    final lower = username.trim().toLowerCase();
    await _firestore.loggedTransaction('createProfile', (tx) async {
      final reservation = await tx.get(_usernameRef(lower));
      final existingProfile = await tx.get(_userRef(user.uid));

      if (reservation.exists && reservation.data()?['uid'] != user.uid) {
        throw UsernameTakenException();
      }
      if (!reservation.exists) {
        tx.set(_usernameRef(lower), {
          'uid': user.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      tx.set(_userRef(user.uid), {
        'uid': user.uid,
        'username': lower,
        'name': username.trim(),
        'photoUrl': photoUrls.isNotEmpty ? photoUrls.first : '',
        'photoUrls': photoUrls,
        'bio': bio,
        'gender': gender,
        'orientation': lookingFor,
        'interests': interests,
        'location': location,
        'age': age,
        'isProfileComplete': true,
        'createdAt': existingProfile.data()?['createdAt'] ??
            FieldValue.serverTimestamp(),
        // boostStartedAt only changes through a boost (firestore.rules);
        // keep it so this full overwrite doesn't drop it.
        if (existingProfile.data()?['boostStartedAt'] != null)
          'boostStartedAt': existingProfile.data()!['boostStartedAt'],
        'updatedAt': FieldValue.serverTimestamp(),
        'lastLoginAt': FieldValue.serverTimestamp(),
      });

      tx.set(_privateRef(user.uid), {
        'email': ProfileUtils.normalizeEmail(user.email ?? ''),
        'dateOfBirth': Timestamp.fromDate(dateOfBirth),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    return failedUploads;
  }

  /// Runs once per app session for a signed-in user with a profile:
  /// - moves legacy public `email` / `dateOfBirth` into the private doc
  /// - backfills the username reservation for legacy accounts
  /// - keeps the public `age` current (it is derived from the private DOB)
  static Future<void> runMaintenance(Map<String, dynamic> publicData) async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final privateDoc = await _privateRef(user.uid).loggedGet();
      final privateData = privateDoc.data() ?? {};

      final Map<String, dynamic> privateUpdate = {};
      final Map<String, dynamic> publicUpdate = {};

      if (publicData.containsKey('email')) {
        privateUpdate['email'] =
            privateData['email'] ?? publicData['email'] ?? user.email;
        publicUpdate['email'] = FieldValue.delete();
      }
      if (publicData.containsKey('dateOfBirth')) {
        privateUpdate['dateOfBirth'] =
            privateData['dateOfBirth'] ?? publicData['dateOfBirth'];
        publicUpdate['dateOfBirth'] = FieldValue.delete();
      }

      final dob = privateData['dateOfBirth'] ?? publicData['dateOfBirth'];
      final age = ProfileUtils.calculateAge(dob);
      if (age != null && age != publicData['age']) {
        publicUpdate['age'] = age;
      }
      if (publicData['uid'] != user.uid) publicUpdate['uid'] = user.uid;

      if (privateUpdate.isNotEmpty) {
        await _privateRef(user.uid)
            .loggedSet(privateUpdate, SetOptions(merge: true));
      }
      if (publicUpdate.isNotEmpty) {
        await _userRef(user.uid).loggedUpdate(publicUpdate);
      }

      final username = publicData['username'];
      if (username is String && username.isNotEmpty) {
        final reservation = await _usernameRef(username).loggedGet();
        if (!reservation.exists) {
          await _usernameRef(username).loggedSet({
            'uid': user.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      // Maintenance is best effort; never block the app on it.
      print('⚠️ Profile maintenance failed: $e');
    }
  }
}
