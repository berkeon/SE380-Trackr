import 'package:flutter/material.dart';

import '../state/habit_store.dart';

class StatsScreen extends StatelessWidget {
  final HabitStore store;
  const StatsScreen({super.key, required this.store});

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final week = store.weekDays;
    final counts = week.map(store.doneOn).toList();
    final maxCount = counts.fold<int>(1, (m, c) => c > m ? c : m);
    final percent = (store.weekCompletion * 100).round();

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
                        value: '${store.bestStreak} days',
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
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text('${counts[i]}'),
                                const SizedBox(height: 4),
                                Container(
                                  height: counts[i] == 0
                                      ? 4
                                      : 100 * counts[i] / maxCount,
                                  decoration: BoxDecoration(
                                    color: counts[i] == 0
                                        ? scheme.surfaceContainerHighest
                                        : scheme.primary,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(_dayLetters[i]),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Streaks'),
                const SizedBox(height: 8),
                if (store.habits.isEmpty) const Text('No habits yet.'),
                for (final h in store.habits)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(radius: 8, backgroundColor: h.color),
                    title: Text(h.name),
                    trailing: Text('${store.streak(h)} days'),
                  ),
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
  Widget build(BuildContext context) {
    return Card(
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
}
