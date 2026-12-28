import 'dart:async';
import 'dart:convert';
import '../db/habit_db.dart';
import '../models/habit.dart';
import '../models/habit_data.dart';
import 'cloud_habit_repository.dart';
import 'habit_repository.dart';
import 'presentation_cleanup.dart';

/// Shows account habits together with editable samples stored on this phone.
class DemoHabitRepository implements HabitRepository {
  final HabitRepository account;
  final HabitRepository demo;
  final Future<void> Function(HabitData, HabitData)? preparePresentation;
  Set<String> _demoIds = {};

  DemoHabitRepository({
    required this.account,
    required this.demo,
    this.preparePresentation,
  });

  /// Keeps sample edits separate for each signed-in account.
  factory DemoHabitRepository.forAccount(String uid) {
    final name = base64Url.encode(utf8.encode(uid)).replaceAll('=', '');
    final account = CloudHabitRepository(uid);
    final demo = HabitDb(databaseName: 'demo-$name.db', seedDemoData: true);
    return DemoHabitRepository(
      account: account,
      demo: demo,
      preparePresentation: (real, samples) async {
        if (await demo.presentationAccountReady()) return;
        final duplicates = presentationDuplicates([
          ...samples.habits,
          ...real.habits,
        ]).map((h) => h.id).toSet();
        for (final habit in real.habits.where(
          (h) => duplicates.contains(h.id),
        )) {
          await account.removeForPresentation(habit.id!);
        }
        final now = DateTime.now();
        for (final habit in real.habits.where(
          (h) => !duplicates.contains(h.id),
        )) {
          for (final date in presentationCompletionDates(habit, now)) {
            if (real.completions[habit.id]?.contains(date) ?? false) continue;
            await account.completeForPresentation(habit.id!, date);
          }
        }
        await demo.finishPresentationAccount();
      },
    );
  }

  /// Updates the combined list when either data source changes.
  @override
  Stream<HabitData> watch() => Stream.multi((output) {
    HabitData? accountData;
    HabitData? demoData;
    var prepared = preparePresentation == null;
    var preparing = false;
    var canceled = false;
    void send() {
      final samples = demoData;
      if (samples == null) return;
      final real = accountData ?? const HabitData([], {});
      if (!prepared &&
          accountData != null &&
          !real.fromCache &&
          !real.pendingWrites) {
        if (preparing) return;
        preparing = true;
        Future<void>(() async {
          try {
            await preparePresentation!(real, samples);
            prepared = true;
          } catch (error, stack) {
            if (!canceled) output.addError(error, stack);
          } finally {
            preparing = false;
          }
          if (!canceled && prepared) send();
        });
        return;
      }
      // Account records take priority if an id is already used there.
      final realIds = real.habits.map((h) => h.id).toSet();
      final visibleDemo = samples.habits
          .where((h) => !realIds.contains(h.id))
          .toList();
      _demoIds = visibleDemo.map((h) => h.id!).toSet();
      output.add(
        HabitData(
          [...real.habits, ...visibleDemo],
          {
            for (final id in _demoIds)
              if (samples.completions.containsKey(id))
                id: Set.of(samples.completions[id]!),
            for (final entry in real.completions.entries)
              entry.key: Set.of(entry.value),
          },
          skips: {
            for (final id in _demoIds)
              if (samples.skips.containsKey(id)) id: Set.of(samples.skips[id]!),
            for (final entry in real.skips.entries)
              entry.key: Set.of(entry.value),
          },
          pendingWrites: real.pendingWrites,
          fromCache: accountData == null || real.fromCache,
        ),
      );
    }

    final accountSub = account.watch().listen((data) {
      accountData = data;
      send();
    }, onError: output.addError);
    final demoSub = demo.watch().listen((data) {
      demoData = data;
      send();
    }, onError: output.addError);
    output.onCancel = () async {
      canceled = true;
      await accountSub.cancel();
      await demoSub.cancel();
    };
  });

  /// Sends sample changes to the phone and other changes to the account.
  HabitRepository _source(String id) => _demoIds.contains(id) ? demo : account;

  @override
  Future<void> save(Habit habit, {required bool creating}) =>
      (creating ? account : _source(habit.id!)).save(habit, creating: creating);

  @override
  Future<void> remove(String id) => _source(id).remove(id);

  @override
  Future<void> setDone(String id, String date, bool done) =>
      _source(id).setDone(id, date, done);

  @override
  Future<void> setSkipped(String id, String date, bool skipped) =>
      _source(id).setSkipped(id, date, skipped);

  @override
  Future<void> dispose() async {
    try {
      await account.dispose();
    } finally {
      await demo.dispose();
    }
  }
}
