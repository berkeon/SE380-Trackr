import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/demo_data.dart';
import 'package:habit_tracker/db/habit_db.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/services/habit_statistics.dart';
import 'package:habit_tracker/widgets/heatmap.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('demo history has varied levels and valid past dates', () {
    final today = DateTime(2026, 12, 28);
    final data = createDemoData(today);
    final stats = HabitStatistics(
      data.habits,
      data.completions,
      today,
      skips: data.skips,
    );
    final levels = <int?>{};
    expect(data.habits, hasLength(5));
    for (var offset = 0; offset <= 181; offset++) {
      final day = addDays(today, -offset);
      levels.add(heatmapLevel(stats.completionOn(day)));
    }
    expect(levels, containsAll([0, 1, 2, 3, 4]));
    for (final habit in data.habits) {
      expect(habit.reminderMinutes, isNull);
      for (final date in {
        ...?data.completions[habit.id],
        ...?data.skips[habit.id],
      }) {
        final day = DateTime.parse(date);
        expect(day.isAfter(today), isFalse);
        expect(habit.isScheduled(day), isTrue);
        expect(
          (data.completions[habit.id]?.contains(date) ?? false) &&
              (data.skips[habit.id]?.contains(date) ?? false),
          isFalse,
        );
      }
    }
  });

  test(
    'demo seed keeps existing data and does not reload deleted samples',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final directory = await Directory.systemTemp.createTemp('trackr-demo-');
      final path = '${directory.path}/habits.db';
      var db = HabitDb(databasePath: path);
      try {
        const own = Habit(
          id: 'my-habit',
          name: 'My habit',
          colorIndex: 0,
          days: everyDay,
          createdOn: '2026-01-01',
        );
        await db.save(own, creating: true);
        await db.setDone('my-habit', '2026-12-01', true);
        await db.dispose();
        db = HabitDb(databasePath: path, seedDemoData: true);
        final data = await db.read();
        expect(data.habits, hasLength(6));
        expect(data.completions['my-habit'], contains('2026-12-01'));
        expect(
          data.habits.singleWhere((h) => h.id == 'my-habit').name,
          'My habit',
        );
        await db.remove('trackr-demo-v1-0');
        await db.dispose();
        db = HabitDb(databasePath: path, seedDemoData: true);
        final reopened = await db.read();
        expect(reopened.habits, hasLength(5));
        expect(reopened.habits.any((h) => h.id == 'trackr-demo-v1-0'), isFalse);
        expect(reopened.completions['my-habit'], contains('2026-12-01'));
      } finally {
        await db.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
}
