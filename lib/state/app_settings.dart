import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  final SharedPreferences preferences;
  AppSettings(this.preferences) {
    final value = preferences.getString('theme') ?? 'system';
    mode = ThemeMode.values.firstWhere(
      (m) => m.name == value,
      orElse: () => ThemeMode.system,
    );
  }
  late ThemeMode mode;
  Future<void> setTheme(ThemeMode next) async {
    if (!await preferences.setString('theme', next.name)) {
      throw StateError('Could not save theme');
    }
    mode = next;
    notifyListeners();
  }
}
