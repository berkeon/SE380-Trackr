import 'habit.dart';

/// Everything a repository delivers at once.
class HabitData {
  final List<Habit> habits;

  /// Habit id -> the days ("2026-12-13") on which it was done.
  final Map<String, Set<String>> completions;

  /// Habit id -> the days the user skipped. A day is never in both maps.
  final Map<String, Set<String>> skips;

  /// Cloud only: are there changes that did not reach the server yet?
  final bool pendingWrites;

  /// Cloud only: does the data come from the phone instead of the server?
  final bool fromCache;

  const HabitData(
    this.habits,
    this.completions, {
    this.skips = const {},
    this.pendingWrites = false,
    this.fromCache = false,
  });
}
