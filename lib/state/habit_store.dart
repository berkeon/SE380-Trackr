import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/habit_repository.dart';
import '../db/habit_db.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';
import '../services/habit_statistics.dart';
import '../services/reminder_service.dart';

/// The state shared by all screens. Screens read the habits from here and call
/// save / toggle / remove; when something changes, notifyListeners() makes them
/// draw again. The data itself is kept by the repository.
class HabitStore extends ChangeNotifier {
  final HabitRepository repository;
  final DateTime Function() clock; // Tests use a fixed date here.
  final ReminderService? reminders;

  bool loading = true;
  String? error;
  String? reminderError;
  HabitData _data = const HabitData([], {});
  final Set<String> _busy = {}; // Ids of habits that are being changed now.
  StreamSubscription<HabitData>? _subscription;
  bool _disposed = false;

  HabitStore({
    HabitRepository? repository,
    DateTime Function()? clock,
    this.reminders,
  }) : repository = repository ?? HabitDb(),
       clock = clock ?? DateTime.now {
    reminders?.claim(this);
  }

  // ---- Reading ----

  List<Habit> get habits => List.unmodifiable(_data.habits);
  bool get pendingWrites => _data.pendingWrites;
  bool get fromCache => _data.fromCache;
  bool isBusy(String id) => _busy.contains(id);
  bool isDone(String id, DateTime day) =>
      _data.completions[id]?.contains(dateKey(day)) ?? false;
  bool isSkipped(String id, DateTime day) =>
      _data.skips[id]?.contains(dateKey(day)) ?? false;

  /// Streaks, percentages and daily counts for the current data.
  HabitStatistics get stats =>
      HabitStatistics(habits, _data.completions, clock(), skips: _data.skips);

  /// Starts listening to the repository. Also used by the Retry button.
  Future<void> load() async {
    await _subscription?.cancel();
    if (_disposed) return;
    loading = true;
    error = null;
    _notify();
    _subscription = repository.watch().listen(_onData, onError: _onError);
  }

  void _onData(HabitData data) {
    if (_disposed) return;
    _data = data;
    loading = false;
    error = null;
    _notify();
    refreshReminders();
  }

  void _onError(Object _) {
    if (_disposed) return;
    loading = false;
    error =
        'Could not load or sync your habits. Check your connection and try again.';
    _notify();
  }

  // ---- Changing ----

  /// Creates a new habit, or updates [existing] if it is given.
  Future<void> save({
    Habit? existing,
    required String name,
    required int colorIndex,
    required int days,
    required int? reminderMinutes,
  }) async {
    name = name.trim();
    final validName = name.isNotEmpty && name.length <= 100;
    final validDays = days >= 1 && days <= everyDay;
    final validColor = colorIndex >= 0 && colorIndex < Habit.palette.length;
    final validReminder =
        reminderMinutes == null ||
        (reminderMinutes >= 0 && reminderMinutes < 24 * 60);
    if (!validName || !validDays || !validColor || !validReminder) {
      throw ArgumentError('Invalid habit');
    }

    final now = clock();
    final habit = existing == null
        ? Habit(
            id: Habit.newId(),
            name: name,
            colorIndex: colorIndex,
            days: days,
            createdOn: dateKey(now),
            reminderMinutes: reminderMinutes,
            schedules: {dateKey(now): days},
          )
        : existing.edited(
            name: name,
            colorIndex: colorIndex,
            days: days,
            reminderMinutes: reminderMinutes,
            now: now,
          );
    await repository.save(habit, creating: existing == null);
  }

  Future<void> remove(Habit habit) =>
      _runOnce(habit.id!, () => repository.remove(habit.id!));

  /// Marks the habit as done on [day], or takes the mark back.
  Future<void> toggle(Habit habit, DateTime day) async {
    if (!_canChange(habit, day)) return;
    final id = habit.id!;
    final date = dateKey(day);
    await _runOnce(id, () async {
      final done = !isDone(id, day);
      await repository.setDone(id, date, done);
      if (_disposed) return;
      // Update our copy now, without waiting for the repository's next data.
      _data.skips[id]?.remove(date);
      final dates = _data.completions.putIfAbsent(id, () => {});
      done ? dates.add(date) : dates.remove(date);
    });
  }

  /// Skips the habit on [day] (ill, on holiday), or takes the skip back.
  Future<void> toggleSkip(Habit habit, DateTime day) async {
    if (!_canChange(habit, day)) return;
    final id = habit.id!;
    final date = dateKey(day);
    await _runOnce(id, () async {
      final skipped = !isSkipped(id, day);
      await repository.setSkipped(id, date, skipped);
      if (_disposed) return;
      _data.completions[id]?.remove(date);
      final dates = _data.skips.putIfAbsent(id, () => {});
      skipped ? dates.add(date) : dates.remove(date);
    });
  }

  /// Coming days and days that are not scheduled cannot be changed.
  bool _canChange(Habit habit, DateTime day) =>
      !dayOnly(day).isAfter(dayOnly(clock())) && habit.isScheduled(day);

  /// Ignores a second tap on the same habit while the first is still running.
  Future<void> _runOnce(String id, Future<void> Function() action) async {
    if (!_busy.add(id)) return;
    _notify();
    try {
      await action();
    } finally {
      _busy.remove(id);
      _notify();
    }
  }

  // ---- Reminders and date ----

  /// Called when a new day starts while the app is open.
  void refreshDate() {
    _notify();
    refreshReminders();
  }

  Future<void> refreshReminders() async {
    final service = reminders;
    if (service == null || _disposed) return;
    try {
      await service.sync(this, _data);
      if (reminderError == null) return;
      reminderError = null;
    } catch (_) {
      reminderError =
          'Reminders could not be scheduled. Check notification permissions and retry.';
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_close());
    super.dispose();
  }

  Future<void> _close() async {
    await _subscription?.cancel();
    try {
      await reminders?.clear(this);
    } catch (_) {
      // The next store schedules the reminders again anyway.
    }
    await repository.dispose();
  }
}
