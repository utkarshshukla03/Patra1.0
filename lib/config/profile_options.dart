import 'package:flutter/material.dart';

/// One selectable profile value (gender, "looking for" or interest).
class ProfileOption {
  final String value;
  final IconData icon;
  final Color color;

  const ProfileOption(this.value, this.icon, this.color);
}

/// Profile choices shared by sign-up and the profile editor, so both always
/// offer the same values and limits. Values are stored as-is in Firestore;
/// don't rename existing ones.
class ProfileOptions {
  static const int maxInterests = 10;

  /// "Open" means open to every kind of connection, so it can't be combined
  /// with other choices.
  static const String openToAll = 'Open';

  static final List<ProfileOption> genders = [
    const ProfileOption('Woman', Icons.female, Colors.pink),
    const ProfileOption('Man', Icons.male, Colors.blue),
    const ProfileOption('Non-binary', Icons.circle, Colors.purple),
    ProfileOption('Trans Woman', Icons.transgender, Colors.pink.shade300),
    ProfileOption('Trans Man', Icons.transgender, Colors.blue.shade300),
    const ProfileOption('Genderfluid', Icons.water_drop, Colors.indigo),
    ProfileOption('Agender', Icons.circle_outlined, Colors.grey.shade600),
    const ProfileOption('Other', Icons.more_horiz, Colors.orange),
    const ProfileOption('Prefer not to say', Icons.help_outline, Colors.grey),
  ];

  static const List<ProfileOption> lookingFor = [
    ProfileOption('Friends', Icons.people, Colors.lightBlue),
    ProfileOption('Study Buddy', Icons.school, Colors.green),
    ProfileOption('Fun', Icons.celebration, Colors.orange),
    ProfileOption('Casual', Icons.coffee, Colors.amber),
    ProfileOption('Long Term', Icons.favorite, Colors.red),
    ProfileOption('Activity', Icons.directions_run, Colors.deepOrange),
    ProfileOption(openToAll, Icons.explore, Colors.indigo),
  ];

  static const List<ProfileOption> interests = [
    ProfileOption('Music', Icons.music_note, Colors.purple),
    ProfileOption('Sports', Icons.sports_soccer, Colors.green),
    ProfileOption('Travel', Icons.flight_takeoff, Colors.blue),
    ProfileOption('Photography', Icons.camera_alt, Colors.orange),
    ProfileOption('Reading', Icons.menu_book, Colors.brown),
    ProfileOption('Gaming', Icons.sports_esports, Colors.indigo),
    ProfileOption('Cooking', Icons.restaurant, Colors.red),
    ProfileOption('Art', Icons.palette, Colors.pink),
    ProfileOption('Dancing', Icons.music_video, Colors.purple),
    ProfileOption('Fitness', Icons.fitness_center, Colors.orange),
    ProfileOption('Movies', Icons.local_movies, Colors.blue),
    ProfileOption('Tech', Icons.computer, Colors.cyan),
    ProfileOption('Fashion', Icons.checkroom, Colors.pink),
    ProfileOption('Pets', Icons.pets, Colors.brown),
    ProfileOption('Yoga', Icons.self_improvement, Colors.green),
    ProfileOption('Writing', Icons.edit, Colors.indigo),
    ProfileOption('Hiking', Icons.hiking, Colors.green),
    ProfileOption('Coffee', Icons.coffee, Colors.brown),
    ProfileOption('Meditation', Icons.spa, Colors.purple),
    ProfileOption('Volunteering', Icons.volunteer_activism, Colors.red),
  ];

  /// The option values, plus any [selected] values that aren't offered any
  /// more (older profiles), so they still show up and can be removed.
  static List<String> valuesWithSelected(
      List<ProfileOption> options, Iterable<String> selected) {
    final values = options.map((o) => o.value).toList();
    for (final value in selected) {
      if (!values.contains(value)) values.add(value);
    }
    return values;
  }

  /// Toggles [value] in a "looking for" selection, keeping "Open" exclusive.
  static List<String> toggleLookingFor(List<String> current, String value) {
    if (value == openToAll) {
      return current.contains(openToAll) ? [] : [openToAll];
    }
    final next = current.where((v) => v != openToAll).toList();
    if (next.contains(value)) {
      next.remove(value);
    } else {
      next.add(value);
    }
    return next;
  }

  /// Toggles [value] in an interests selection, respecting [maxInterests].
  /// Returns null when the limit stops the value from being added.
  static List<String>? toggleInterest(List<String> current, String value) {
    if (current.contains(value)) {
      return current.where((v) => v != value).toList();
    }
    if (current.length >= maxInterests) return null;
    return [...current, value];
  }
}
