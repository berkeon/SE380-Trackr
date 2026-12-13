import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/habit_repository.dart';
import '../db/habit_db.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';
import '../services/habit_statistics.dart';
import '../services/reminder_service.dart';

class HabitStore extends ChangeNotifier {
  final HabitRepository repository;
  final DateTime Function() clock;
  final ReminderService? reminders;
  StreamSubscription<HabitData>? _subscription;
  bool _disposed = false;
  bool loading = true;
  String? error;
  String? reminderError;
  HabitData _data = const HabitData([], {});
  final Set<String> _busy = {};
  HabitStore({
    HabitRepository? repository,
    DateTime Function()? clock,
    this.reminders,
  }) : repository = repository ?? HabitDb(),
       clock = clock ?? DateTime.now {
    reminders?.claim(this);
  }
  List<Habit> get habits => List.unmodifiable(_data.habits);
  bool get pendingWrites => _data.pendingWrites;
  bool get fromCache => _data.fromCache;
  bool isBusy(String id) => _busy.contains(id);
  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static String key(DateTime d) => dateKey(d);
  HabitStatistics get _stats =>
      HabitStatistics(habits, _data.completions, clock());

  Future<void> load() async {
    await _subscription?.cancel();
    if (_disposed) return;
    loading = true;
    error = null;
    _notify();
    _subscription = repository.watch().listen(
      (data) {
        if (_disposed) return;
        _data = data;
        loading = false;
        error = null;
        _notify();
        refreshReminders();
      },
      onError: (Object e) {
        if (_disposed) return;
        loading = false;
        error =
            'Could not load or sync your habits. Check your connection and try again.';
        _notify();
      },
    );
  }

  Future<void> save({
    Habit? existing,
    required String name,
    required int colorIndex,
    required int days,
    required int? reminderMinutes,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 100 ||
        days < 1 ||
        days > 127 ||
        colorIndex < 0 ||
        colorIndex >= Habit.palette.length ||
        (reminderMinutes != null &&
            (reminderMinutes < 0 || reminderMinutes > 1439))) {
      throw ArgumentError('Invalid habit');
    }
    final now = clock();
    final habit = existing == null
        ? Habit(
            id: Habit.newId(),
            name: name.trim(),
            colorIndex: colorIndex,
            days: days,
            createdOn: key(now),
            reminderMinutes: reminderMinutes,
            schedules: {key(now): days},
          )
        : existing.edited(
            name: name.trim(),
            colorIndex: colorIndex,
            days: days,
            reminderMinutes: reminderMinutes,
            now: now,
          );
    await repository.save(habit, creating: existing == null);
  }

  Future<void> remove(Habit habit) =>
      _mutate(habit.id!, () => repository.remove(habit.id!));
  bool isDone(String id, DateTime day) =>
      _data.completions[id]?.contains(key(day)) ?? false;
  Future<void> toggle(Habit habit, DateTime day) async {
    if (!habit.isScheduled(day) || dayOnly(day).isAfter(dayOnly(clock()))) {
      return;
    }
    await _mutate(habit.id!, () async {
      final done = !isDone(habit.id!, day);
      await repository.setDone(habit.id!, key(day), done);
      // Keep rapid taps deterministic before the next repository snapshot.
      if (_disposed) return;
      final dates = _data.completions.putIfAbsent(habit.id!, () => {});
      if (done) {
        dates.add(key(day));
      } else {
        dates.remove(key(day));
      }
    });
  }

  Future<void> _mutate(String id, Future<void> Function() action) async {
    if (!_busy.add(id)) return;
    _notify();
    try {
      await action();
    } finally {
      _busy.remove(id);
      _notify();
    }
  }

  List<Habit> habitsFor(DateTime day) =>
      habits.where((h) => h.isScheduled(day)).toList();
  int streak(Habit habit) => _stats.streak(habit);
  int get bestStreak => _stats.bestStreak;
  List<DateTime> get weekDays => _stats.weekDays;
  int doneOn(DateTime day) => _stats.doneOn(day);
  double get weekCompletion => _stats.weekCompletion;
  void refreshDate() {
    _notify();
    refreshReminders();
  }

  void refreshReminders() {
    final service = reminders;
    if (service == null || _disposed) return;
    unawaited(
      service
          .sync(this, _data)
          .then((_) {
            if (reminderError != null) {
              reminderError = null;
              _notify();
            }
          })
          .catchError((Object _) {
            reminderError =
                'Reminders could not be scheduled. Check notification permissions and retry.';
            _notify();
          }),
    );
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
      /* Next owner reconciles reminders. */
    }
    await repository.dispose();
  }
}
