import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/state/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('theme persists and can be restored on restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettings(prefs);
    expect(settings.mode, ThemeMode.system);
    await settings.setTheme(ThemeMode.dark);
    expect(AppSettings(prefs).mode, ThemeMode.dark);
    await settings.setTheme(ThemeMode.light);
    expect(AppSettings(prefs).mode, ThemeMode.light);
    settings.dispose();
  });
}
