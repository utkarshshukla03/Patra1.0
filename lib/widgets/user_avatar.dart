import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Circular avatar that falls back to an icon when the photo is missing or
/// fails to load (instead of NetworkImage('') throwing).
class UserAvatar extends StatelessWidget {
  final String photoUrl;
  final double radius;

  /// Screen-reader label, e.g. "Riya's photo". Leave null when the name is
  /// already read out next to the avatar.
  final String? semanticLabel;

  const UserAvatar({
    super.key,
    required this.photoUrl,
    this.radius = 20,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasPhoto = photoUrl.isNotEmpty;
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
      onForegroundImageError: hasPhoto ? (_, __) {} : null,
      child: Icon(
        Icons.person,
        size: radius,
        color: colors.onPrimaryContainer.withValues(alpha: 0.6),
      ),
    );
    return semanticLabel == null
        ? ExcludeSemantics(child: avatar)
        : Semantics(label: semanticLabel, image: true, child: avatar);
  }
}
