import 'dart:math';
import '../models/habit.dart';

/// All calculations of the app. It does not touch the screen or the database;
/// "today" is given from outside, so tests can use any date.
class HabitStatistics {
  final List<Habit> habits;
  final Map<String, Set<String>> completions;
  final Map<String, Set<String>> skips;
  final DateTime today;
  HabitStatistics(
    this.habits,
    this.completions,
    DateTime now, {
    this.skips = const {},
  }) : today = dayOnly(now);

  // ---- One day ----

  bool isDone(Habit h, DateTime day) =>
      completions[h.id]?.contains(dateKey(day)) ?? false;

  bool isSkipped(Habit h, DateTime day) =>
      skips[h.id]?.contains(dateKey(day)) ?? false;

  /// Does this day count for the habit? A skipped day is like a free day: it
  /// does not break the streak and does not lower any percentage.
  bool counts(Habit h, DateTime day) =>
      h.isScheduled(day) && !isSkipped(h, day);

  /// The habits to show on that day, with the skipped ones.
  List<Habit> scheduledOn(DateTime day) =>
      habits.where((h) => h.isScheduled(day)).toList();

  int countedOn(DateTime day) => habits.where((h) => counts(h, day)).length;

  int doneOn(DateTime day) =>
      scheduledOn(day).where((h) => isDone(h, day)).length;

  /// Share of that day's habits that were done, from 0 to 1. Null when no
  /// habit counts on that day.
  double? completionOn(DateTime day) {
    final total = countedOn(day);
    return total == 0 ? null : doneOn(day) / total;
  }

  // ---- This week ----

  /// Monday to Sunday of the current week.
  List<DateTime> get weekDays {
    final monday = addDays(today, 1 - today.weekday);
    return List.generate(7, (i) => addDays(monday, i));
  }

  /// Done / counted from Monday until today. Coming days do not count.
  double get weekCompletion {
    var total = 0;
    var done = 0;
    for (final day in weekDays.where((d) => !d.isAfter(today))) {
      total += countedOn(day);
      done += doneOn(day);
    }
    return total == 0 ? 0 : done / total;
  }

  // ---- Streaks ----

  /// The first day this habit was done, or null if it was never done.
  DateTime? _firstDone(Habit h) {
    final dates = [
      for (final date in completions[h.id] ?? <String>{})
        if (date.compareTo(dateKey(today)) <= 0) date,
    ]..sort();
    return dates.isEmpty ? null : DateTime.parse(dates.first);
  }

  /// Current streak: walks back from today and stops at the first missed day.
  int streak(Habit h) {
    final first = _firstDone(h);
    if (first == null) return 0;
    var count = 0;
    for (var day = today; !day.isBefore(first); day = addDays(day, -1)) {
      if (!counts(h, day)) continue; // Free and skipped days break nothing.
      if (isDone(h, day)) {
        count++;
      } else if (day != today) {
        break; // Today is not over yet, so only earlier days break it.
      }
    }
    return count;
  }

  /// Longest streak: walks forward and starts again from 0 at a missed day.
  int longest(Habit h) {
    final first = _firstDone(h);
    if (first == null) return 0;
    var best = 0;
    var run = 0;
    for (var day = first; !day.isAfter(today); day = addDays(day, 1)) {
      if (!counts(h, day)) continue;
      run = isDone(h, day) ? run + 1 : 0;
      best = max(best, run);
    }
    return best;
  }

  int get bestStreak => habits.map(longest).fold(0, max);

  // ---- Calendar ----

  /// Earliest day with a habit or a completion; today when there is no data.
  DateTime get firstDay {
    final dates = [
      dateKey(today),
      for (final h in habits) ...[
        h.createdOn ?? dateKey(today),
        ...?completions[h.id],
      ],
    ]..sort();
    return DateTime.parse(dates.first);
  }
}
