import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/demo_habit_repository.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/habit_data.dart';
import 'habit_flows_test.dart' show MemoryRepository;

void main() {
  test(
    'account and sample histories merge and changes use the right storage',
    () async {
      const real = Habit(
        id: 'real',
        name: 'My habit',
        colorIndex: 0,
        days: 127,
      );
      const sample = Habit(
        id: 'sample',
        name: 'Sample habit',
        colorIndex: 1,
        days: 127,
      );
      final account = MemoryRepository(
        const HabitData(
          [real],
          {
            'real': {'2026-12-27'},
          },
        ),
      );
      final demo = MemoryRepository(
        const HabitData(
          [sample],
          {
            'sample': {'2026-12-26'},
          },
        ),
      );
      final repository = DemoHabitRepository(account: account, demo: demo);
      final events = StreamController<HabitData>.broadcast();
      HabitData? latest;
      final subscription = repository.watch().listen((data) {
        latest = data;
        events.add(data);
      });
      try {
        await events.stream.firstWhere((data) => data.habits.length == 2);
        expect(latest!.completions['real'], {'2026-12-27'});
        expect(latest!.completions['sample'], {'2026-12-26'});
        // The store may change its copy without mutating either source.
        latest!.completions['sample']!.clear();
        expect(demo.data.completions['sample'], {'2026-12-26'});
        await repository.setDone('sample', '2026-12-28', true);
        expect(demo.toggles, 1);
        expect(account.toggles, 0);
        await repository.setSkipped('sample', '2026-12-25', true);
        expect(demo.data.skips['sample'], {'2026-12-25'});
        await repository.save(sample, creating: false);
        expect(demo.saves, 1);
        await repository.setDone('real', '2026-12-28', true);
        expect(account.toggles, 1);
        const added = Habit(
          id: 'added',
          name: 'New habit',
          colorIndex: 0,
          days: 127,
        );
        await repository.save(added, creating: true);
        expect(account.data.habits.any((h) => h.id == 'added'), isTrue);
        await repository.remove('sample');
        expect(demo.data.habits, isEmpty);
        expect(account.data.habits.any((h) => h.id == 'real'), isTrue);
      } finally {
        await subscription.cancel();
        await events.close();
        await repository.dispose();
      }
    },
  );

  test('account records win when ids overlap', () async {
    const real = Habit(
      id: 'same',
      name: 'Account habit',
      colorIndex: 0,
      days: 127,
    );
    const sample = Habit(
      id: 'same',
      name: 'Sample habit',
      colorIndex: 1,
      days: 127,
    );
    final account = MemoryRepository(const HabitData([real], {}));
    final demo = MemoryRepository(const HabitData([sample], {}));
    final repository = DemoHabitRepository(account: account, demo: demo);
    try {
      final data = await repository.watch().firstWhere(
        (data) => data.habits.any((h) => h.name == 'Account habit'),
      );
      expect(data.habits, hasLength(1));
      await repository.setDone('same', '2026-12-28', true);
      expect(account.toggles, 1);
      expect(demo.toggles, 0);
    } finally {
      await repository.dispose();
    }
  });
}
