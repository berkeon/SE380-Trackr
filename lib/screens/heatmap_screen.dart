import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';
import '../widgets/heatmap.dart';
import '../widgets/messages.dart';

/// Month calendar where each day gets darker as more habits are completed.
/// Tapping a day lists its habits, and they can be marked there, so a day the
/// user forgot can be corrected later.
class HeatmapScreen extends StatefulWidget {
  final HabitStore store;
  const HeatmapScreen({super.key, required this.store});
  @override
  State<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends State<HeatmapScreen> {
  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  HabitStore get store => widget.store;
  late DateTime _selected = dayOnly(store.clock());
  late DateTime _month = DateTime(_selected.year, _selected.month);

  /// The last day of the visible month (day 0 of the next month).
  DateTime get _monthEnd => DateTime(_month.year, _month.month + 1, 0);

  void _changeMonth(int step) {
    final today = dayOnly(store.clock());
    setState(() {
      _month = DateTime(_month.year, _month.month + step);
      // Keep the details below in the visible month: its last day, or today.
      _selected = _monthEnd.isAfter(today) ? today : _monthEnd;
    });
  }

  /// Marks the habit on the selected day, or takes the mark back.
  Future<void> _toggle(Habit habit) async {
    try {
      await store.toggle(habit, _selected);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not update this habit. Please try again.');
    }
  }

  /// Skips the habit on the selected day, or takes the skip back.
  Future<void> _skip(Habit habit) async {
    try {
      await store.toggleSkip(habit, _selected);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not update this habit. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Activity')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _monthHeader(),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final letter in _dayLetters)
                Expanded(child: Text(letter, textAlign: TextAlign.center)),
            ],
          ),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              // Empty places before the 1st, so it lands on its weekday.
              for (var i = 1; i < _month.weekday; i++) const SizedBox(),
              for (var i = 0; i < _monthEnd.day; i++)
                _dayCell(addDays(_month, i)),
            ],
          ),
          const SizedBox(height: 12),
          const HeatmapLegend(),
          const Divider(height: 32),
          ..._details(),
        ],
      ),
    ),
  );

  /// "< December 2026 >". Stops at the first habit and at the current month.
  Widget _monthHeader() {
    final today = store.clock();
    final first = store.stats.firstDay;
    final canGoBack = _month.isAfter(DateTime(first.year, first.month));
    final canGoForward = _month.isBefore(DateTime(today.year, today.month));
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous month',
          onPressed: canGoBack ? () => _changeMonth(-1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Text(
            MaterialLocalizations.of(context).formatMonthYear(_month),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Next month',
          onPressed: canGoForward ? () => _changeMonth(1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  /// One day of the calendar. Coming days are only a gray number.
  Widget _dayCell(DateTime day) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stats = store.stats;
    if (day.isAfter(stats.today)) {
      return Center(
        child: Text('${day.day}', style: TextStyle(color: theme.disabledColor)),
      );
    }
    final color = heatmapColor(scheme, heatmapLevel(stats.completionOn(day)));
    // White number on dark shades, black on light ones. The faintest shade is
    // see-through, so the background is mixed in before measuring.
    final visible = Color.alphaBlend(color, scheme.surface);
    final isDark = visible.computeLuminance() < 0.18;
    void select() => setState(() => _selected = day);
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Semantics(
        button: true,
        selected: day == _selected,
        label:
            '${MaterialLocalizations.of(context).formatMediumDate(day)}, '
            '${stats.doneOn(day)} of ${stats.countedOn(day)} done',
        excludeSemantics: true,
        onTap: select,
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: day == _selected
                ? BorderSide(color: scheme.onSurface, width: 2)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: select,
            child: Center(
              child: Text(
                '${day.day}',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontWeight: day == stats.today ? FontWeight.bold : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The selected day and which of its habits were done.
  List<Widget> _details() {
    final stats = store.stats;
    final habits = stats.scheduledOn(_selected);
    return [
      Text(
        MaterialLocalizations.of(context).formatFullDate(_selected),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 4),
      Text(
        habits.isEmpty
            ? 'No habits were scheduled on this day.'
            : '${stats.doneOn(_selected)} of ${stats.countedOn(_selected)} done',
      ),
      const SizedBox(height: 8),
      for (final habit in habits)
        _habitRow(habit),
    ];
  }

  /// Check button, name, and on the right the state with the skip button.
  Widget _habitRow(Habit habit) {
    final done = store.isDone(habit.id!, _selected);
    final skipped = store.isSkipped(habit.id!, _selected);
    final busy = store.isBusy(habit.id!);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: IconButton(
        tooltip: 'Toggle completion',
        onPressed: busy ? null : () => _toggle(habit),
        icon: Icon(
          done ? Icons.check_circle : Icons.radio_button_unchecked,
          color: habit.color,
        ),
      ),
      title: Text(habit.name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            skipped
                ? 'Skipped'
                : done
                ? 'Done'
                : 'Not done',
          ),
          IconButton(
            tooltip: skipped ? 'Undo skip' : 'Skip this day',
            onPressed: busy ? null : () => _skip(habit),
            icon: Icon(skipped ? Icons.next_plan : Icons.next_plan_outlined),
          ),
        ],
      ),
    );
  }
}
