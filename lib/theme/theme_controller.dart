import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's light / dark / follow-the-phone choice, saved on this device.
///
/// [MyApp] listens to [instance]; Settings → Appearance changes it.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController() : super(ThemeMode.system);

  static final instance = ThemeController();

  static const _key = 'theme_mode';

  /// Reads the saved choice. Keeps "system" if there is none or it fails.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      value = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (e) {
      debugPrint('Theme choice not loaded: $e');
    }
  }

  /// Applies [mode] right away and saves it.
  Future<void> set(ThemeMode mode) async {
    value = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (e) {
      debugPrint('Theme choice not saved: $e');
    }
  }

  static String label(ThemeMode mode) => switch (mode) {
        ThemeMode.system => 'Same as phone',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  static IconData icon(ThemeMode mode) => switch (mode) {
        ThemeMode.system => Icons.brightness_auto_rounded,
        ThemeMode.light => Icons.light_mode_rounded,
        ThemeMode.dark => Icons.dark_mode_rounded,
      };
}
