import 'dart:math';
import 'package:flutter/material.dart';
import '../state/habit_store.dart';

/// Second tab: best streak, this week's percentage, a bar chart and streaks.
/// The numbers come from HabitStatistics; this file only draws them.
class StatsScreen extends StatelessWidget {
  final HabitStore store;
  const StatsScreen({super.key, required this.store});

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final stats = store.stats;
    final counts = stats.weekDays.map(stats.doneOn).toList();
    final highest = counts.fold(1, max); // At least 1: we divide by it.
    final percent = (stats.weekCompletion * 100).round();

    return Scaffold(
      appBar: AppBar(title: const Text('This week')),
      body: store.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Best streak',
                        value: '${stats.bestStreak} days',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(label: 'Completion', value: '$percent%'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const Text('Habits done per day'),
                const SizedBox(height: 12),
                SizedBox(
                  height: 170,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: _DayBar(
                            letter: _dayLetters[i],
                            count: counts[i],
                            highest: highest,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Streaks'),
                const SizedBox(height: 8),
                if (store.habits.isEmpty) const Text('No habits yet.'),
                for (final habit in store.habits)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 8,
                      backgroundColor: habit.color,
                    ),
                    title: Text(habit.name),
                    trailing: Text('${stats.streak(habit)} days'),
                  ),
              ],
            ),
    );
  }
}

/// One day of the chart. The best day is 100 pixels high.
class _DayBar extends StatelessWidget {
  final String letter;
  final int count;
  final int highest;
  const _DayBar({
    required this.letter,
    required this.count,
    required this.highest,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text('$count'),
          const SizedBox(height: 4),
          Container(
            height: count == 0 ? 4 : 100 * count / highest,
            decoration: BoxDecoration(
              color: count == 0
                  ? scheme.surfaceContainerHighest
                  : scheme.primary,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 4),
          Text(letter),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  const _StatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.headlineSmall),
        ],
      ),
    ),
  );
}
