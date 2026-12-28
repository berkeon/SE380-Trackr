// Built with AI help: Firestore cloud sync.
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';
import 'habit_repository.dart';

/// Stores the habits of one account in Firestore: users/{uid}/habits/{habitId}.
class CloudHabitRepository implements HabitRepository {
  final CollectionReference<Map<String, dynamic>> _habits;
  final _writeErrors = StreamController<HabitData>.broadcast();

  CloudHabitRepository(String uid)
    : _habits = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('habits');

  /// Firestore sends a new snapshot after every change. Rejected writes are
  /// reported through the same stream.
  @override
  Stream<HabitData> watch() => Stream.multi((output) {
    final errors = _writeErrors.stream.listen(null, onError: output.addError);
    final snapshots = _habits
        .snapshots(includeMetadataChanges: true)
        .map(_toHabitData)
        .listen(output.add, onError: output.addError);
    output.onCancel = () async {
      await snapshots.cancel();
      await errors.cancel();
    };
  });

  HabitData _toHabitData(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final habits = <Habit>[];
    final completions = <String, Set<String>>{};
    final skips = <String, Set<String>>{};
    for (final doc in snapshot.docs) {
      final data = doc.data();
      habits.add(Habit.fromMap({...data, 'id': doc.id}));
      final dates = data['completions'] as Map? ?? {};
      completions[doc.id] = {
        for (final entry in dates.entries)
          if (entry.value == true) entry.key as String,
      };
      skips[doc.id] = {
        for (final entry in dates.entries)
          if (entry.value == 'skipped') entry.key as String,
      };
    }
    habits.sort((a, b) => (a.createdOn ?? '').compareTo(b.createdOn ?? ''));
    return HabitData(
      habits,
      completions,
      skips: skips,
      pendingWrites: snapshot.metadata.hasPendingWrites,
      fromCache: snapshot.metadata.isFromCache,
    );
  }

  /// Without internet a write finishes only after the connection is back. So we
  /// do not wait for it; Firestore shows the change on the phone immediately.
  void _sendInBackground(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stack) {
        if (!_writeErrors.isClosed) _writeErrors.addError(error, stack);
      }),
    );
  }

  @override
  Future<void> save(Habit habit, {required bool creating}) async {
    final scheduleDates = habit.schedules.keys.toList()..sort();
    final fields = {
      ...habit.toMap()..remove('id'),
      'scheduleOn': scheduleDates.last,
    };
    final doc = _habits.doc(habit.id);
    if (creating) {
      _sendInBackground(
        doc.set({
          ...fields,
          'completions': <String, bool>{},
          'completionOn': null,
        }),
      );
    } else {
      _sendInBackground(doc.update(fields));
    }
  }

  @override
  Future<void> remove(String id) async =>
      _sendInBackground(_habits.doc(id).delete());

  /// Built with AI help: waits for a requested presentation deletion.
  Future<void> removeForPresentation(String id) => _habits.doc(id).delete();

  /// Built with AI help: confirms each presentation history change online.
  Future<void> completeForPresentation(String id, String date) =>
      _habits.doc(id).update({'completions.$date': true, 'completionOn': date});

  @override
  Future<void> setDone(String id, String date, bool done) async =>
      _setDay(id, date, done ? true : FieldValue.delete());

  @override
  Future<void> setSkipped(String id, String date, bool skipped) async =>
      _setDay(id, date, skipped ? 'skipped' : FieldValue.delete());

  /// Changes only that day's field, so other days marked on another device are
  /// not overwritten.
  void _setDay(String id, String date, Object value) => _sendInBackground(
    _habits.doc(id).update({'completions.$date': value, 'completionOn': date}),
  );

  @override
  Future<void> dispose() => _writeErrors.close();
}
