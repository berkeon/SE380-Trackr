import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/habit.dart';

class HabitDb {
  HabitDb._();
  static final HabitDb instance = HabitDb._();

  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'habits.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE habits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color INTEGER NOT NULL,
            days INTEGER NOT NULL
          )''');
        await db.execute('''
          CREATE TABLE completions (
            habit_id INTEGER NOT NULL,
            date TEXT NOT NULL,
            PRIMARY KEY (habit_id, date),
            FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE
          )''');
      },
    );
  }

  Future<List<Habit>> getHabits() async {
    final db = await _database;
    final rows = await db.query('habits', orderBy: 'id');
    return rows.map(Habit.fromMap).toList();
  }

  Future<void> insertHabit(Habit h) async {
    final db = await _database;
    await db.insert('habits', h.toMap()..remove('id'));
  }

  Future<void> deleteHabit(int id) async {
    final db = await _database;
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  /// habit id -> set of completed dates ("yyyy-MM-dd")
  Future<Map<int, Set<String>>> getCompletions() async {
    final db = await _database;
    final rows = await db.query('completions');
    final result = <int, Set<String>>{};
    for (final r in rows) {
      result
          .putIfAbsent(r['habit_id'] as int, () => <String>{})
          .add(r['date'] as String);
    }
    return result;
  }

  Future<void> setDone(int habitId, String date, bool done) async {
    final db = await _database;
    if (done) {
      await db.insert(
        'completions',
        {'habit_id': habitId, 'date': date},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'completions',
        where: 'habit_id = ? AND date = ?',
        whereArgs: [habitId, date],
      );
    }
  }
}
