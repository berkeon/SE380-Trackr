import '../models/habit.dart';
import '../models/habit_data.dart';

/// Defines the storage actions used by the app.
abstract class HabitRepository {
  /// Sends the data now and after changes.
  Stream<HabitData> watch();
  /// Adds or updates a habit.
  Future<void> save(Habit habit, {required bool creating});
  /// Deletes a habit and its history.
  Future<void> remove(String id);
  /// Changes completion for one day.
  Future<void> setDone(String id, String date, bool done);
  /// Changes the skip for one day.
  Future<void> setSkipped(String id, String date, bool skipped);
  /// Releases storage resources.
  Future<void> dispose();
}
