import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 24, 10);
  late NexTestHarness h;
  setUp(() async {
    h = await NexTestHarness.create();
  });
  tearDown(() async => h.dispose());
  Future<Note> alarm(
    String name, {
    NoteRepeat repeat = NoteRepeat.once,
    bool clears = false,
    DateTime? at,
  }) async {
    final n = (await h.services.captureText(name))!;
    await h.services.setDueAt(
      n.id,
      (at ?? now).toUtc(),
      repeat: repeat,
      clears: clears,
    );
    return (await h.db.getById(n.id))!;
  }

  test(
    'Undo restores only the originally ringing item without a new due time',
    () async {
      final s = h.services;
      final n = await alarm(
        'Active',
        at: DateTime.now().subtract(const Duration(minutes: 1)),
      );
      s.ringing.value = {n.id};
      final receipt = (await s.applyPlanEdit(
        ReminderEdit.done(n, DateTime.now()),
      ))!;
      expect(s.ringing.value, isEmpty);
      expect(await s.undoPlanEdits([receipt]), 1);
      final restored = (await h.db.getById(n.id))!;
      expect(restored.dueAt, n.dueAt);
      expect(restored.reminderAckedAt, isNull);
      expect(s.ringing.value, contains(n.id));
    },
  );
  test(
    'recurring undo restores cadence and preserves a later change',
    () async {
      final before = await h.services.saveCommitment(
        NexCommitment(
          id: 'weekly',
          title: 'Review',
          cadence: NexCadence.weeks,
          every: 1,
          dueAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final receipt = (await h.services.applyPlanEdit(
        RecurringEdit(before, before.complete(now)!),
      ))!;
      expect(await h.services.undoPlanEdits([receipt]), 1);
      final restored = (await h.services.commitments()).single;
      expect(restored.dueAt, now);
      expect(restored.lastMetAt, isNull);
      final another = (await h.services.applyPlanEdit(
        RecurringEdit(restored, restored.complete(now)!),
      ))!;
      await h.services.saveCommitment(
        (await h.services.commitments()).single.copyWith(title: 'Changed'),
      );
      expect(await h.services.undoPlanEdits([another]), 0);
      expect((await h.services.commitments()).single.title, 'Changed');
    },
  );
  for (final repeat in NoteRepeat.values) {
    test('undo $repeat restores the actual ACK and series anchor', () async {
      final start = now.subtract(const Duration(days: 14));
      var n = await alarm('series', repeat: repeat, at: start);
      if (repeat != NoteRepeat.once) {
        await h.db.markReminderAcked(n.id, start);
        n = (await h.db.getById(n.id))!;
      }
      final receipt = (await h.services.applyPlanEdit(
        ReminderEdit.done(n, now),
      ))!;
      expect((await h.db.getById(n.id))!.reminderAckedAt, now.toUtc());
      expect(await h.services.applyPlanEdit(ReminderEdit.done(n, now)), isNull);
      expect(await h.services.undoPlanEdits([receipt]), 1);
      expect(nexSameNote(n, (await h.db.getById(n.id))!), isTrue);
      expect(await h.services.undoPlanEdits([receipt]), 0);
      final move = (await h.services.applyPlanEdit(
        ReminderEdit.move(n, now.add(const Duration(hours: 1))),
      ))!;
      expect(await h.services.undoPlanEdits([move]), 1);
      expect(nexSameNote(n, (await h.db.getById(n.id))!), isTrue);
    });
  }
  test('remove after done uses trash once and restores the reminder', () async {
    final n = await alarm('clear', clears: true);
    final receipt = (await h.services.applyPlanEdit(
      ReminderEdit.done(n, now),
    ))!;
    expect(await h.db.getById(n.id), isNull);
    expect((await h.db.deletedNotes()).single.id, n.id);
    expect(h.services.reminderCleared.value, isEmpty);
    expect(await h.services.undoPlanEdits([receipt]), 1);
    final restored = (await h.db.getById(n.id))!;
    expect(restored.dueAt, n.dueAt);
    expect(restored.dueClears, isTrue);
    expect(restored.reminderAckedAt, isNull);
    final second = (await h.services.applyPlanEdit(
      ReminderEdit.done(restored, now),
    ))!;
    await h.services.undelete(n.id);
    await h.services.setDueAt(n.id, null);
    expect(await h.services.undoPlanEdits([second]), 0);
    expect((await h.db.getById(n.id))!.dueAt, isNull);
  });
  test(
    'batch skips newer edits, deletion and identical target with new ACK',
    () async {
      final edits = <PlanEdit>[];
      for (var i = 0; i < 4; i++) {
        final note = await alarm('item $i');
        final target = now.add(const Duration(days: 1));
        edits.add(
          (await h.services.applyPlanEdit(ReminderEdit.move(note, target)))!,
        );
        if (i == 1) await h.db.markReminderAcked(note.id, now);
        if (i == 2) await h.services.deleteNote(note.id);
        if (i == 3) await h.services.setDueAt(note.id, target, clears: true);
      }
      expect(await h.services.undoPlanEdits(edits), 1);
      expect(await h.services.undoPlanEdits(edits), 0);
    },
  );
  test('scheduled move cannot overwrite a later reschedule', () async {
    final note = await h.services.captureText('later');
    final at = DateTime.now().toUtc().add(const Duration(days: 3));
    final pending = (await h.services.scheduleNote(note!.id, at))!;
    final receipt = (await h.services.applyPlanEdit(
      ArrivalEdit(pending, at.add(const Duration(days: 1))),
    ))!;
    await h.services.rescheduleNote(note.id, at.add(const Duration(days: 2)));
    expect(await h.services.undoPlanEdits([receipt]), 0);
  });
  testWidgets(
    'confirmed bulk move and banner undo use actual successful rows',
    (tester) async {
      final day = now.subtract(const Duration(days: 2));
      final a = await alarm('One', at: day);
      final b = await alarm('Two', at: day.add(const Duration(hours: 1)));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: h.services, clock: () => now),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('plan-overdue-pill')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move selected to tomorrow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move'));
      await tester.pumpAndSettle();
      expect((await h.db.getById(a.id))!.dueAt, isNot(a.dueAt));
      expect((await h.db.getById(b.id))!.dueAt, isNot(b.dueAt));
      await h.db.markReminderAcked(b.id, now);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await h.db.getById(a.id))!.dueAt, a.dueAt);
      expect((await h.db.getById(b.id))!.reminderAckedAt, now.toUtc());
      await tester.pumpWidget(const SizedBox());
    },
  );
}
