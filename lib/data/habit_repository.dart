import '../models/habit.dart';
import '../models/habit_data.dart';

/// What the app needs from a storage. HabitDb (SQLite, on the phone) and
/// CloudHabitRepository (Firestore, with an account) both implement it, so the
/// rest of the app does not know which one it is using.
abstract class HabitRepository {
  /// Delivers the data now and again after every change.
  Stream<HabitData> watch();
  Future<void> save(Habit habit, {required bool creating});
  Future<void> remove(String id);
  Future<void> setDone(String id, String date, bool done);
  Future<void> setSkipped(String id, String date, bool skipped);
  Future<void> dispose();
}
