import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/cloud_habit_repository.dart';
import 'db/habit_db.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stats_screen.dart';
import 'services/auth_service.dart';
import 'services/reminder_service.dart';
import 'state/app_settings.dart';
import 'state/habit_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = AppSettings(await SharedPreferences.getInstance());
  final auth = await AuthService.initialize();
  // Remove stale notifications before exposing a signed-out screen. The active
  // user's repository will restore only its own reminders after loading.
  try {
    await ReminderService.instance.resetAtStartup();
  } catch (_) {
    /* Retried by the store. */
  }
  runApp(HabitApp(auth: auth, settings: settings));
}

class HabitApp extends StatelessWidget {
  final AuthService auth;
  final AppSettings settings;
  const HabitApp({super.key, required this.auth, required this.settings});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([auth, settings]),
    builder: (context, _) {
      final session = auth.user?.uid ?? (auth.guest ? 'local' : 'signed-out');
      return MaterialApp(
        // Recreate the navigator on session changes, closing editor routes that
        // belong to the previous user as well as disposing their repository.
        key: ValueKey(session),
        title: 'Trackr',
        debugShowCheckedModeBanner: false,
        themeMode: settings.mode,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.teal,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: auth.user == null && !auth.guest
            ? AuthScreen(auth: auth)
            : RootScreen(
                key: ValueKey(session),
                auth: auth,
                settings: settings,
              ),
      );
    },
  );
}

class RootScreen extends StatefulWidget {
  final AuthService auth;
  final AppSettings settings;
  const RootScreen({super.key, required this.auth, required this.settings});
  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> with WidgetsBindingObserver {
  late final HabitStore store;
  Timer? _timer;
  int _index = 0;
  String _day = HabitStore.key(DateTime.now());
  @override
  void initState() {
    super.initState();
    final uid = widget.auth.user?.uid;
    store = HabitStore(
      repository: uid == null ? HabitDb() : CloudHabitRepository(uid),
      reminders: ReminderService.instance,
    );
    unawaited(store.load());
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _checkDay());
  }

  void _checkDay() {
    final day = HabitStore.key(DateTime.now());
    if (day != _day) {
      _day = day;
      store.refreshDate();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDay();
      store.refreshReminders();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (store.error != null)
              MaterialBanner(
                content: Text(store.error!),
                actions: [
                  TextButton(onPressed: store.load, child: const Text('Retry')),
                ],
              ),
            if (store.reminderError != null)
              MaterialBanner(
                content: Text(store.reminderError!),
                actions: [
                  TextButton(
                    onPressed: store.refreshReminders,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            if (widget.auth.user != null &&
                (store.pendingWrites || store.fromCache))
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  store.pendingWrites
                      ? 'Changes saved on this device · waiting to sync'
                      : 'Showing cached data · connect to refresh',
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: [
                  HomeScreen(store: store),
                  StatsScreen(store: store),
                  ProfileScreen(
                    auth: widget.auth,
                    settings: widget.settings,
                    store: store,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: 'Habits',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Stats',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    ),
  );
}
