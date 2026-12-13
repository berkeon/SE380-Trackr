import '../models/habit.dart';

/// Pure calculations with an explicit clock, shared by UI and tests.
class HabitStatistics {
  final List<Habit> habits;
  final Map<String, Set<String>> completions;
  final DateTime today;
  HabitStatistics(this.habits, this.completions, DateTime now)
    : today = DateTime(now.year, now.month, now.day);
  bool isDone(Habit h, DateTime day) =>
      completions[h.id]?.contains(dateKey(day)) ?? false;
  List<DateTime> get weekDays {
    final monday = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    return List.generate(
      7,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );
  }

  DateTime? _first(Habit h) {
    final dates =
        (completions[h.id] ?? {})
            .where((d) => d.compareTo(dateKey(today)) <= 0)
            .toList()
          ..sort();
    return dates.isEmpty ? null : DateTime.parse(dates.first);
  }

  int streak(Habit h) {
    final first = _first(h);
    if (first == null) return 0;
    var count = 0;
    for (
      var d = today;
      !d.isBefore(first);
      d = DateTime(d.year, d.month, d.day - 1)
    ) {
      if (!h.isScheduled(d)) continue;
      if (isDone(h, d)) {
        count++;
      } else if (d == today) {
        continue;
      } else {
        break;
      }
    }
    return count;
  }

  int longest(Habit h) {
    final first = _first(h);
    if (first == null) return 0;
    var best = 0;
    var run = 0;
    for (
      var d = first;
      !d.isAfter(today);
      d = DateTime(d.year, d.month, d.day + 1)
    ) {
      if (!h.isScheduled(d)) continue;
      run = isDone(h, d) ? run + 1 : 0;
      if (run > best) best = run;
    }
    return best;
  }

  int get bestStreak => habits.fold(0, (best, h) {
    final value = longest(h);
    return value > best ? value : best;
  });
  int doneOn(DateTime day) =>
      habits.where((h) => h.isScheduled(day) && isDone(h, day)).length;
  double get weekCompletion {
    var total = 0;
    var done = 0;
    for (final day in weekDays.where((d) => !d.isAfter(today))) {
      for (final h in habits.where((h) => h.isScheduled(day))) {
        total++;
        if (isDone(h, day)) done++;
      }
    }
    return total == 0 ? 0 : done / total;
  }
}
