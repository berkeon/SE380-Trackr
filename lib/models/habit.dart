import 'dart:math';
import 'package:flutter/material.dart';

/// 13 December 2026 -> "2026-12-13". Days are stored in this form.
String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The same day without its clock time.
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Moves by calendar days, so month ends and clock changes are handled.
DateTime addDays(DateTime d, int count) =>
    DateTime(d.year, d.month, d.day + count);

/// The repeat days of a habit are kept in one number, one bit per weekday:
/// Monday = 1, Tuesday = 2, Wednesday = 4 ... Sunday = 64. All days = 127.
const everyDay = 127;

/// Is [weekday] (1 = Monday ... 7 = Sunday) switched on in [days]?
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

  /// Start date -> repeat days from that date on. Thanks to this, changing the
  /// repeat days today does not change the statistics of earlier days.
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

  /// Random 32-character id, so two devices never create the same one.
  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Color get color => palette[colorIndex % palette.length];

  /// The repeat days that were valid on [date]: the latest schedule that had
  /// already started.
  int daysOn(DateTime date) {
    final key = dateKey(date);
    final started = schedules.keys.where((d) => d.compareTo(key) <= 0).toList()
      ..sort();
    return started.isEmpty ? days : schedules[started.last]!;
  }

  bool isScheduled(DateTime date) {
    final existed =
        createdOn == null || dateKey(date).compareTo(createdOn!) >= 0;
    return existed && hasWeekday(daysOn(date), date.weekday);
  }

  /// A copy with the new values. New repeat days are valid from today on.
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
    schedules: {...schedules, if (days != this.days) dateKey(now): days},
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color': colorIndex,
    'days': days,
    'createdOn': createdOn,
    'reminderMinutes': reminderMinutes,
    'schedules': schedules,
  };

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
