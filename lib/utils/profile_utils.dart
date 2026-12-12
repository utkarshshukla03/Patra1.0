import 'package:cloud_firestore/cloud_firestore.dart';

/// Shared helpers for user profile data.
///
/// Keep the college domain in sync with `collegeEmail()` in firestore.rules.
class ProfileUtils {
  static const String collegeDomain = 'thapar.edu';
  static const int minimumAge = 18;

  static final RegExp _collegeEmailPattern =
      RegExp(r'^[a-z0-9._%+-]+@thapar\.edu$');

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  static bool isCollegeEmail(String email) =>
      _collegeEmailPattern.hasMatch(normalizeEmail(email));

  /// Deterministic id for anything keyed by a pair of users (matches).
  static String pairId(String a, String b) =>
      a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  /// First usable photo of a user document, or '' if there is none.
  static String primaryPhoto(Map<String, dynamic> data) {
    final photoUrl = data['photoUrl'];
    if (photoUrl is String && photoUrl.isNotEmpty) return photoUrl;
    final photoUrls = data['photoUrls'];
    if (photoUrls is List) {
      for (final url in photoUrls) {
        if (url is String && url.isNotEmpty) return url;
      }
    }
    return '';
  }

  static int? calculateAge(dynamic dateOfBirth) {
    DateTime? dob;
    if (dateOfBirth is Timestamp) {
      dob = dateOfBirth.toDate();
    } else if (dateOfBirth is DateTime) {
      dob = dateOfBirth;
    } else if (dateOfBirth is String) {
      dob = DateTime.tryParse(dateOfBirth);
    }
    if (dob == null) return null;

    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  static int? ageOf(Map<String, dynamic> data) {
    final age = data['age'];
    if (age is int) return age;
    if (age is double) return age.toInt();
    if (age is String) return int.tryParse(age);
    return calculateAge(data['dateOfBirth']);
  }

  /// The small, public subset of a profile that is copied into likes,
  /// matches and notifications. Never put email, location or DOB here.
  static Map<String, dynamic> publicSnapshot(Map<String, dynamic> data) {
    return {
      'name': data['username'] ?? data['name'] ?? 'Unknown',
      'photo': primaryPhoto(data),
      'age': ageOf(data),
      'bio': data['bio'] ?? '',
    };
  }

  /// Reads a display name from either the current snapshot shape
  /// ({name, photo}) or the legacy one ({username, photoUrl}).
  static String snapshotName(Map<String, dynamic>? snapshot) {
    final name = snapshot?['name'] ?? snapshot?['username'];
    return name is String && name.isNotEmpty ? name : 'Unknown';
  }

  static String snapshotPhoto(Map<String, dynamic>? snapshot) {
    final photo = snapshot?['photo'] ?? snapshot?['photoUrl'];
    if (photo is String &&
        photo.isNotEmpty &&
        !photo.contains('via.placeholder.com')) {
      return photo;
    }
    return '';
  }
}
