import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The theme choice. It is saved on the phone as "system", "light" or "dark".
class AppSettings extends ChangeNotifier {
  final SharedPreferences preferences;
  ThemeMode mode;

  /// Reads the saved theme or uses the system theme.
  AppSettings(this.preferences)
    : mode =
          ThemeMode.values.asNameMap()[preferences.getString('theme')] ??
          ThemeMode.system;

  /// Saves the theme and tells the app to update.
  Future<void> setTheme(ThemeMode next) async {
    if (!await preferences.setString('theme', next.name)) {
      throw StateError('Could not save theme');
    }
    mode = next;
    notifyListeners();
  }
}
