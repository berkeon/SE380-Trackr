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

  /// Checks if the habit was completed on this day.
  bool isDone(Habit h, DateTime day) =>
      completions[h.id]?.contains(dateKey(day)) ?? false;

  /// Checks if the user skipped this day.
  bool isSkipped(Habit h, DateTime day) =>
      skips[h.id]?.contains(dateKey(day)) ?? false;

  /// Counts planned days that were not skipped.
  bool counts(Habit h, DateTime day) =>
      h.isScheduled(day) && !isSkipped(h, day);

  /// Returns habits planned for this day.
  List<Habit> scheduledOn(DateTime day) =>
      habits.where((h) => h.isScheduled(day)).toList();

  /// Counts the habits included in daily progress.
  int countedOn(DateTime day) => habits.where((h) => counts(h, day)).length;

  /// Counts completed habits planned for this day.
  int doneOn(DateTime day) =>
      scheduledOn(day).where((h) => isDone(h, day)).length;

  /// Returns daily progress, or null when nothing counts.
  double? completionOn(DateTime day) {
    final total = countedOn(day);
    return total == 0 ? null : doneOn(day) / total;
  }

  // ---- This week ----

  /// Returns Monday to Sunday of this week.
  List<DateTime> get weekDays {
    final monday = addDays(today, 1 - today.weekday);
    return List.generate(7, (i) => addDays(monday, i));
  }

  /// Divides completed by counted habits from Monday to today.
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

  /// Finds the first completion on or before today.
  DateTime? _firstDone(Habit h) {
    final dates = [
      for (final date in completions[h.id] ?? <String>{})
        if (date.compareTo(dateKey(today)) <= 0) date,
    ]..sort();
    return dates.isEmpty ? null : DateTime.parse(dates.first);
  }

  /// Counts the current streak; unfinished today does not break it.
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

  /// Finds the longest streak in the habit history.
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

  /// Returns the highest streak across all habits.
  int get bestStreak => habits.map(longest).fold(0, max);

  // ---- Calendar ----

  /// Finds the earliest habit or completion date.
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
