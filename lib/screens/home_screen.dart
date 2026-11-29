import 'package:flutter/material.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';
import 'add_habit_screen.dart';

const _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

class HomeScreen extends StatelessWidget {
  final HabitStore store;
  const HomeScreen({super.key, required this.store});

  Future<void> _openAdd(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AddHabitScreen(store: store)),
    );
  }

  Future<bool> _confirmDelete(BuildContext context, Habit h) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete habit?'),
        content: Text('"${h.name}" and its history will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final list = store.habitsFor(now);
    final doneCount = list.where((h) => store.isDone(h.id!, now)).length;
    final scheme = Theme.of(context).colorScheme;
    final dateText =
        '${_weekdayNames[now.weekday - 1]}, ${_monthNames[now.month - 1]} ${now.day}';

    return Scaffold(
      appBar: AppBar(title: const Text('Today')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openAdd(context),
        tooltip: 'Add habit',
        child: const Icon(Icons.add),
      ),
      body: store.loading
          ? const Center(child: CircularProgressIndicator())
          : store.habits.isEmpty
              ? const _EmptyState()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Text(dateText, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Card(
                      color: scheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$doneCount of ${list.length} done'),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: list.isEmpty ? 0 : doneCount / list.length,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (list.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text('No habits scheduled for today.'),
                        ),
                      ),
                    for (final h in list)
                      Dismissible(
                        key: ValueKey(h.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (_) => _confirmDelete(context, h),
                        onDismissed: (_) => store.remove(h),
                        background: Container(
                          color: scheme.errorContainer,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: Icon(Icons.delete, color: scheme.onErrorContainer),
                        ),
                        child: _HabitTile(store: store, habit: h, day: now),
                      ),
                  ],
                ),
    );
  }
}

class _HabitTile extends StatelessWidget {
  final HabitStore store;
  final Habit habit;
  final DateTime day;
  const _HabitTile({
    required this.store,
    required this.habit,
    required this.day,
  });

  @override
  Widget build(BuildContext context) {
    final done = store.isDone(habit.id!, day);
    final streak = store.streak(habit);
    return ListTile(
      onTap: () => store.toggle(habit, day),
      leading: Icon(
        done ? Icons.check_circle : Icons.radio_button_unchecked,
        color: habit.color,
        size: 28,
      ),
      title: Text(
        habit.name,
        style: TextStyle(
          decoration: done ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(streak == 1 ? 'Streak: 1 day' : 'Streak: $streak days'),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.track_changes, size: 56),
            SizedBox(height: 12),
            Text('Start your first habit', style: TextStyle(fontSize: 18)),
            SizedBox(height: 4),
            Text(
              'Tap the plus button to add one.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
