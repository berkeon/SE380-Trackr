import 'package:flutter/material.dart';

import '../models/habit.dart';
import '../state/habit_store.dart';

class AddHabitScreen extends StatefulWidget {
  final HabitStore store;
  const AddHabitScreen({super.key, required this.store});

  @override
  State<AddHabitScreen> createState() => _AddHabitScreenState();
}

class _AddHabitScreenState extends State<AddHabitScreen> {
  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final Set<int> _days = {0, 1, 2, 3, 4, 5, 6};
  int _colorIndex = 0;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick at least one day')),
      );
      return;
    }
    var mask = 0;
    for (final d in _days) {
      mask |= 1 << d;
    }
    await widget.store.add(_nameController.text.trim(), _colorIndex, mask);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New habit')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Drink water',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 24),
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
            const SizedBox(height: 24),
            const Text('Color'),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < Habit.palette.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: GestureDetector(
                      onTap: () => setState(() => _colorIndex = i),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: Habit.palette[i],
                        child: _colorIndex == i
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            FilledButton(onPressed: _save, child: const Text('Save habit')),
          ],
        ),
      ),
    );
  }
}
