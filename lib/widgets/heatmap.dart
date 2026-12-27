import 'dart:math';
import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';

/// Number of heatmap shades: 0 = nothing done, 4 = everything done.
const heatmapLevels = 5;

/// Turns a completion ratio (0 to 1) into a shade. Any progress gets at least
/// shade 1, and only a fully completed day gets the darkest one. Null means
/// nothing was scheduled that day, which is not the same as doing nothing.
int? heatmapLevel(double? completion) {
  if (completion == null) return null;
  if (completion == 0) return 0;
  return 1 + (completion * (heatmapLevels - 2)).floor();
}

/// Mixes the "empty" gray with the theme color: a higher level, more color.
Color heatmapColor(ColorScheme scheme, int? level) {
  final empty = scheme.surfaceContainerHighest;
  if (level == null) return empty.withAlpha(90);
  return Color.lerp(empty, scheme.primary, level / (heatmapLevels - 1))!;
}

/// "Less ▢▢▢▢▢ More" explanation of the shades.
class HeatmapLegend extends StatelessWidget {
  const HeatmapLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('Less', style: style),
        const SizedBox(width: 6),
        for (var level = 0; level < heatmapLevels; level++)
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: heatmapColor(scheme, level),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        const SizedBox(width: 6),
        Text('More', style: style),
      ],
    );
  }
}

/// Small home-screen heatmap. Each column is a week (Monday on top) and the
/// last column is the current week.
class MiniHeatmap extends StatelessWidget {
  final HabitStore store;
  final VoidCallback onTap;
  const MiniHeatmap({super.key, required this.store, required this.onTap});

  static const _cell = 10.0;
  static const _gap = 3.0;
  static const _maxWeeks = 26;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: Semantics(
      button: true,
      label: 'Activity heatmap. Opens the calendar.',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Activity',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 20),
                ],
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) {
                  // Show as many weeks as fit on this screen.
                  final fitting = (box.maxWidth + _gap) ~/ (_cell + _gap);
                  return _weeks(context, min(_maxWeeks, fitting));
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _weeks(BuildContext context, int count) {
    final stats = store.stats;
    final scheme = Theme.of(context).colorScheme;
    final thisMonday = stats.weekDays.first;
    final firstMonday = addDays(thisMonday, -7 * (count - 1));

    Color colorOf(DateTime day) => day.isAfter(stats.today)
        ? Colors.transparent // Has not happened yet.
        : heatmapColor(scheme, heatmapLevel(stats.completionOn(day)));

    return Row(
      spacing: _gap,
      children: [
        for (var week = 0; week < count; week++)
          Column(
            spacing: _gap,
            children: [
              for (var day = 0; day < 7; day++)
                Container(
                  width: _cell,
                  height: _cell,
                  decoration: BoxDecoration(
                    color: colorOf(addDays(firstMonday, week * 7 + day)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
