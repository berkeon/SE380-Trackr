import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/db/habit_db.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory temporary;
  late HabitDb repository;
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    temporary = await Directory.systemTemp.createTemp('trackr-test-');
    repository = HabitDb(databasePath: '${temporary.path}/habits.db');
  });
  tearDown(() async {
    await repository.dispose();
    await temporary.delete(recursive: true);
  });

  test(
    'v1 migration preserves all habits, completions and cascade deletes',
    () async {
      final legacy = await openDatabase(
        '${temporary.path}/habits.db',
        version: 1,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE habits (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, color INTEGER NOT NULL, days INTEGER NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE completions (habit_id INTEGER NOT NULL, date TEXT NOT NULL, PRIMARY KEY (habit_id, date), FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE)',
          );
          await db.insert('habits', {
            'id': 1,
            'name': 'Read',
            'color': 2,
            'days': 31,
          });
          await db.insert('habits', {
            'id': 2,
            'name': 'Water',
            'color': 0,
            'days': 127,
          });
          await db.insert('completions', {'habit_id': 1, 'date': '2026-12-10'});
          await db.insert('completions', {'habit_id': 1, 'date': '2026-12-11'});
        },
      );
      await legacy.close();
      final data = await repository.read();
      expect(data.habits.length, 2);
      final h = data.habits.firstWhere((h) => h.id == 'legacy-1');
      expect(h.name, 'Read');
      expect(h.createdOn, '2026-12-10');
      expect(data.completions[h.id], {'2026-12-10', '2026-12-11'});
      await repository.remove(h.id!);
      expect((await repository.read()).completions, isEmpty);
      expect((await repository.read()).habits.single.name, 'Water');
    },
  );
  test(
    'editing and reopening preserves identity and completed history',
    () async {
      final h = Habit(
        id: Habit.newId(),
        name: 'Read',
        colorIndex: 0,
        days: 127,
        createdOn: '2026-12-01',
        schedules: const {'2026-12-01': 127},
      );
      await repository.save(h, creating: true);
      await repository.setDone(h.id!, '2026-12-10', true);
      await repository.setDone(h.id!, '2026-12-10', true);
      await repository.save(
        h.edited(
          name: 'Read books',
          colorIndex: 3,
          days: 31,
          reminderMinutes: 600,
          now: DateTime(2026, 12, 13),
        ),
        creating: false,
      );
      await repository.dispose();
      repository = HabitDb(databasePath: '${temporary.path}/habits.db');
      final data = await repository.read();
      expect(data.habits.single.id, h.id);
      expect(data.habits.single.name, 'Read books');
      expect(data.habits.single.reminderMinutes, 600);
      expect(data.completions[h.id], {'2026-12-10'});
      await repository.setDone(h.id!, '2026-12-10', false);
      expect((await repository.read()).completions, isEmpty);
    },
  );
  test(
    'watch can be canceled after its first snapshot before reopening',
    () async {
      final data = await repository.watch().first;
      expect(data.habits, isEmpty);
      await repository.dispose();
      repository = HabitDb(databasePath: '${temporary.path}/habits.db');
      expect((await repository.read()).habits, isEmpty);
    },
  );
  test('a skipped day is saved, and done replaces it', () async {
    const h = Habit(
      id: 'one',
      name: 'Read',
      colorIndex: 0,
      days: 127,
      createdOn: '2026-12-01',
      schedules: {'2026-12-01': 127},
    );
    await repository.save(h, creating: true);
    await repository.setSkipped('one', '2026-12-10', true);
    var data = await repository.read();
    expect(data.skips['one'], {'2026-12-10'});
    expect(data.completions, isEmpty);
    await repository.setDone('one', '2026-12-10', true);
    data = await repository.read();
    expect(data.completions['one'], {'2026-12-10'});
    expect(data.skips, isEmpty);
  });
  test('v2 database keeps its history and can store skips', () async {
    final old = await openDatabase(
      '${temporary.path}/habits.db',
      version: 2,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE habits (id TEXT PRIMARY KEY, name TEXT NOT NULL, color INTEGER NOT NULL, days INTEGER NOT NULL, createdOn TEXT NOT NULL, reminderMinutes INTEGER, schedules TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE completions (habit_id TEXT NOT NULL, date TEXT NOT NULL, PRIMARY KEY (habit_id, date), FOREIGN KEY (habit_id) REFERENCES habits(id) ON DELETE CASCADE)',
        );
        await db.insert('habits', {
          'id': 'one',
          'name': 'Read',
          'color': 0,
          'days': 127,
          'createdOn': '2026-12-01',
          'schedules': '{"2026-12-01":127}',
        });
        await db.insert('completions', {
          'habit_id': 'one',
          'date': '2026-12-10',
        });
      },
    );
    await old.close();
    await repository.setSkipped('one', '2026-12-11', true);
    final data = await repository.read();
    expect(data.completions['one'], {'2026-12-10'});
    expect(data.skips['one'], {'2026-12-11'});
  });
}
