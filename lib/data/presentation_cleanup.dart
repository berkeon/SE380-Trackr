import '../models/habit.dart';

/// Groups matching names and the two water habit names used in the demo.
String presentationHabitKey(String name) {
  final key = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  if (key == 'drink water' || key == 'drink 2 5l water daily') {
    return 'drink water';
  }
  return key;
}

/// Keeps demo records first, then the oldest record with the same name.
List<Habit> presentationDuplicates(List<Habit> habits) {
  final ordered = List<Habit>.of(habits)
    ..sort((a, b) {
      final aDemo = a.id?.startsWith('trackr-demo-v1-') ?? false;
      final bDemo = b.id?.startsWith('trackr-demo-v1-') ?? false;
      if (aDemo != bDemo) return aDemo ? -1 : 1;
      final date = (a.createdOn ?? '9999').compareTo(b.createdOn ?? '9999');
      return date != 0 ? date : (a.id ?? '').compareTo(b.id ?? '');
    });
  final seen = <String>{};
  return [
    for (final habit in ordered)
      if (!seen.add(presentationHabitKey(habit.name))) habit,
  ];
}

/// Adds longer streaks using actual planned dates, not a displayed number.
Iterable<String> presentationCompletionDates(Habit habit, DateTime now) sync* {
  const demoWindows = [28, 21, 35, 28, 14];
  final index = int.tryParse(habit.id?.split('-').last ?? '');
  final isDemo = habit.id?.startsWith('trackr-demo-v1-') ?? false;
  final window = isDemo && index != null && index < demoWindows.length
      ? demoWindows[index]
      : 21;
  final today = dayOnly(now);
  for (var offset = window - 1; offset >= 0; offset--) {
    final day = addDays(today, -offset);
    if (habit.isScheduled(day)) yield dateKey(day);
  }
}
