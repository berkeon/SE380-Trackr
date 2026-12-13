import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/habit_data.dart';
import '../models/habit.dart';

tz.TZDateTime nextReminderDate(
  tz.TZDateTime now,
  int weekday,
  int minutes, {
  required bool doneToday,
}) {
  var offset = (weekday - now.weekday + 7) % 7;
  var next = tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day + offset,
    minutes ~/ 60,
    minutes % 60,
  );
  if (!next.isAfter(now) || (offset == 0 && doneToday)) {
    offset += 7;
    next = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + offset,
      minutes ~/ 60,
      minutes % 60,
    );
  }
  return next;
}

class ReminderService {
  static final instance = ReminderService._();
  ReminderService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;
  Future<void> _tail = Future.value();
  Object? _owner;

  Future<void> initialize() => _initializing ??= _initialize();
  Future<void> _initialize() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_trackr'),
      ),
    );
  }

  Future<bool> requestPermission() async {
    await initialize();
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission() ??
        false;
  }

  void claim(Object owner) {
    _owner = owner;
  }

  Future<void> resetAtStartup() {
    _owner = null;
    return _serial(() async {
      if (defaultTargetPlatform != TargetPlatform.android) return;
      await initialize();
      await _plugin.cancelAll();
    });
  }

  Future<void> clear(Object owner) {
    if (!identical(_owner, owner)) return Future.value();
    _owner = null;
    return _serial(() async {
      await initialize();
      await _plugin.cancelAll();
    });
  }

  Future<void> sync(Object owner, HabitData data) => _serial(() async {
    if (!identical(owner, _owner) ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    await initialize();
    await _plugin.cancelAll();
    if (!data.habits.any((h) => h.reminderMinutes != null)) return;
    final enabled = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.areNotificationsEnabled();
    if (enabled == false) throw StateError('Notifications are disabled');
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    var id = 0;
    final now = tz.TZDateTime.now(tz.local);
    for (final habit in data.habits) {
      final minutes = habit.reminderMinutes;
      if (minutes == null) continue;
      for (var weekday = 1; weekday <= 7; weekday++) {
        if (habit.days & (1 << (weekday - 1)) == 0) continue;
        final doneToday =
            data.completions[habit.id]?.contains(dateKey(now)) ?? false;
        final next = nextReminderDate(
          now,
          weekday,
          minutes,
          doneToday: doneToday,
        );
        if (!identical(owner, _owner)) return;
        await _plugin.zonedSchedule(
          id++,
          habit.name,
          'Time for your habit',
          next,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'habit_reminders',
              'Habit reminders',
              channelDescription: 'Your scheduled habit reminders',
              importance: Importance.high,
              priority: Priority.high,
              visibility: NotificationVisibility.private,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  });
  Future<void> _serial(Future<void> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.catchError((Object _) {});
    return result;
  }
}
