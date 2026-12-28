import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';
import '../widgets/messages.dart';

/// The form for a new habit. If [habit] is given, it edits that habit.
class AddHabitScreen extends StatefulWidget {
  final HabitStore store;
  final Habit? habit;
  const AddHabitScreen({super.key, required this.store, this.habit});
  @override
  State<AddHabitScreen> createState() => _AddHabitScreenState();
}

class _AddHabitScreenState extends State<AddHabitScreen> {
  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  Set<int> _weekdays = {}; // 1 = Monday ... 7 = Sunday
  int _color = 0;
  TimeOfDay? _time; // Null: no reminder.
  bool _saving = false;
  bool _askingPermission = false;

  /// Fills the form with saved values or defaults.
  @override
  void initState() {
    super.initState();
    final habit = widget.habit;
    _name.text = habit?.name ?? '';
    _color = habit?.colorIndex ?? 0;
    // Built with AI help: reads weekdays from their stored number.
    _weekdays = {
      for (var weekday = 1; weekday <= 7; weekday++)
        if (hasWeekday(habit?.days ?? everyDay, weekday)) weekday,
    };
    final minutes = habit?.reminderMinutes;
    if (minutes != null) {
      _time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    }
  }

  /// Releases the name field controller.
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  // ---- What the buttons do ----

  /// Built with AI help: picks a reminder time.
  Future<void> _pickTime(TimeOfDay initial) async {
    final time = await showTimePicker(context: context, initialTime: initial);
    if (mounted && time != null) setState(() => _time = time);
  }

  /// Built with AI help: asks for notification permission.
  Future<void> _switchReminder(bool on) async {
    if (!on) {
      setState(() => _time = null);
      return;
    }
    setState(() => _askingPermission = true);
    try {
      final allowed =
          await widget.store.reminders?.requestPermission() ?? false;
      if (!mounted) return;
      if (allowed) {
        await _pickTime(const TimeOfDay(hour: 9, minute: 0));
      } else {
        showMessage(
          context,
          'Allow notifications in Android settings to enable reminders.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not enable reminders. Please try again.');
    } finally {
      if (mounted) setState(() => _askingPermission = false);
    }
  }

  /// Checks the form and saves the habit.
  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (_weekdays.isEmpty) {
      showMessage(context, 'Pick at least one day');
      return;
    }
    setState(() => _saving = true);
    final time = _time;
    try {
      await widget.store.save(
        existing: widget.habit,
        name: _name.text,
        colorIndex: _color,
        // Built with AI help: stores the chosen weekdays in one number.
        days: _weekdays.fold(0, (days, w) => days | (1 << (w - 1))),
        reminderMinutes: time == null ? null : time.hour * 60 + time.minute,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      showMessage(context, 'Could not save this habit. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---- What is on the screen ----

  /// Shows the add or edit form.
  @override
  Widget build(BuildContext context) {
    final editing = widget.habit != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit habit' : 'New habit')),
      body: AbsorbPointer(
        absorbing: _saving, // The form cannot be changed while saving.
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _nameField(),
              const SizedBox(height: 16),
              const Text('Repeat on'),
              const SizedBox(height: 8),
              _dayPicker(),
              if (editing)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Schedule changes apply from today. Earlier history is preserved.',
                  ),
                ),
              const SizedBox(height: 24),
              const Text('Color'),
              const SizedBox(height: 8),
              _colorPicker(),
              const SizedBox(height: 16),
              ..._reminderPicker(),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _saving || _askingPermission ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save habit'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shows the name field and checks for empty text.
  Widget _nameField() => TextFormField(
    controller: _name,
    maxLength: 100,
    textCapitalization: TextCapitalization.sentences,
    decoration: const InputDecoration(
      labelText: 'Name',
      hintText: 'Drink water',
      border: OutlineInputBorder(),
    ),
    validator: (text) =>
        text == null || text.trim().isEmpty ? 'Enter a name' : null,
  );

  /// Shows the weekday buttons.
  Widget _dayPicker() => Wrap(
    spacing: 8,
    children: [
      for (var weekday = 1; weekday <= 7; weekday++)
        FilterChip(
          label: Text(_dayLabels[weekday - 1]),
          selected: _weekdays.contains(weekday),
          onSelected: (on) => setState(() {
            on ? _weekdays.add(weekday) : _weekdays.remove(weekday);
          }),
        ),
    ],
  );

  /// Shows the available habit colors.
  Widget _colorPicker() => Wrap(
    spacing: 8,
    children: [
      for (var i = 0; i < Habit.palette.length; i++)
        Semantics(
          label: 'Color ${i + 1}',
          selected: _color == i,
          button: true,
          child: IconButton(
            onPressed: () => setState(() => _color = i),
            style: IconButton.styleFrom(
              backgroundColor: Habit.palette[i],
              foregroundColor: Colors.white,
            ),
            icon: Icon(_color == i ? Icons.check : Icons.circle_outlined),
          ),
        ),
    ],
  );

  /// Built with AI help: shows the reminder controls.
  List<Widget> _reminderPicker() {
    final time = _time;
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Reminder'),
        subtitle: Text(
          time == null ? 'Off' : 'Selected days at ${time.format(context)}',
        ),
        value: time != null,
        onChanged: _askingPermission ? null : _switchReminder,
      ),
      if (time != null) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.schedule),
          title: Text(time.format(context)),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _pickTime(time),
        ),
        const Text(
          'Android may delay reminders to save battery. Completed habits are skipped for today.',
        ),
      ],
    ];
  }
}
