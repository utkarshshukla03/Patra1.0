/// The parts of a profile the user can fill in, in the order the edit
/// form shows them.
enum ProfileField { photos, bio, interests, lookingFor, location, gender }

/// One thing still missing from a profile, phrased as a next step.
class ProfileNudge {
  final ProfileField field;
  final String label;

  const ProfileNudge(this.field, this.label);
}

/// How complete a profile is, and what to add next.
///
/// Each check counts the same. Fuller profiles get more likes, so the
/// profile page shows the score and the first missing items until it
/// reaches 100%.
class ProfileCompleteness {
  static const int recommendedPhotos = 3;
  static const int recommendedInterests = 3;

  /// What to add next, most useful first. While there are no photos it
  /// says "Add a photo" rather than also asking for three.
  final List<ProfileNudge> missing;

  /// 0 to 100.
  final int percent;

  const ProfileCompleteness._(this.missing, this.percent);

  factory ProfileCompleteness.of({
    required int photoCount,
    String? bio,
    List<String>? interests,
    List<String>? lookingFor,
    String? location,
    String? gender,
  }) {
    final checks = <(bool, ProfileNudge?)>[
      (photoCount > 0, const ProfileNudge(ProfileField.photos, 'Add a photo')),
      (
        photoCount >= recommendedPhotos,
        photoCount == 0
            ? null
            : const ProfileNudge(
                ProfileField.photos, 'Add $recommendedPhotos+ photos'),
      ),
      (
        (bio ?? '').trim().isNotEmpty,
        const ProfileNudge(ProfileField.bio, 'Write a bio'),
      ),
      (
        (interests ?? const []).length >= recommendedInterests,
        const ProfileNudge(
            ProfileField.interests, 'Pick $recommendedInterests+ interests'),
      ),
      (
        (lookingFor ?? const []).isNotEmpty,
        const ProfileNudge(
            ProfileField.lookingFor, 'Say what you\'re looking for'),
      ),
      (
        (location ?? '').trim().isNotEmpty,
        const ProfileNudge(ProfileField.location, 'Add your location'),
      ),
      (
        (gender ?? '').isNotEmpty,
        const ProfileNudge(ProfileField.gender, 'Add your gender'),
      ),
    ];
    final done = checks.where((c) => c.$1).length;
    return ProfileCompleteness._(
      [
        for (final (ok, nudge) in checks)
          if (!ok && nudge != null) nudge
      ],
      (done * 100 / checks.length).round(),
    );
  }

  bool get isComplete => percent == 100;
}
