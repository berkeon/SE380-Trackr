import '../models/habit.dart';
import '../models/habit_data.dart';

/// Creates six months of sample history for the presentation.
HabitData createDemoData(DateTime now) {
  final today = dayOnly(now);
  final start = addDays(today, -181);
  final created = dateKey(start);
  const names = [
    'Drink water',
    'Read for 20 minutes',
    'Walk for 30 minutes',
    'Practice coding',
    'Stretch for 10 minutes',
  ];
  const schedules = [everyDay, everyDay, 21, 31, everyDay];
  final habits = [
    for (var i = 0; i < names.length; i++)
      Habit(
        id: 'trackr-demo-v1-$i',
        name: names[i],
        colorIndex: i,
        days: schedules[i],
        createdOn: created,
        schedules: {created: schedules[i]},
      ),
  ];
  final completions = <String, Set<String>>{};
  final skips = <String, Set<String>>{};
  for (var offset = 0; offset <= 181; offset++) {
    final day = addDays(start, offset);
    // Mix empty, light and dark days, with more progress in recent months.
    final target = offset >= 126 ? 5 : 3;
    final doneCount = (offset * 7 + offset ~/ 7) % (target + 1);
    for (var i = 0; i < habits.length; i++) {
      final habit = habits[i];
      if (!habit.isScheduled(day)) continue;
      final rank = (i + offset ~/ 7) % habits.length;
      if (rank < doneCount || (i == 0 && offset >= 172 && offset < 181)) {
        completions.putIfAbsent(habit.id!, () => {}).add(dateKey(day));
      } else if (offset % 23 == 0 && i == 4) {
        skips.putIfAbsent(habit.id!, () => {}).add(dateKey(day));
      }
    }
  }
  return HabitData(habits, completions, skips: skips);
}
