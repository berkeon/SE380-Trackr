import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/auth_screen.dart';
import 'screens/root_screen.dart';
import 'services/auth_service.dart';
import 'services/reminder_service.dart';
import 'state/app_settings.dart';

/// Loads settings and starts the app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings(await SharedPreferences.getInstance());
  final auth = await AuthService.initialize();
  try {
    // Remove old reminders; the current user's are scheduled after loading.
    await ReminderService.instance.resetAtStartup();
  } catch (_) {
    // Not a reason to keep the app closed. The store tries again.
  }
  runApp(HabitApp(auth: auth, settings: settings));
}

/// Shows the theme and the first screen.
class HabitApp extends StatelessWidget {
  final AuthService auth;
  final AppSettings settings;
  const HabitApp({super.key, required this.auth, required this.settings});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([auth, settings]),
    builder: (context, _) {
      final signedOut = auth.user == null && !auth.guest;
      // When the user changes, the key changes too. Flutter then builds
      // everything again, so nothing of the previous user stays open.
      final session = ValueKey(
        auth.user?.uid ?? (auth.guest ? 'local' : 'signed-out'),
      );
      return MaterialApp(
        key: session,
        title: 'Trackr',
        debugShowCheckedModeBanner: false,
        themeMode: settings.mode,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.teal,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: signedOut
            ? AuthScreen(auth: auth)
            : RootScreen(key: session, auth: auth, settings: settings),
      );
    },
  );
}
