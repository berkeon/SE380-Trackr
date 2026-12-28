import 'dart:math';
import 'package:flutter/material.dart';

/// Converts a date to YYYY-MM-DD text.
String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Removes the time from a date.
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Moves a date by calendar days.
DateTime addDays(DateTime d, int count) =>
    DateTime(d.year, d.month, d.day + count);

/// Built with AI help: stores seven weekdays in one number.
const everyDay = 127;

/// Built with AI help: checks a weekday bit.
bool hasWeekday(int days, int weekday) => days & (1 << (weekday - 1)) != 0;

class Habit {
  static const palette = <Color>[
    Colors.teal,
    Colors.indigo,
    Colors.orange,
    Colors.pink,
    Colors.green,
  ];
  final String? id;
  final String name;
  final int colorIndex;
  final int days;
  final String? createdOn;
  final int? reminderMinutes; // Minutes after midnight, null = no reminder.

  /// Built with AI help: keeps past weekday schedules.
  final Map<String, int> schedules;

  const Habit({
    this.id,
    required this.name,
    required this.colorIndex,
    required this.days,
    this.createdOn,
    this.reminderMinutes,
    this.schedules = const {},
  });

  /// Creates a random habit id.
  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  /// Gets the habit color from the palette.
  Color get color => palette[colorIndex % palette.length];

  /// Built with AI help: finds the schedule used on this date.
  int daysOn(DateTime date) {
    final key = dateKey(date);
    final started = schedules.keys.where((d) => d.compareTo(key) <= 0).toList()
      ..sort();
    return started.isEmpty ? days : schedules[started.last]!;
  }

  /// Built with AI help: checks creation date and schedule history.
  bool isScheduled(DateTime date) {
    final existed =
        createdOn == null || dateKey(date).compareTo(createdOn!) >= 0;
    return existed && hasWeekday(daysOn(date), date.weekday);
  }

  /// Copies new values and keeps the same id.
  Habit edited({
    required String name,
    required int colorIndex,
    required int days,
    required int? reminderMinutes,
    required DateTime now,
  }) => Habit(
    id: id,
    name: name,
    colorIndex: colorIndex,
    days: days,
    createdOn: createdOn,
    reminderMinutes: reminderMinutes,
    // Built with AI help: keeps earlier schedules when weekdays change.
    schedules: {...schedules, if (days != this.days) dateKey(now): days},
  );

  /// Converts a habit to values for storage.
  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color': colorIndex,
    'days': days,
    'createdOn': createdOn,
    'reminderMinutes': reminderMinutes,
    'schedules': schedules,
  };

  /// Creates a habit from stored values.
  factory Habit.fromMap(Map<String, dynamic> map) => Habit(
    id: map['id'].toString(),
    name: map['name'] as String,
    colorIndex: map['color'] as int,
    days: map['days'] as int,
    createdOn: map['createdOn'] as String?,
    reminderMinutes: map['reminderMinutes'] as int?,
    schedules: Map<String, int>.from(map['schedules'] as Map? ?? {}),
  );
}
