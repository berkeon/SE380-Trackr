import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/services/habit_statistics.dart';

void main() {
  Habit habit({
    int days = 127,
    String created = '2026-12-01',
    Map<String, int>? schedules,
  }) => Habit(
    id: 'test',
    name: 'Read',
    colorIndex: 0,
    days: days,
    createdOn: created,
    schedules: schedules ?? {created: days},
  );
  HabitStatistics stats(Habit h, List<String> dates, DateTime now) =>
      HabitStatistics([h], {'test': dates.toSet()}, now);
  test('empty history has no streak and zero completion', () {
    final s = stats(habit(), [], DateTime(2026, 12, 13));
    expect(s.streak(habit()), 0);
    expect(s.bestStreak, 0);
    expect(s.weekCompletion, 0);
  });
  test('unfinished today does not break yesterday streak', () {
    final h = habit();
    final s = stats(h, [
      '2026-12-10',
      '2026-12-11',
      '2026-12-12',
    ], DateTime(2026, 12, 13));
    expect(s.streak(h), 3);
    expect(s.longest(h), 3);
  });
  test('missed yesterday breaks current streak but preserves record', () {
    final h = habit();
    final s = stats(h, [
      '2026-12-08',
      '2026-12-09',
      '2026-12-10',
      '2026-12-13',
    ], DateTime(2026, 12, 13));
    expect(s.streak(h), 1);
    expect(s.bestStreak, 3);
  });
  test('weekends do not break weekday-only streak', () {
    final h = habit(days: 31);
    final s = stats(h, [
      '2026-12-10',
      '2026-12-11',
      '2026-12-14',
    ], DateTime(2026, 12, 14));
    expect(s.streak(h), 3);
  });
  test('missed scheduled day breaks weekly streak, not unscheduled days', () {
    final h = habit(days: 1);
    final s = stats(h, ['2026-12-07'], DateTime(2026, 12, 15));
    expect(s.streak(h), 0);
    expect(s.longest(h), 1);
  });
  test('creation on Friday does not count earlier days as missed', () {
    final h = habit(created: '2026-12-11');
    final s = stats(h, ['2026-12-11'], DateTime(2026, 12, 11));
    expect(s.weekCompletion, 1);
    expect(h.isScheduled(DateTime(2026, 12, 10)), isFalse);
  });
  test('future dates do not affect statistics', () {
    final h = habit();
    final s = stats(h, ['2026-12-13', '2026-12-14'], DateTime(2026, 12, 13));
    expect(s.longest(h), 1);
    expect(s.weekCompletion, closeTo(1 / 7, 0.0001));
  });
  test('streaks longer than 400 days are preserved', () {
    final start = DateTime(2024, 1, 1);
    final h = habit(created: dateKey(start));
    final dates = List.generate(
      500,
      (i) => dateKey(DateTime(start.year, start.month, start.day + i)),
    );
    final s = stats(
      h,
      dates,
      DateTime(start.year, start.month, start.day + 499),
    );
    expect(s.streak(h), 500);
    expect(s.longest(h), 500);
  });
  test('leap day and year boundaries use calendar days', () {
    final h = habit(created: '2023-12-01');
    expect(
      stats(h, ['2023-12-31', '2024-01-01'], DateTime(2024, 1, 1)).streak(h),
      2,
    );
    expect(
      stats(h, [
        '2024-02-28',
        '2024-02-29',
        '2024-03-01',
      ], DateTime(2024, 3, 1)).streak(h),
      3,
    );
  });
  test('schedule edits retain past days and completions', () {
    final original = habit();
    final edited = original.edited(
      name: 'Read more',
      colorIndex: 1,
      days: 1,
      reminderMinutes: 540,
      now: DateTime(2026, 12, 13),
    );
    expect(edited.isScheduled(DateTime(2026, 12, 12)), isTrue);
    expect(edited.isScheduled(DateTime(2026, 12, 13)), isFalse);
    expect(edited.isScheduled(DateTime(2026, 12, 14)), isTrue);
    final s = stats(edited, [
      '2026-12-11',
      '2026-12-12',
    ], DateTime(2026, 12, 13));
    expect(s.streak(edited), 2);
    expect(edited.id, original.id);
  });
  test('week starts on Monday across year boundary', () {
    final s = stats(habit(), [], DateTime(2027, 1, 1));
    expect(dateKey(s.weekDays.first), '2026-12-28');
    expect(dateKey(s.weekDays.last), '2027-01-03');
  });
  test('a skipped day does not break the streak or lower the percentage', () {
    final h = habit();
    final s = HabitStatistics(
      [h],
      {
        'test': {'2026-12-10', '2026-12-11', '2026-12-13'},
      },
      DateTime(2026, 12, 13),
      skips: {
        'test': {'2026-12-12'},
      },
    );
    expect(s.streak(h), 3);
    expect(s.longest(h), 3);
    expect(s.completionOn(DateTime(2026, 12, 12)), isNull);
    expect(s.weekCompletion, 3 / 6); // Monday to Sunday without Saturday.
    expect(s.scheduledOn(DateTime(2026, 12, 12)), [h]); // Still listed.
  });
}
