import 'dart:async';
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../data/habit_repository.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';

/// Stores the habits on the phone with SQLite.
class HabitDb implements HabitRepository {
  final String? databasePath; // Only tests choose their own path.
  HabitDb({this.databasePath});

  Future<Database>? _opening;
  final _changes = StreamController<void>.broadcast();

  /// Opens the database on first use. If that fails, the next use tries again.
  Future<Database> get _database =>
      _opening ??= _open().catchError((Object error, StackTrace stack) {
        _opening = null;
        Error.throwWithStackTrace(error, stack);
      });

  Future<Database> _open() async => openDatabase(
    databasePath ?? p.join(await getDatabasesPath(), 'habits.db'),
    version: 3,
    singleInstance: false,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, _) => _createTables(db),
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) {
        await _upgradeFromVersion1(db); // Creates the newest tables.
      } else {
        await db.execute(
          'ALTER TABLE completions ADD COLUMN skipped INTEGER NOT NULL DEFAULT 0',
        );
      }
    },
  );

  /// One row per habit, and one row per habit per day that was done
  /// (skipped = 0) or skipped (skipped = 1). Deleting a habit also deletes its
  /// days (ON DELETE CASCADE).
  Future<void> _createTables(Database db) async {
    await db.execute(
      'CREATE TABLE habits (id TEXT PRIMARY KEY, name TEXT NOT NULL, color INTEGER NOT NULL, days INTEGER NOT NULL, createdOn TEXT NOT NULL, reminderMinutes INTEGER, schedules TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE completions (habit_id TEXT NOT NULL, date TEXT NOT NULL, skipped INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (habit_id, date), FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE)',
    );
  }

  /// The first version of the app had number ids and no creation date. This
  /// reads the old rows, creates the new tables and writes the rows back.
  Future<void> _upgradeFromVersion1(Database db) async {
    final habits = await db.query('habits');
    final completions = await db.query('completions');
    await db.execute('DROP TABLE completions');
    await db.execute('DROP TABLE habits');
    await _createTables(db);
    for (final row in habits) {
      final dates = [
        for (final c in completions)
          if (c['habit_id'] == row['id']) c['date'] as String,
      ]..sort();
      // The best guess for the creation date is the first completed day.
      final created = dates.isEmpty ? dateKey(DateTime.now()) : dates.first;
      await db.insert('habits', {
        ...row,
        'id': 'legacy-${row['id']}',
        'createdOn': created,
        'reminderMinutes': null,
        'schedules': jsonEncode({created: row['days']}),
      });
    }
    for (final row in completions) {
      await db.insert('completions', {
        ...row,
        'habit_id': 'legacy-${row['habit_id']}',
      });
    }
  }

  /// Reads both tables in one transaction, so they always match each other.
  Future<HabitData> read() async {
    final db = await _database;
    return db.transaction((txn) async {
      final habits = [
        for (final row in await txn.query('habits', orderBy: 'createdOn, id'))
          Habit.fromMap({
            ...row,
            'schedules': jsonDecode(row['schedules'] as String),
          }),
      ];
      final completions = <String, Set<String>>{};
      final skips = <String, Set<String>>{};
      for (final row in await txn.query('completions')) {
        final days = row['skipped'] == 1 ? skips : completions;
        final id = row['habit_id'] as String;
        days.putIfAbsent(id, () => {}).add(row['date'] as String);
      }
      return HabitData(habits, completions, skips: skips);
    });
  }

  /// SQLite does not tell us about changes. So every write below adds an event
  /// to [_changes], and each event makes us read the data again.
  @override
  Stream<HabitData> watch() => Stream.multi((output) {
    Future<void> send() async {
      try {
        output.add(await read());
      } catch (error, stack) {
        output.addError(error, stack);
      }
    }

    final changes = _changes.stream.listen((_) => send());
    output.onCancel = changes.cancel;
    send();
  });

  @override
  Future<void> save(Habit habit, {required bool creating}) async {
    final db = await _database;
    final row = {...habit.toMap(), 'schedules': jsonEncode(habit.schedules)};
    if (creating) {
      await db.insert('habits', row);
    } else {
      final count = await db.update(
        'habits',
        row,
        where: 'id = ?',
        whereArgs: [habit.id],
      );
      if (count == 0) throw StateError('Habit no longer exists');
    }
    _changes.add(null);
  }

  @override
  Future<void> remove(String id) async {
    final db = await _database;
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
    _changes.add(null);
  }

  @override
  Future<void> setDone(String id, String date, bool done) =>
      _setDay(id, date, on: done, skipped: 0);

  @override
  Future<void> setSkipped(String id, String date, bool skipped) =>
      _setDay(id, date, on: skipped, skipped: 1);

  /// Writes the row of that day, or deletes it when [on] is false. A day has
  /// only one row, so done replaces skipped and the other way round.
  Future<void> _setDay(
    String id,
    String date, {
    required bool on,
    required int skipped,
  }) async {
    final db = await _database;
    if (on) {
      await db.insert('completions', {
        'habit_id': id,
        'date': date,
        'skipped': skipped,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete(
        'completions',
        where: 'habit_id = ? AND date = ?',
        whereArgs: [id, date],
      );
    }
    _changes.add(null);
  }

  @override
  Future<void> dispose() async {
    await _changes.close();
    if (_opening != null) await (await _opening!).close();
  }
}
