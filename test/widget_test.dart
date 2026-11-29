import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/models/habit.dart';

void main() {
  test('Habit schedule uses a weekday bitmask', () {
    const h = Habit(name: 'Read', colorIndex: 0, days: 0x1F); // Mon-Fri
    expect(h.isScheduled(DateTime(2026, 11, 30)), isTrue); // Monday
    expect(h.isScheduled(DateTime(2026, 11, 29)), isFalse); // Sunday
  });
}
