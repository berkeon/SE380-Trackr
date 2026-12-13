import 'dart:async';
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../data/habit_repository.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';

class HabitDb implements HabitRepository {
  final String? databasePath;
  HabitDb({this.databasePath});
  Future<Database>? _opening;
  final _changes = StreamController<void>.broadcast();
  Future<Database> get _database =>
      _opening ??= _open().catchError((Object error, StackTrace stack) {
        _opening = null;
        Error.throwWithStackTrace(error, stack);
      });
  Future<void> _create(DatabaseExecutor db) async {
    await db.execute(
      'CREATE TABLE habits (id TEXT PRIMARY KEY, name TEXT NOT NULL, color INTEGER NOT NULL, days INTEGER NOT NULL, createdOn TEXT NOT NULL, reminderMinutes INTEGER, schedules TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE completions (habit_id TEXT NOT NULL, date TEXT NOT NULL, PRIMARY KEY (habit_id, date), FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE)',
    );
  }

  Future<Database> _open() async => openDatabase(
    databasePath ?? p.join(await getDatabasesPath(), 'habits.db'),
    version: 2,
    singleInstance: false,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, _) => _create(db),
    onUpgrade: (db, old, _) async {
      if (old < 2) {
        final habits = await db.query('habits');
        final done = await db.query('completions');
        await db.execute('DROP TABLE completions');
        await db.execute('DROP TABLE habits');
        await _create(db);
        for (final row in habits) {
          final dates =
              done
                  .where((c) => c['habit_id'] == row['id'])
                  .map((c) => c['date'] as String)
                  .toList()
                ..sort();
          // Version 1 had no creation date. Use earliest evidence, never invent history.
          final created = dates.isEmpty ? dateKey(DateTime.now()) : dates.first;
          await db.insert('habits', {
            ...row,
            'id': 'legacy-${row['id']}',
            'createdOn': created,
            'reminderMinutes': null,
            'schedules': jsonEncode({created: row['days']}),
          });
        }
        for (final row in done) {
          await db.insert('completions', {
            ...row,
            'habit_id': 'legacy-${row['habit_id']}',
          });
        }
      }
    },
  );
  Future<HabitData> read() async {
    final db = await _database;
    return db.transaction((txn) async {
      final rows = await txn.query('habits', orderBy: 'createdOn, id');
      final habits = rows
          .map(
            (r) => Habit.fromMap({
              ...r,
              'schedules': jsonDecode(r['schedules'] as String),
            }),
          )
          .toList();
      final done = <String, Set<String>>{};
      for (final r in await txn.query('completions')) {
        done
            .putIfAbsent(r['habit_id'] as String, () => {})
            .add(r['date'] as String);
      }
      return HabitData(habits, done);
    });
  }

  @override
  Stream<HabitData> watch() {
    late StreamController<HabitData> output;
    StreamSubscription<void>? subscription;
    var canceled = false;
    Future<void> pending = Future.value();
    void refresh() {
      pending = pending.then((_) async {
        try {
          final data = await read();
          if (!canceled) output.add(data);
        } catch (error, stack) {
          if (!canceled) output.addError(error, stack);
        }
      });
    }

    output = StreamController<HabitData>(
      onListen: () {
        subscription = _changes.stream.listen((_) => refresh());
        refresh();
      },
      onCancel: () async {
        canceled = true;
        await subscription?.cancel();
        await pending;
      },
    );
    return output.stream;
  }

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
  Future<void> setDone(String id, String date, bool done) async {
    final db = await _database;
    if (done) {
      await db.insert('completions', {
        'habit_id': id,
        'date': date,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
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
