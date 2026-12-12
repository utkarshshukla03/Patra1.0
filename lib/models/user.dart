import 'package:cloud_firestore/cloud_firestore.dart';

class User {
  final String email;
  final String uid;
  final String photoUrl;
  final String username;
  final String? bio;
  final int? age;
  final String? gender;
  final List<String>? orientation;
  final List<String>? interests;
  final String? location;
  final List<String>? photoUrls;
  final DateTime? dateOfBirth;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const User({
    required this.email,
    required this.uid,
    required this.photoUrl,
    required this.username,
    this.bio,
    this.age,
    this.gender,
    this.orientation,
    this.interests,
    this.location,
    this.photoUrls,
    this.dateOfBirth,
    this.createdAt,
    this.updatedAt,
  });

  static User fromSnap(DocumentSnapshot snap) {
    return fromMap(snap.data() as Map<String, dynamic>, id: snap.id);
  }

  /// Builds a user from a Firestore map, tolerating missing or legacy fields.
  static User fromMap(Map<String, dynamic> snapshot, {String? id}) {
    // Helper function to safely convert to List<String>
    List<String>? safeStringList(dynamic value) {
      if (value == null) return null;
      if (value is List) {
        return value
            .map((e) => e?.toString() ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
      }
      if (value is String && value.isNotEmpty) {
        return [value];
      }
      return null;
    }

    DateTime? toDate(dynamic value) => value is Timestamp ? value.toDate() : null;

    final age = snapshot['age'];
    return User(
      email: snapshot['email'] ?? '',
      uid: snapshot['uid'] ?? id ?? '',
      photoUrl: snapshot['photoUrl'] ?? '',
      username: snapshot['username'] ?? '',
      bio: snapshot['bio'],
      age: age is num ? age.toInt() : (age is String ? int.tryParse(age) : null),
      gender: snapshot['gender'],
      orientation: safeStringList(snapshot['orientation']),
      interests: safeStringList(snapshot['interests']),
      location: snapshot['location'],
      photoUrls: safeStringList(snapshot['photoUrls']),
      dateOfBirth: toDate(snapshot['dateOfBirth']),
      createdAt: toDate(snapshot['createdAt']),
      updatedAt: toDate(snapshot['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() => {
        "username": username,
        "uid": uid,
        "email": email,
        "photoUrl": photoUrl,
        "bio": bio,
        "age": age,
        "gender": gender,
        "orientation": orientation,
        "interests": interests,
        "location": location,
        "photoUrls": photoUrls,
        "dateOfBirth":
            dateOfBirth != null ? Timestamp.fromDate(dateOfBirth!) : null,
        "createdAt": createdAt != null ? Timestamp.fromDate(createdAt!) : null,
        "updatedAt": updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
      };

  // Calculate age from date of birth
  int get calculatedAge {
    if (age != null) return age!;
    if (dateOfBirth == null) return 0;

    final now = DateTime.now();
    int calculatedAge = now.year - dateOfBirth!.year;
    if (now.month < dateOfBirth!.month ||
        (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
      calculatedAge--;
    }
    return calculatedAge;
  }

  // Get primary photo URL
  String get primaryPhotoUrl {
    if (photoUrls != null && photoUrls!.isNotEmpty) {
      return photoUrls!.first;
    }
    return photoUrl;
  }

  /// Age label for display; empty when unknown instead of a fake "0".
  String get ageLabel {
    final value = calculatedAge;
    return value > 0 ? '$value' : '';
  }
}
