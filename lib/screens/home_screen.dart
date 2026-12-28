import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';
import '../widgets/heatmap.dart';
import '../widgets/messages.dart';
import 'add_habit_screen.dart';
import 'heatmap_screen.dart';

/// First tab: today's progress, the small heatmap and the habit list.
class HomeScreen extends StatefulWidget {
  final HabitStore store;
  const HomeScreen({super.key, required this.store});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showAll = false; // false: today's habits, true: all habits
  HabitStore get store => widget.store;

  // ---- What the buttons do ----

  /// Opens another screen.
  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  /// Opens the form for a new habit.
  void _addHabit() => _open(AddHabitScreen(store: store));
  /// Opens the form with this habit.
  void _editHabit(Habit habit) =>
      _open(AddHabitScreen(store: store, habit: habit));
  /// Opens the calendar.
  void _openHeatmap() => _open(HeatmapScreen(store: store));

  /// Marks today as done or not done.
  Future<void> _toggle(Habit habit) async {
    try {
      await store.toggle(habit, store.clock());
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not update this habit. Please try again.');
    }
  }

  /// Skips today or removes the skip.
  Future<void> _skip(Habit habit) async {
    try {
      await store.toggleSkip(habit, store.clock());
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not update this habit. Please try again.');
    }
  }

  /// Asks for confirmation, then deletes the habit.
  Future<void> _delete(Habit habit) async {
    final confirmed = await confirm(
      context,
      title: 'Delete habit?',
      text: '"${habit.name}" and its history will be removed.',
      action: 'Delete',
    );
    if (!confirmed || !mounted) return;
    try {
      await store.remove(habit);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not delete this habit. Please try again.');
    }
  }

  // ---- What is on the screen ----

  /// Shows progress, the heatmap, and the habit list.
  @override
  Widget build(BuildContext context) {
    final now = store.clock();
    final habits = _showAll ? store.habits : store.stats.scheduledOn(now);
    return Scaffold(
      appBar: AppBar(title: const Text('Trackr')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addHabit,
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
                _progressCard(now),
                const SizedBox(height: 8),
                MiniHeatmap(store: store, onTap: _openHeatmap),
                const SizedBox(height: 16),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Today')),
                    ButtonSegment(value: true, label: Text('All habits')),
                  ],
                  selected: {_showAll},
                  onSelectionChanged: (values) =>
                      setState(() => _showAll = values.single),
                ),
                const SizedBox(height: 16),
                if (habits.isEmpty) _emptyMessage(),
                for (final habit in habits) _habitCard(habit, now),
              ],
            ),
    );
  }

  /// Shows how many habits are done today.
  Widget _progressCard(DateTime now) {
    final total = store.stats.countedOn(now); // Without skipped habits.
    final done = store.stats.doneOn(now);
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$done of $total done today'),
            const SizedBox(height: 8),
            LinearProgressIndicator(value: total == 0 ? 0 : done / total),
          ],
        ),
      ),
    );
  }

  /// Shows a message when the list is empty.
  Widget _emptyMessage() {
    final noHabits = store.habits.isEmpty;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.track_changes, size: 56),
          const SizedBox(height: 12),
          Text(
            noHabits
                ? 'Start your first habit'
                : 'No habits scheduled for today.',
          ),
          if (noHabits) const Text('Tap the plus button to add one.'),
        ],
      ),
    );
  }

  /// Shows one habit and its action buttons.
  Widget _habitCard(Habit habit, DateTime now) {
    final scheduled = habit.isScheduled(now);
    final done = store.isDone(habit.id!, now);
    final skipped = store.isSkipped(habit.id!, now);
    return Card(
      child: ListTile(
        onTap: () => _editHabit(habit),
        leading: IconButton(
          tooltip: scheduled ? 'Toggle completion' : 'Not scheduled today',
          onPressed: scheduled && !store.isBusy(habit.id!)
              ? () => _toggle(habit)
              : null,
          icon: Icon(
            skipped
                ? Icons.next_plan_outlined
                : done
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: habit.color,
          ),
        ),
        title: Text(
          habit.name,
          style: TextStyle(
            decoration: done ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Text(
          'Streak: ${store.stats.streak(habit)} days'
          '${scheduled ? '' : ' · Not today'}'
          '${skipped ? ' · Skipped today' : ''}',
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Habit options',
          onSelected: (value) {
            if (value == 'skip') _skip(habit);
            if (value == 'edit') _editHabit(habit);
            if (value == 'delete') _delete(habit);
          },
          itemBuilder: (_) => [
            if (scheduled)
              PopupMenuItem(
                value: 'skip',
                child: Text(skipped ? 'Undo skip' : 'Skip today'),
              ),
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
    );
  }
}
