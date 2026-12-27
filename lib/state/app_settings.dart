import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The theme choice. It is saved on the phone as "system", "light" or "dark".
class AppSettings extends ChangeNotifier {
  final SharedPreferences preferences;
  ThemeMode mode;

  AppSettings(this.preferences)
    : mode =
          ThemeMode.values.asNameMap()[preferences.getString('theme')] ??
          ThemeMode.system;

  Future<void> setTheme(ThemeMode next) async {
    if (!await preferences.setString('theme', next.name)) {
      throw StateError('Could not save theme');
    }
    mode = next;
    notifyListeners();
  }
}
