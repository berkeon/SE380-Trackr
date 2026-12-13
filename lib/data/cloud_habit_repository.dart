import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';
import 'habit_repository.dart';

/// Permanently bound to one UID. Never reused across accounts.
class CloudHabitRepository implements HabitRepository {
  final CollectionReference<Map<String, dynamic>> _habits;
  final _errors = StreamController<HabitData>.broadcast();
  bool _disposed = false;
  CloudHabitRepository(String uid, {FirebaseFirestore? firestore})
    : _habits = (firestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(uid)
          .collection('habits');
  @override
  Stream<HabitData> watch() {
    late StreamController<HabitData> output;
    StreamSubscription? snapshots;
    StreamSubscription? errors;
    output = StreamController<HabitData>(
      onListen: () {
        errors = _errors.stream.listen(output.add, onError: output.addError);
        snapshots = _habits.snapshots(includeMetadataChanges: true).listen((
          snapshot,
        ) {
          try {
            final done = <String, Set<String>>{};
            final habits =
                snapshot.docs.map((doc) {
                  final data = doc.data();
                  done[doc.id] = (data['completions'] as Map? ?? {}).entries
                      .where((e) => e.value == true)
                      .map((e) => e.key as String)
                      .toSet();
                  return Habit.fromMap({...data, 'id': doc.id});
                }).toList()..sort(
                  (a, b) => (a.createdOn ?? '').compareTo(b.createdOn ?? ''),
                );
            output.add(
              HabitData(
                habits,
                done,
                pendingWrites: snapshot.metadata.hasPendingWrites,
                fromCache: snapshot.metadata.isFromCache,
              ),
            );
          } catch (error, stack) {
            output.addError(error, stack);
          }
        }, onError: output.addError);
      },
      onCancel: () async {
        await snapshots?.cancel();
        await errors?.cancel();
      },
    );
    return output.stream;
  }

  // Local snapshots are immediate; server acknowledgements can wait indefinitely
  // offline. Keep forms usable and report rejected writes through the stream.
  void _queue(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stack) {
        if (!_disposed) _errors.addError(error, stack);
      }),
    );
  }

  @override
  Future<void> save(Habit habit, {required bool creating}) async {
    final fields = habit.toMap()..remove('id');
    final scheduleDates = habit.schedules.keys.toList()..sort();
    fields['scheduleOn'] = scheduleDates.last;
    if (creating) {
      _queue(
        _habits.doc(habit.id).set({
          ...fields,
          'completions': <String, bool>{},
          'completionOn': null,
        }),
      );
    } else {
      _queue(_habits.doc(habit.id).update(fields));
    }
  }

  @override
  Future<void> remove(String id) async => _queue(_habits.doc(id).delete());
  @override
  Future<void> setDone(String id, String date, bool done) async {
    // Date field paths preserve other devices' completions. update never
    // resurrects deleted habits.
    _queue(
      _habits.doc(id).update({
        'completions.$date': done ? true : FieldValue.delete(),
        'completionOn': date,
      }),
    );
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _errors.close();
  }
}
