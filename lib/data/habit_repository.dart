import '../models/habit.dart';
import '../models/habit_data.dart';

abstract class HabitRepository {
  Stream<HabitData> watch();
  Future<void> save(Habit habit, {required bool creating});
  Future<void> remove(String id);
  Future<void> setDone(String id, String date, bool done);
  Future<void> dispose();
}
