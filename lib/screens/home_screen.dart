import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';
import 'add_habit_screen.dart';

class HomeScreen extends StatefulWidget {
  final HabitStore store;
  const HomeScreen({super.key, required this.store});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _all = false;
  HabitStore get store => widget.store;
  Future<void> _open([Habit? habit]) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => AddHabitScreen(store: store, habit: habit),
    ),
  );
  Future<void> _delete(Habit habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete habit?'),
        content: Text('"${habit.name}" and its history will be removed.'),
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
    if (confirmed != true || !mounted) return;
    try {
      await store.remove(habit);
    } catch (_) {
      if (mounted) _message('Could not delete this habit. Please try again.');
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  Future<void> _toggle(Habit habit, DateTime day) async {
    try {
      await store.toggle(habit, day);
    } catch (_) {
      if (mounted) _message('Could not update this habit. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = store.clock();
    final today = store.habitsFor(now);
    final list = _all ? store.habits : today;
    final done = today.where((h) => store.isDone(h.id!, now)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Trackr')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _open(),
        tooltip: 'Add habit',
        child: const Icon(Icons.add),
      ),
      body: store.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  MaterialLocalizations.of(context).formatFullDate(now),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$done of ${today.length} done today'),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: today.isEmpty ? 0 : done / today.length,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Today')),
                    ButtonSegment(value: true, label: Text('All habits')),
                  ],
                  selected: {_all},
                  onSelectionChanged: (values) =>
                      setState(() => _all = values.single),
                ),
                const SizedBox(height: 16),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(Icons.track_changes, size: 56),
                        const SizedBox(height: 12),
                        Text(
                          store.habits.isEmpty
                              ? 'Start your first habit'
                              : 'No habits scheduled for today.',
                        ),
                        if (store.habits.isEmpty)
                          const Text('Tap the plus button to add one.'),
                      ],
                    ),
                  ),
                for (final h in list)
                  Card(
                    child: ListTile(
                      onTap: () => _open(h),
                      leading: IconButton(
                        tooltip: h.isScheduled(now)
                            ? 'Toggle completion'
                            : 'Not scheduled today',
                        onPressed: h.isScheduled(now) && !store.isBusy(h.id!)
                            ? () => _toggle(h, now)
                            : null,
                        icon: Icon(
                          store.isDone(h.id!, now)
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: h.color,
                        ),
                      ),
                      title: Text(
                        h.name,
                        style: TextStyle(
                          decoration: store.isDone(h.id!, now)
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      subtitle: Text(
                        'Streak: ${store.streak(h)} days${h.isScheduled(now) ? '' : ' · Not today'}',
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Habit options',
                        onSelected: (value) {
                          if (value == 'edit') {
                            _open(h);
                          } else {
                            _delete(h);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
