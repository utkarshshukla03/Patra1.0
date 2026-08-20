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
  // Boost-related fields
  final bool? isBoostActive;
  final DateTime? boostStartTime;
  final DateTime? boostExpiryTime;
  final DateTime? lastBoostPurchase;
  final int? totalBoostsPurchased;
  final List<Map<String, String>>? prompts;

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
    // Boost-related parameters
    this.isBoostActive,
    this.boostStartTime,
    this.boostExpiryTime,
    this.lastBoostPurchase,
    this.totalBoostsPurchased,
    this.prompts,
  });

  static User fromSnap(DocumentSnapshot snap) {
    var snapshot = snap.data() as Map<String, dynamic>;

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

    // Helper function to safely convert to List<Map<String, String>>
    List<Map<String, String>>? safePromptsList(dynamic value) {
      if (value == null) return null;
      if (value is List) {
        List<Map<String, String>> list = [];
        for (var item in value) {
          if (item is Map) {
            list.add({
              'question': item['question']?.toString() ?? '',
              'answer': item['answer']?.toString() ?? '',
            });
          }
        }
        return list;
      }
      return null;
    }

    return User(
      email: snapshot['email'] ?? '',
      uid: snapshot['uid'] ?? '',
      photoUrl: snapshot['photoUrl'] ?? '',
      username: snapshot['username'] ?? '',
      bio: snapshot['bio'],
      age: snapshot['age'],
      gender: snapshot['gender'],
      orientation: safeStringList(snapshot['orientation']),
      interests: safeStringList(snapshot['interests']),
      location: snapshot['location'],
      photoUrls: safeStringList(snapshot['photoUrls']),
      dateOfBirth: snapshot['dateOfBirth'] != null
          ? (snapshot['dateOfBirth'] as Timestamp).toDate()
          : null,
      createdAt: snapshot['createdAt'] != null
          ? (snapshot['createdAt'] as Timestamp).toDate()
          : null,
      updatedAt: snapshot['updatedAt'] != null
          ? (snapshot['updatedAt'] as Timestamp).toDate()
          : null,
      // Boost-related fields
      isBoostActive: snapshot['isBoostActive'] ?? false,
      boostStartTime: snapshot['boostStartTime'] != null
          ? (snapshot['boostStartTime'] as Timestamp).toDate()
          : null,
      boostExpiryTime: snapshot['boostExpiryTime'] != null
          ? (snapshot['boostExpiryTime'] as Timestamp).toDate()
          : null,
      lastBoostPurchase: snapshot['lastBoostPurchase'] != null
          ? (snapshot['lastBoostPurchase'] as Timestamp).toDate()
          : null,
      totalBoostsPurchased: snapshot['totalBoostsPurchased'] ?? 0,
      prompts: safePromptsList(snapshot['prompts']),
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
        // Boost-related fields
        "isBoostActive": isBoostActive,
        "boostStartTime":
            boostStartTime != null ? Timestamp.fromDate(boostStartTime!) : null,
        "boostExpiryTime": boostExpiryTime != null
            ? Timestamp.fromDate(boostExpiryTime!)
            : null,
        "lastBoostPurchase": lastBoostPurchase != null
            ? Timestamp.fromDate(lastBoostPurchase!)
            : null,
        "totalBoostsPurchased": totalBoostsPurchased,
        "prompts": prompts,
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

  // Check if boost is currently active
  bool get hasActiveBoost {
    if (isBoostActive != true || boostExpiryTime == null) return false;
    return DateTime.now().isBefore(boostExpiryTime!);
  }

  // Get remaining boost time
  Duration get remainingBoostTime {
    if (!hasActiveBoost) return Duration.zero;
    return boostExpiryTime!.difference(DateTime.now());
  }
}
