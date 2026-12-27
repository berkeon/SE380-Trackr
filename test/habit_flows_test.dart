import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/habit_repository.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/habit_data.dart';
import 'package:habit_tracker/screens/add_habit_screen.dart';
import 'package:habit_tracker/screens/home_screen.dart';
import 'package:habit_tracker/state/habit_store.dart';

class MemoryRepository implements HabitRepository {
  HabitData data;
  MemoryRepository(HabitData initial)
    : data = HabitData(List.of(initial.habits), {
        for (final entry in initial.completions.entries)
          entry.key: Set.of(entry.value),
      }, skips: {});
  final updates = StreamController<HabitData>.broadcast();
  final closed = Completer<void>();
  Completer<void>? gate;
  int saves = 0;
  int toggles = 0;
  @override
  Stream<HabitData> watch() => Stream.multi((controller) {
    controller.add(data);
    final sub = updates.stream.listen(
      controller.add,
      onError: controller.addError,
    );
    controller.onCancel = sub.cancel;
  });
  @override
  Future<void> save(Habit habit, {required bool creating}) async {
    saves++;
    await gate?.future;
    data = HabitData([
      ...data.habits.where((h) => h.id != habit.id),
      habit,
    ], data.completions, skips: data.skips);
    updates.add(data);
  }

  @override
  Future<void> setDone(String id, String date, bool done) async {
    toggles++;
    await gate?.future;
    final dates = data.completions.putIfAbsent(id, () => {});
    if (done) {
      dates.add(date);
    } else {
      dates.remove(date);
    }
    updates.add(data);
  }

  @override
  Future<void> setSkipped(String id, String date, bool skipped) async {
    final dates = data.skips.putIfAbsent(id, () => {});
    skipped ? dates.add(date) : dates.remove(date);
    updates.add(data);
  }

  @override
  Future<void> remove(String id) async {
    data = HabitData(
      data.habits.where((h) => h.id != id).toList(),
      data.completions..remove(id),
      skips: data.skips..remove(id),
    );
    updates.add(data);
  }

  @override
  Future<void> dispose() async {
    await updates.close();
    closed.complete();
  }
}

void main() {
  const h = Habit(
    id: 'one',
    name: 'Read',
    colorIndex: 0,
    days: 127,
    createdOn: '2026-12-01',
    schedules: {'2026-12-01': 127},
  );
  late MemoryRepository repo;
  late HabitStore store;
  setUp(() async {
    repo = MemoryRepository(
      const HabitData(
        [h],
        {
          'one': {'2026-12-12'},
        },
      ),
    );
    store = HabitStore(repository: repo, clock: () => DateTime(2026, 12, 13));
    await store.load();
    await Future<void>.delayed(Duration.zero);
  });
  tearDown(() async {
    store.dispose();
    await repo.closed.future;
  });
  test('rapid taps execute one in-flight mutation then support undo', () async {
    repo.gate = Completer<void>();
    final first = store.toggle(h, DateTime(2026, 12, 13));
    await store.toggle(h, DateTime(2026, 12, 13));
    expect(repo.toggles, 1);
    repo.gate!.complete();
    await first;
    expect(store.isDone('one', DateTime(2026, 12, 13)), isTrue);
    await store.toggle(h, DateTime(2026, 12, 13));
    expect(store.isDone('one', DateTime(2026, 12, 13)), isFalse);
  });
  test('done and skipped replace each other and a skip can be undone', () async {
    final today = DateTime(2026, 12, 13);
    await store.toggle(h, today);
    await store.toggleSkip(h, today);
    expect(store.isSkipped('one', today), isTrue);
    expect(store.isDone('one', today), isFalse);
    await store.toggle(h, today);
    expect(store.isDone('one', today), isTrue);
    expect(store.isSkipped('one', today), isFalse);
    await store.toggleSkip(h, today);
    await store.toggleSkip(h, today);
    expect(store.isSkipped('one', today), isFalse);
    // Coming days cannot be skipped.
    await store.toggleSkip(h, DateTime(2026, 12, 14));
    expect(store.isSkipped('one', DateTime(2026, 12, 14)), isFalse);
  });
  testWidgets('skipping from the menu keeps the streak and the card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => HomeScreen(store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 done today'), findsOneWidget);
    await tester.tap(find.byTooltip('Habit options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip today'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 0 done today'), findsOneWidget);
    expect(find.text('Streak: 1 days · Skipped today'), findsOneWidget);
  });
  test('loading error exits spinner and retry receives data', () async {
    repo.updates.addError(StateError('Database unavailable'));
    await Future<void>.delayed(Duration.zero);
    expect(store.loading, isFalse);
    expect(store.error, isNotNull);
    await store.load();
    await Future<void>.delayed(Duration.zero);
    expect(store.error, isNull);
    expect(store.habits.single.name, 'Read');
  });
  test('invalid input is rejected before persistence', () async {
    await expectLater(
      store.save(name: ' ', colorIndex: 0, days: 127, reminderMinutes: null),
      throwsArgumentError,
    );
    await expectLater(
      store.save(name: 'Read', colorIndex: 0, days: 0, reminderMinutes: null),
      throwsArgumentError,
    );
    expect(repo.saves, 0);
  });
  testWidgets('editor validates empty name and blocks duplicate submission', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: AddHabitScreen(store: store)));
    await tester.tap(find.text('Save habit'));
    await tester.pump();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(repo.saves, 0);
    await tester.enterText(find.byType(TextFormField), 'Walk');
    repo.gate = Completer<void>();
    await tester.ensureVisible(find.text('Save habit'));
    await tester.tap(find.text('Save habit'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.text('Saving…')));
    expect(repo.saves, 1);
    repo.gate!.complete();
    await tester.pumpAndSettle();
    expect(repo.data.habits.any((h) => h.name == 'Walk'), isTrue);
  });
  testWidgets(
    'edit form loads current values and retains identity and history',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AddHabitScreen(store: store, habit: h),
        ),
      );
      expect(find.text('Edit habit'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), 'Read books');
      await tester.ensureVisible(find.text('Save habit'));
      await tester.tap(find.text('Save habit'));
      await tester.pumpAndSettle();
      expect(repo.data.habits.single.id, 'one');
      expect(repo.data.habits.single.name, 'Read books');
      expect(repo.data.completions['one'], {'2026-12-12'});
    },
  );
  testWidgets('all habits exposes an unscheduled habit for editing', (
    tester,
  ) async {
    repo.data = const HabitData([
      Habit(
        id: 'weekday',
        name: 'Weekday only',
        colorIndex: 1,
        days: 31,
        createdOn: '2026-12-01',
        schedules: {'2026-12-01': 31},
      ),
    ], {});
    await tester.runAsync(() async {
      repo.updates.add(repo.data);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: store,
          builder: (_, _) => HomeScreen(store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(store.habits.single.name, 'Weekday only');
    expect(find.text('Weekday only'), findsNothing);
    await tester.tap(find.text('All habits'));
    await tester.pumpAndSettle();
    expect(find.text('Weekday only'), findsOneWidget);
    await tester.tap(find.text('Weekday only'));
    await tester.pumpAndSettle();
    expect(find.text('Edit habit'), findsOneWidget);
  });
}
