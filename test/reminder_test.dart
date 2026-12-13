import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/services/reminder_service.dart';
import 'package:timezone/data/latest_all.dart' as data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(data.initializeTimeZones);
  test('today reminder must be ahead and unfinished', () {
    final now = tz.TZDateTime(
      tz.getLocation('Europe/Istanbul'),
      2026,
      12,
      13,
      8,
    );
    expect(nextReminderDate(now, 7, 540, doneToday: false).day, 13);
    expect(nextReminderDate(now, 7, 540, doneToday: true).day, 20);
    expect(nextReminderDate(now, 7, 420, doneToday: false).day, 20);
  });
  test('today completion does not skip another weekday', () {
    final now = tz.TZDateTime(
      tz.getLocation('Europe/Istanbul'),
      2026,
      12,
      13,
      8,
    );
    final next = nextReminderDate(now, 1, 540, doneToday: true);
    expect(next.day, 14);
    expect(next.weekday, 1);
  });
  test('local reminder hour survives daylight saving change', () {
    final now = tz.TZDateTime(tz.getLocation('Europe/Berlin'), 2026, 3, 28, 9);
    final next = nextReminderDate(now, 7, 540, doneToday: false);
    expect(next.day, 29);
    expect(next.hour, 9);
    expect(next.difference(now).inHours, 23);
  });
}
