import 'package:nex_core/nex_core.dart';

import '../schema/write_lock.dart';
import 'commitment_repository.dart';
import 'note_repository.dart';
import 'scheduled_note_repository.dart';

/// An edit is also the receipt for undo. Compare and write under the same
/// SQLite lock. A stale receipt cannot restore a previous version over edits
/// from the notification shade, another screen or a sync.
sealed class PlanEdit {
  const PlanEdit();

  PlanEdit? apply(
    SqliteNoteRepository notes,
    SqliteCommitmentRepository recurring,
    SqliteScheduledNoteRepository pending,
  ) => notes.db.together(
    () => switch (this) {
      ReminderEdit edit => edit._write(notes),
      RecurringEdit edit => edit._write(recurring),
      ArrivalEdit edit => edit._write(pending),
    },
  );
}

final class ReminderEdit extends PlanEdit {
  const ReminderEdit.done(this.expected, DateTime at)
    : answered = at,
      target = null,
      restore = null;
  const ReminderEdit.move(this.expected, DateTime to)
    : target = to,
      answered = null,
      restore = null;
  const ReminderEdit._undo(this.expected, this.restore)
    : target = null,
      answered = null;

  final Note expected;
  final Note? restore;
  final DateTime? answered;
  final DateTime? target;

  ReminderEdit? _write(SqliteNoteRepository notes) {
    final id = expected.id;
    final current = notes.getById(id, includeDeleted: true);
    if (current == null ||
        current.dueAt == null ||
        !nexSameNote(current, expected) ||
        notes.db.select(
          'SELECT 1 FROM notes WHERE id=? AND scheduled_until IS NOT NULL',
          [id],
        ).isNotEmpty) {
      return null;
    }
    final original = restore;
    if (original != null) {
      if (current.isDeleted) notes.undelete(id);
      notes.setDueAt(
        id,
        original.dueAt,
        repeat: original.dueRepeat,
        clears: original.dueClears,
      );
      if (original.reminderAckedAt case final ack?) {
        notes.markReminderAcked(id, ack);
      }
    } else if (current.isDeleted) {
      return null;
    } else if (answered case final at?) {
      if (current.dueRepeat == NoteRepeat.once
          ? current.reminderAckedAt != null
          : current.reminderAnsweredOn(at.toLocal())) {
        return null;
      }
      notes.markReminderAcked(id, at);
      if (current.dueClears) notes.softDelete(id);
    } else {
      if (current.dueAt == target!.toUtc()) return null;
      notes.setDueAt(
        id,
        target,
        repeat: current.dueRepeat,
        clears: current.dueClears,
      );
    }
    return ReminderEdit._undo(
      notes.getById(id, includeDeleted: true)!,
      current,
    );
  }
}

final class RecurringEdit extends PlanEdit {
  const RecurringEdit(this.expected, this.next);
  final NexCommitment expected;
  final NexCommitment next;

  RecurringEdit? _write(SqliteCommitmentRepository repo) {
    final current = repo.getById(expected.id);
    if (current == null ||
        current.paused ||
        current.rev != expected.rev ||
        current.updatedAt.toUtc() != expected.updatedAt.toUtc() ||
        current.dueAt.toUtc() != expected.dueAt.toUtc() ||
        next.id != current.id ||
        next.rev != current.rev + 1) {
      return null;
    }
    final saved = repo.save(next);
    return RecurringEdit(
      saved,
      NexCommitment(
        id: current.id,
        title: current.title,
        cadence: current.cadence,
        every: current.every,
        dueAt: current.dueAt,
        createdAt: current.createdAt,
        updatedAt: DateTime.now(),
        lead: current.lead,
        windowStart: current.windowStart,
        windowEnd: current.windowEnd,
        lastMetAt: current.lastMetAt,
        metToday: current.metToday,
        metTodayOn: current.metTodayOn,
        paused: current.paused,
        notify: current.notify,
        details: current.details,
        rev: saved.rev + 1,
      ),
    );
  }
}

final class ArrivalEdit extends PlanEdit {
  const ArrivalEdit(this.expected, this.target);
  final ScheduledNote expected;
  final DateTime target;

  ArrivalEdit? _write(SqliteScheduledNoteRepository repo) {
    final current = repo
        .pending()
        .where((n) => n.id == expected.id)
        .firstOrNull;
    if (current == null ||
        current.releaseAt != expected.releaseAt ||
        current.writtenAt != expected.writtenAt ||
        current.content != expected.content ||
        !target.isAfter(DateTime.now()) ||
        current.releaseAt == target.toUtc() ||
        !repo.reschedule(expected.id, target.toUtc())) {
      return null;
    }
    return ArrivalEdit(
      ScheduledNote(
        id: current.id,
        content: current.content,
        releaseAt: target.toUtc(),
        writtenAt: current.writtenAt,
      ),
      current.releaseAt,
    );
  }
}
