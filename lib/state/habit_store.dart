import 'package:flutter/foundation.dart';

import '../db/habit_db.dart';
import '../models/habit.dart';

class HabitStore extends ChangeNotifier {
  final HabitDb _db = HabitDb.instance;

  List<Habit> habits = [];
  Map<int, Set<String>> _done = {};
  bool loading = true;

  static DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    habits = await _db.getHabits();
    _done = await _db.getCompletions();
    loading = false;
    notifyListeners();
  }

  Future<void> add(String name, int colorIndex, int days) async {
    await _db.insertHabit(
      Habit(name: name, colorIndex: colorIndex, days: days),
    );
    await load();
  }

  Future<void> remove(Habit h) async {
    await _db.deleteHabit(h.id!);
    await load();
  }

  bool isDone(int habitId, DateTime d) =>
      _done[habitId]?.contains(key(d)) ?? false;

  Future<void> toggle(Habit h, DateTime d) async {
    final nowDone = !isDone(h.id!, d);
    await _db.setDone(h.id!, key(d), nowDone);
    final set = _done.putIfAbsent(h.id!, () => <String>{});
    if (nowDone) {
      set.add(key(d));
    } else {
      set.remove(key(d));
    }
    notifyListeners();
  }

  List<Habit> habitsFor(DateTime d) =>
      habits.where((h) => h.isScheduled(d)).toList();

  /// Consecutive scheduled days completed, counting back from today.
  /// Today not being done yet does not break the streak.
  int streak(Habit h) {
    final today = dayOnly(DateTime.now());
    var count = 0;
    for (var i = 0; i < 400; i++) {
      final d = DateTime(today.year, today.month, today.day - i);
      if (!h.isScheduled(d)) continue;
      if (isDone(h.id!, d)) {
        count++;
      } else if (i == 0) {
        continue;
      } else {
        break;
      }
    }
    return count;
  }

  int get bestStreak {
    var best = 0;
    for (final h in habits) {
      final s = streak(h);
      if (s > best) best = s;
    }
    return best;
  }

  /// Monday to Sunday of the current week.
  List<DateTime> get weekDays {
    final today = dayOnly(DateTime.now());
    final monday =
        DateTime(today.year, today.month, today.day - (today.weekday - 1));
    return List.generate(
      7,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );
  }

  int doneOn(DateTime d) =>
      habits.where((h) => h.isScheduled(d) && isDone(h.id!, d)).length;

  /// Share of scheduled habit slots completed so far this week (0..1).
  double get weekCompletion {
    final today = dayOnly(DateTime.now());
    var scheduled = 0;
    var done = 0;
    for (final d in weekDays) {
      if (d.isAfter(today)) continue;
      for (final h in habitsFor(d)) {
        scheduled++;
        if (isDone(h.id!, d)) done++;
      }
    }
    return scheduled == 0 ? 0 : done / scheduled;
  }
}
