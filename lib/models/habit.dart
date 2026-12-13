import 'dart:math';
import 'package:flutter/material.dart';

String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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
  final int? reminderMinutes;
  // Effective dates prevent schedule edits from rewriting earlier statistics.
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

  static String newId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Color get color => palette[colorIndex % palette.length];
  int daysOn(DateTime date) {
    final key = dateKey(date);
    final dates = schedules.keys.where((d) => d.compareTo(key) <= 0).toList()
      ..sort();
    return dates.isEmpty ? days : schedules[dates.last]!;
  }

  bool isScheduled(DateTime date) =>
      (createdOn == null || dateKey(date).compareTo(createdOn!) >= 0) &&
      daysOn(date) & (1 << (date.weekday - 1)) != 0;
  Habit edited({
    required String name,
    required int colorIndex,
    required int days,
    required int? reminderMinutes,
    required DateTime now,
  }) {
    final history = Map<String, int>.from(schedules);
    if (days != this.days) history[dateKey(now)] = days;
    return Habit(
      id: id,
      name: name,
      colorIndex: colorIndex,
      days: days,
      createdOn: createdOn,
      reminderMinutes: reminderMinutes,
      schedules: history,
    );
  }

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
