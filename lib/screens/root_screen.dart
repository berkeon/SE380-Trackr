import 'dart:async';
import 'package:flutter/material.dart';
import '../data/demo_habit_repository.dart';
import '../db/habit_db.dart';
import '../models/habit.dart';
import '../services/auth_service.dart';
import '../services/reminder_service.dart';
import '../state/app_settings.dart';
import '../state/habit_store.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'stats_screen.dart';

/// The frame around the three tabs. It creates the HabitStore they share.
class RootScreen extends StatefulWidget {
  final AuthService auth;
  final AppSettings settings;
  const RootScreen({super.key, required this.auth, required this.settings});
  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> with WidgetsBindingObserver {
  late final HabitStore store;
  late final Timer _timer;
  int _tab = 0;
  String _today = dateKey(DateTime.now());

  /// Creates the shared store and starts the day check.
  @override
  void initState() {
    super.initState();
    // Signed in: account data plus local samples. Guest: local data.
    final uid = widget.auth.user?.uid;
    store = HabitStore(
      repository: uid == null
          ? HabitDb(seedDemoData: true)
          : DemoHabitRepository.forAccount(uid),
      reminders: ReminderService.instance,
    );
    store.load();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _checkDay());
  }

  /// Stops the timer and releases the store.
  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    store.dispose();
    super.dispose();
  }

  /// Refreshes the data when the date changes.
  void _checkDay() {
    final now = dateKey(DateTime.now());
    if (now == _today) return;
    _today = now;
    store.refreshDate();
  }

  /// Checks the date when the app becomes active.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _checkDay();
    store.refreshReminders();
  }

  /// Shows the selected tab and any errors.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) => Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (store.error != null) _errorBanner(store.error!, store.load),
            if (store.reminderError != null)
              _errorBanner(store.reminderError!, store.refreshReminders),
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
              // Keeps all three tabs alive and shows the selected one.
              child: IndexedStack(
                index: _tab,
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
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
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

  /// Shows an error with a Retry button.
  Widget _errorBanner(String message, VoidCallback onRetry) => MaterialBanner(
    content: Text(message),
    actions: [TextButton(onPressed: onRetry, child: const Text('Retry'))],
  );
}
