import 'package:flutter/material.dart';

/// Circular avatar that falls back to an icon when the photo is missing or
/// fails to load (instead of NetworkImage('') throwing).
class UserAvatar extends StatelessWidget {
  final String photoUrl;
  final double radius;

  const UserAvatar({super.key, required this.photoUrl, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl.isNotEmpty;
    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.pink.shade50,
      foregroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
      onForegroundImageError: hasPhoto ? (_, __) {} : null,
      child: Icon(Icons.person, size: radius, color: Colors.pink.shade300),
    );
  }
}
