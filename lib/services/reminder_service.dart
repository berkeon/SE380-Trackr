// Built with AI help: phone reminders.
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/habit.dart';
import '../models/habit_data.dart';

/// The next time a reminder for [weekday] should ring. If today's time has
/// passed, or the habit is already done or skipped today, it is one week later.
tz.TZDateTime nextReminderDate(
  tz.TZDateTime now,
  int weekday,
  int minutes, {
  required bool doneToday,
}) {
  tz.TZDateTime inDays(int count) => tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day + count,
    minutes ~/ 60,
    minutes % 60,
  );
  final daysLeft = (weekday - now.weekday + 7) % 7;
  final next = inDays(daysLeft);
  final skip = !next.isAfter(now) || (daysLeft == 0 && doneToday);
  return skip ? inDays(daysLeft + 7) : next;
}

/// Schedules the phone's own notifications; no server is involved.
class ReminderService {
  static final instance = ReminderService._();
  ReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;

  /// The store whose reminders are on the phone. After the account changes, the
  /// old store is not the owner any more and cannot schedule anything.
  Object? _owner;
  void claim(Object owner) => _owner = owner;

  bool get _onAndroid => defaultTargetPlatform == TargetPlatform.android;
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Prepares the plugin once, on first use.
  Future<void> _initialize() => _initializing ??= _preparePlugin();
  Future<void> _preparePlugin() async {
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_trackr'),
      ),
    );
  }

  Future<bool> requestPermission() async {
    if (!_onAndroid) return false;
    await _initialize();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<void> resetAtStartup() {
    _owner = null;
    return _inOrder(_cancelAll);
  }

  Future<void> clear(Object owner) async {
    if (!identical(owner, _owner)) return;
    _owner = null;
    await _inOrder(_cancelAll);
  }

  Future<void> _cancelAll() async {
    if (!_onAndroid) return;
    await _initialize();
    await _plugin.cancelAll();
  }

  /// Deletes all scheduled reminders and creates them again from [data]. This
  /// is simpler and safer than finding out which ones changed.
  Future<void> sync(Object owner, HabitData data) => _inOrder(() async {
    if (!_onAndroid || !identical(owner, _owner)) return;
    await _cancelAll();
    if (data.habits.every((h) => h.reminderMinutes == null)) return;
    if (await _android?.areNotificationsEnabled() == false) {
      throw StateError('Notifications are disabled');
    }
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    final now = tz.TZDateTime.now(tz.local);

    var id = 0;
    for (final habit in data.habits) {
      final minutes = habit.reminderMinutes;
      if (minutes == null) continue;
      final today = dateKey(now);
      final doneToday =
          (data.completions[habit.id]?.contains(today) ?? false) ||
          (data.skips[habit.id]?.contains(today) ?? false);
      for (var weekday = 1; weekday <= 7; weekday++) {
        if (!hasWeekday(habit.days, weekday)) continue;
        if (!identical(owner, _owner)) return;
        await _scheduleWeekly(
          id++,
          habit.name,
          nextReminderDate(now, weekday, minutes, doneToday: doneToday),
        );
      }
    }
  });

  /// First at [first], then every week on the same day and time.
  Future<void> _scheduleWeekly(int id, String title, tz.TZDateTime first) =>
      _plugin.zonedSchedule(
        id,
        title,
        'Time for your habit',
        first,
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

  /// Runs the actions one after another, so that deleting and scheduling never
  /// mix even if the user taps quickly.
  Future<void> _last = Future.value();
  Future<void> _inOrder(Future<void> Function() action) {
    final result = _last.then((_) => action());
    _last = result.catchError((Object _) {});
    return result;
  }
}
