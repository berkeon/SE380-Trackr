import 'package:flutter/material.dart';
import '../models/habit.dart';
import '../state/habit_store.dart';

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
  late final TextEditingController _name;
  late final Set<int> _days;
  late int _color;
  TimeOfDay? _time;
  bool _saving = false;
  bool _permissionPending = false;
  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    _name = TextEditingController(text: h?.name ?? '');
    _days = {
      for (var i = 0; i < 7; i++)
        if ((h?.days ?? 127) & (1 << i) != 0) i,
    };
    _color = h?.colorIndex ?? 0;
    final minutes = h?.reminderMinutes;
    if (minutes != null) {
      _time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));
  Future<void> _enableReminder(bool enabled) async {
    if (!enabled) {
      setState(() => _time = null);
      return;
    }
    setState(() => _permissionPending = true);
    try {
      final allowed =
          await widget.store.reminders?.requestPermission() ?? false;
      if (!mounted) return;
      if (!allowed) {
        _message(
          'Allow notifications in Android settings to enable reminders.',
        );
        return;
      }
      final time = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 9, minute: 0),
      );
      if (mounted && time != null) setState(() => _time = time);
    } catch (_) {
      if (mounted) _message('Could not enable reminders. Please try again.');
    } finally {
      if (mounted) setState(() => _permissionPending = false);
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    if (_days.isEmpty) {
      _message('Pick at least one day');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.store.save(
        existing: widget.habit,
        name: _name.text,
        colorIndex: _color,
        days: _days.fold(0, (mask, d) => mask | (1 << d)),
        reminderMinutes: _time == null
            ? null
            : _time!.hour * 60 + _time!.minute,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) _message('Could not save this habit. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.habit == null ? 'New habit' : 'Edit habit'),
    ),
    body: AbsorbPointer(
      absorbing: _saving,
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Drink water',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a name' : null,
            ),
            const SizedBox(height: 16),
            const Text('Repeat on'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < 7; i++)
                  FilterChip(
                    label: Text(_dayLabels[i]),
                    selected: _days.contains(i),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _days.add(i);
                      } else {
                        _days.remove(i);
                      }
                    }),
                  ),
              ],
            ),
            if (widget.habit != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Schedule changes apply from today. Earlier history is preserved.',
                ),
              ),
            const SizedBox(height: 24),
            const Text('Color'),
            const SizedBox(height: 8),
            Wrap(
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
                      icon: Icon(
                        _color == i ? Icons.check : Icons.circle_outlined,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Reminder'),
              subtitle: Text(
                _time == null
                    ? 'Off'
                    : 'Selected days at ${_time!.format(context)}',
              ),
              value: _time != null,
              onChanged: _permissionPending ? null : _enableReminder,
            ),
            if (_time != null) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: Text(_time!.format(context)),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: _time!,
                  );
                  if (mounted && time != null) setState(() => _time = time);
                },
              ),
              const Text(
                'Android may delay reminders to save battery. Completed habits are skipped for today.',
              ),
            ],
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _saving || _permissionPending ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save habit'),
            ),
          ],
        ),
      ),
    ),
  );
}
