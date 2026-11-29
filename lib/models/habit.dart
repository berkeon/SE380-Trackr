import 'package:flutter/material.dart';

class Habit {
  /// Colors a habit can use. The database stores the index, not the color.
  static const palette = <Color>[
    Colors.teal,
    Colors.indigo,
    Colors.orange,
    Colors.pink,
    Colors.green,
  ];

  final int? id;
  final String name;
  final int colorIndex;

  /// Bitmask of weekdays: bit 0 = Monday ... bit 6 = Sunday.
  final int days;

  const Habit({
    this.id,
    required this.name,
    required this.colorIndex,
    required this.days,
  });

  Color get color => palette[colorIndex % palette.length];

  bool isScheduled(DateTime d) => days & (1 << (d.weekday - 1)) != 0;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'color': colorIndex,
        'days': days,
      };

  factory Habit.fromMap(Map<String, Object?> m) => Habit(
        id: m['id'] as int,
        name: m['name'] as String,
        colorIndex: m['color'] as int,
        days: m['days'] as int,
      );
}
