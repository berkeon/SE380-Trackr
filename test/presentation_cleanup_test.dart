import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/demo_data.dart';
import 'package:habit_tracker/data/presentation_cleanup.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/services/habit_statistics.dart';

void main() {
  test('keeps the old demos and recognizes the specific water alias', () {
    final samples = createDemoData(DateTime(2026, 12, 28));
    final duplicates = presentationDuplicates([
      const Habit(
        id: 'water',
        name: 'Drink 2.5L Water Daily',
        colorIndex: 0,
        days: 127,
      ),
      const Habit(
        id: 'read',
        name: ' READ for 20 minutes ',
        colorIndex: 0,
        days: 127,
      ),
      const Habit(
        id: 'walk',
        name: 'Walk for 30 minutes',
        colorIndex: 0,
        days: 127,
      ),
      const Habit(
        id: 'unique',
        name: 'Attend se380 course',
        colorIndex: 0,
        days: 127,
      ),
      ...samples.habits,
    ]);
    expect(duplicates.map((h) => h.id).toSet(), {'water', 'read', 'walk'});
    expect(presentationHabitKey('Water plants'), isNot('drink water'));
  });

  test('other duplicates keep the oldest date with a stable id tie-break', () {
    const habits = [
      Habit(
        id: 'new',
        name: 'Tidy up your room',
        colorIndex: 0,
        days: 127,
        createdOn: '2026-12-27',
      ),
      Habit(
        id: 'old',
        name: 'Tidy up your room',
        colorIndex: 0,
        days: 127,
        createdOn: '2026-12-01',
      ),
      Habit(id: 'b', name: 'Exercise', colorIndex: 0, days: 127),
      Habit(id: 'a', name: 'Exercise', colorIndex: 0, days: 127),
    ];
    expect(presentationDuplicates(habits).map((h) => h.id).toSet(), {
      'new',
      'b',
    });
  });

  test('history raises streaks using scheduled past days only', () {
    final today = DateTime(2026, 12, 28);
    final data = createDemoData(today);
    final completions = <String, Set<String>>{};
    for (final habit in data.habits) {
      completions[habit.id!] = presentationCompletionDates(
        habit,
        today,
      ).toSet();
      for (final key in completions[habit.id]!) {
        final day = DateTime.parse(key);
        expect(day.isAfter(today), isFalse);
        expect(habit.isScheduled(day), isTrue);
      }
    }
    final stats = HabitStatistics(data.habits, completions, today);
    expect(stats.streak(data.habits[0]), 28);
    expect(stats.streak(data.habits[1]), 21);
    expect(stats.streak(data.habits[2]), 15);
    expect(stats.streak(data.habits[3]), 20);
    expect(stats.streak(data.habits[4]), 14);
    const recent = Habit(
      id: 'recent',
      name: 'Attend course',
      colorIndex: 0,
      days: 127,
      createdOn: '2026-12-26',
    );
    expect(presentationCompletionDates(recent, today), hasLength(3));
  });
}
