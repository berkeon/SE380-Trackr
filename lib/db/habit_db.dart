import 'dart:async';
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../data/habit_repository.dart';
import '../data/demo_data.dart';
import '../data/presentation_cleanup.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';

/// Stores the habits on the phone with SQLite.
class HabitDb implements HabitRepository {
  final String? databasePath; // Only tests choose their own path.
  final String databaseName;
  final bool seedDemoData;
  HabitDb({
    this.databasePath,
    this.databaseName = 'habits.db',
    this.seedDemoData = false,
  });

  Future<Database>? _opening;
  final _changes = StreamController<void>.broadcast();

  /// Opens the database on first use. If that fails, the next use tries again.
  Future<Database> get _database =>
      _opening ??= _open().catchError((Object error, StackTrace stack) {
        _opening = null;
        Error.throwWithStackTrace(error, stack);
      });

  /// Opens the local database and checks its version.
  Future<Database> _open() async {
    final db = await openDatabase(
      databasePath ?? p.join(await getDatabasesPath(), databaseName),
      version: 3,
      singleInstance: false,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) => _createTables(db),
      // Built with AI help: upgrades older database versions.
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
    try {
      if (seedDemoData) {
        await _addDemoData(db);
        await _preparePresentation(db);
      }
      return db;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  /// Adds demo habits once without changing existing habits.
  Future<void> _addDemoData(Database db) => db.transaction((txn) async {
    await txn.execute(
      'CREATE TABLE IF NOT EXISTS app_metadata (key TEXT PRIMARY KEY)',
    );
    final loaded = await txn.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['demo-v1'],
    );
    if (loaded.isNotEmpty) return;
    final demo = createDemoData(DateTime.now());
    for (final habit in demo.habits) {
      final existing = await txn.query(
        'habits',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [habit.id],
      );
      if (existing.isNotEmpty) continue;
      await txn.insert('habits', {
        ...habit.toMap(),
        'schedules': jsonEncode(habit.schedules),
      });
      for (final date in demo.completions[habit.id] ?? <String>{}) {
        await txn.insert('completions', {
          'habit_id': habit.id,
          'date': date,
          'skipped': 0,
        });
      }
      for (final date in demo.skips[habit.id] ?? <String>{}) {
        await txn.insert('completions', {
          'habit_id': habit.id,
          'date': date,
          'skipped': 1,
        });
      }
    }
    await txn.insert('app_metadata', {'key': 'demo-v1'});
  });

  /// Removes duplicate samples and extends their streak history once.
  Future<void> _preparePresentation(Database db) => db.transaction((txn) async {
    final done = await txn.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['presentation-local-v2'],
    );
    if (done.isNotEmpty) return;
    final habits = [
      for (final row in await txn.query('habits'))
        Habit.fromMap({
          ...row,
          'schedules': jsonDecode(row['schedules'] as String),
        }),
    ];
    final removed = presentationDuplicates(habits).map((h) => h.id).toSet();
    for (final id in removed) {
      await txn.delete('habits', where: 'id = ?', whereArgs: [id]);
    }
    final now = DateTime.now();
    for (final habit in habits.where((h) => !removed.contains(h.id))) {
      for (final date in presentationCompletionDates(habit, now)) {
        await txn.insert('completions', {
          'habit_id': habit.id,
          'date': date,
          'skipped': 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    await txn.insert('app_metadata', {'key': 'presentation-local-v2'});
  });

  /// Checks whether the account presentation cleanup already ran.
  Future<bool> presentationAccountReady() async {
    final db = await _database;
    final rows = await db.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['presentation-account-v2'],
    );
    return rows.isNotEmpty;
  }

  /// Remembers a successful cleanup so later edits stay untouched.
  Future<void> finishPresentationAccount() async {
    final db = await _database;
    await db.insert('app_metadata', {
      'key': 'presentation-account-v2',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Creates the habit and daily history tables.
  Future<void> _createTables(Database db) async {
    await db.execute(
      'CREATE TABLE habits (id TEXT PRIMARY KEY, name TEXT NOT NULL, color INTEGER NOT NULL, days INTEGER NOT NULL, createdOn TEXT NOT NULL, reminderMinutes INTEGER, schedules TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE completions (habit_id TEXT NOT NULL, date TEXT NOT NULL, skipped INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (habit_id, date), FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE)',
    );
  }

  /// Built with AI help: moves old data to the new tables.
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

  /// Reads habits and daily history together.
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

  /// Sends data again after each local change.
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

  /// Adds a habit or updates its saved values.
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

  /// Deletes a habit and its daily history.
  @override
  Future<void> remove(String id) async {
    final db = await _database;
    await db.delete('habits', where: 'id = ?', whereArgs: [id]);
    _changes.add(null);
  }

  /// Saves or removes a completion mark.
  @override
  Future<void> setDone(String id, String date, bool done) =>
      _setDay(id, date, on: done, skipped: 0);

  /// Saves or removes a skipped day.
  @override
  Future<void> setSkipped(String id, String date, bool skipped) =>
      _setDay(id, date, on: skipped, skipped: 1);

  /// Writes or removes the state of one day.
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

  /// Closes the database and change stream.
  @override
  Future<void> dispose() async {
    await _changes.close();
    if (_opening != null) await (await _opening!).close();
  }
}
