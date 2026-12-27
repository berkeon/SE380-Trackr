import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/habit_repository.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/habit_data.dart';
import 'package:habit_tracker/screens/heatmap_screen.dart';
import 'package:habit_tracker/screens/home_screen.dart';
import 'package:habit_tracker/services/habit_statistics.dart';
import 'package:habit_tracker/state/habit_store.dart';
import 'package:habit_tracker/widgets/heatmap.dart';

class FixedRepository implements HabitRepository {
  final HabitData data;
  FixedRepository(this.data);
  @override
  Stream<HabitData> watch() => Stream.value(data);
  @override
  Future<void> save(Habit habit, {required bool creating}) async {}
  @override
  Future<void> remove(String id) async {}
  @override
  Future<void> setDone(String id, String date, bool done) async {}
  @override
  Future<void> setSkipped(String id, String date, bool skipped) async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  Habit habit(String id, String name, {int days = 127}) => Habit(
    id: id,
    name: name,
    colorIndex: 0,
    days: days,
    createdOn: '2026-11-20',
    schedules: {'2026-11-20': days},
  );
  final read = habit('read', 'Read');
  final gym = habit('gym', 'Gym', days: 31); // Mon-Fri
  final data = HabitData(
    [read, gym],
    {
      'read': {'2026-11-30', '2026-12-10', '2026-12-11', '2026-12-12'},
      'gym': {'2026-12-10'},
    },
  );
  final now = DateTime(2026, 12, 13); // Sunday

  test('completion is the share of scheduled habits done', () {
    final s = HabitStatistics(data.habits, data.completions, now);
    expect(s.completionOn(DateTime(2026, 12, 9)), 0);
    expect(s.completionOn(DateTime(2026, 12, 10)), 1);
    expect(s.completionOn(DateTime(2026, 12, 11)), 0.5);
    // Gym is not scheduled on Saturday, so Read alone completes the day.
    expect(s.completionOn(DateTime(2026, 12, 12)), 1);
    // Before the habits existed there was nothing to do.
    expect(s.completionOn(DateTime(2026, 11, 19)), isNull);
  });
  test('first day covers creation dates, older completions and no data', () {
    expect(
      HabitStatistics(data.habits, data.completions, now).firstDay,
      DateTime(2026, 11, 20),
    );
    expect(
      HabitStatistics([read], {
        'read': {'2026-10-05'},
      }, now).firstDay,
      DateTime(2026, 10, 5),
    );
    expect(HabitStatistics([], {}, now).firstDay, now);
  });
  test('any progress is visible and only a full day gets the top shade', () {
    expect(heatmapLevel(null), isNull);
    expect(heatmapLevel(0), 0);
    expect(heatmapLevel(0.01), 1);
    expect(heatmapLevel(0.5), 2);
    expect(heatmapLevel(0.99), 3);
    expect(heatmapLevel(1), 4);
  });

  testWidgets('home heatmap opens the calendar and days show their habits', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = HabitStore(
      repository: FixedRepository(data),
      clock: () => now,
    );
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => HomeScreen(store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MiniHeatmap));
    await tester.pumpAndSettle();
    expect(find.byType(HeatmapScreen), findsOneWidget);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('0 of 1 done'), findsOneWidget); // Today is selected.

    await tester.tap(find.text('11'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Not done'), findsOneWidget);

    // Future days cannot be selected.
    await tester.tap(find.text('20'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 done'), findsOneWidget);
  });
  testWidgets('a past day can be marked and unmarked in the calendar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = HabitStore(
      repository: FixedRepository(
        HabitData(
          [read, gym],
          {
            'read': {'2026-12-10', '2026-12-12'},
          },
        ),
      ),
      clock: () => now,
    );
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(MaterialApp(home: HeatmapScreen(store: store)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('11'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 done'), findsOneWidget);
    expect(store.stats.streak(read), 1); // The missed 11th breaks it.

    await tester.tap(find.byIcon(Icons.radio_button_unchecked).first);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(store.isDone('read', DateTime(2026, 12, 11)), isTrue);
    expect(store.isDone('read', now), isFalse); // Only that day changed.
    expect(store.stats.streak(read), 3); // The streak is repaired.

    await tester.tap(find.byIcon(Icons.check_circle));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 done'), findsOneWidget);
    expect(store.stats.streak(read), 1);
  });
  testWidgets('months stop at the first habit and at the current month', (
    tester,
  ) async {
    final store = HabitStore(
      repository: FixedRepository(data),
      clock: () => now,
    );
    addTearDown(store.dispose);
    await store.load();
    await tester.pumpWidget(MaterialApp(home: HeatmapScreen(store: store)));
    await tester.pumpAndSettle();
    IconButton button(IconData icon) =>
        tester.widget(find.widgetWithIcon(IconButton, icon));
    expect(button(Icons.chevron_right).onPressed, isNull);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(button(Icons.chevron_left).onPressed, isNull);
    expect(button(Icons.chevron_right).onPressed, isNotNull);
  });
}
