import 'habit.dart';

class HabitData {
  final List<Habit> habits;
  final Map<String, Set<String>> completions;
  final bool pendingWrites;
  final bool fromCache;
  const HabitData(
    this.habits,
    this.completions, {
    this.pendingWrites = false,
    this.fromCache = false,
  });
}
