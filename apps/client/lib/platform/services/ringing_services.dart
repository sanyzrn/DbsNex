part of '../nex_services.dart';

/// One "ringing" state for a reminder, shared by the notification shade and
/// the timeline (2.3.0).
///
/// A reminder that has rung and not been looked at rings in both places: its
/// notification stays in the shade, and its card shows a swinging bell in
/// place of its type icon. Answering it in either place answers it in both —
/// opening the card takes the notification out of the shade, and **Done** in
/// the shade stops the bell on the card. Nothing else does: opening the app,
/// scrolling past the card, or the reminder's time passing leave both alone.
extension NexRingingServices on NexServices {
  /// Brings [ringing] up to date with the shade, and with any **Done**
  /// pressed while the app was away. Cheap: one read of the shade.
  Future<void> syncRinging() async {
    final acknowledged = await settleReminderAcks();
    final shown = await reminders.shownNoteIds();
    final next = {..._preferences.ringingNotes, ...shown}
      ..removeAll(acknowledged);
    // Only notes ring on a card: a note deleted while ringing, or an id from
    // an older recurring item's notification, has no card to stop it, and
    // stayed in the set for good (2.3.1).
    for (final id in [...next]) {
      final note = await worker.getById(id);
      if (note == null || note.deletedAt != null) next.remove(id);
    }
    await _setRinging(next);
  }

  /// Applies the **Done** presses the notification isolate left behind to the
  /// note itself, and answers which notes were settled.
  ///
  /// The preference list is a hand-off, not the fact. A button that shows no
  /// UI is handled in an isolate with no database, so the only thing it can
  /// do is leave the note id where the app will read it. This is that list's
  /// one reader: it writes [Note.reminderAckedAt] once, before either the
  /// timeline or the daily nudge looks at the note. Whichever of them runs
  /// first can no longer decide whether an answered reminder is mentioned.
  ///
  /// Idempotent: callers share one flight, and a second launch that finds the
  /// list empty has every answer already in the library.
  Future<Set<String>> settleReminderAcks() {
    final running = _ackFlight;
    if (running != null) return running;
    late final Future<Set<String>> flight;
    flight = _applyAcknowledgements().whenComplete(() {
      if (identical(_ackFlight, flight)) _ackFlight = null;
    });
    _ackFlight = flight;
    return flight;
  }

  Future<Set<String>> _applyAcknowledgements() async {
    final acknowledged = (await reminders.takeAcknowledged()).toSet();
    if (acknowledged.isEmpty) return const {};
    final at = DateTime.now().toUtc();
    final settled = <String>{};
    for (final id in acknowledged) {
      try {
        await worker.markReminderAcked(id, at);
        settled.add(id);
      } catch (error) {
        unawaited(NexCrashLog.handled('reminder.ack', error));
        // The hand-off was cleared before the write. Put this one back so the
        // next sync can make it durable instead of losing the answer.
        await NexReminderActions.requeueAcknowledged([id]);
      }
    }
    if (settled.isEmpty) return const {};
    for (final id in settled) {
      await clearAnswered(id, done: true);
    }
    // The same answer stops the card's bell, whichever consumer asked first.
    // The persisted set is edited on its own rather than through [_setRinging]:
    // at launch the notifier is still empty while this set may not be, and
    // writing the notifier over it would erase the bells that are still real.
    final persisted = _preferences.ringingNotes..removeAll(settled);
    await _preferences.setRingingNotes(persisted);
    final live = {...ringing.value}..removeAll(settled);
    if (!setEquals(live, ringing.value)) {
      ringing.value = Set.unmodifiable(live);
    }
    return settled;
  }

  /// Recurring items met with **Done** in the shade, each at the moment it
  /// was pressed. Answers how many were moved on.
  ///
  /// Only an item still waiting on the turn that rang is moved on: one that
  /// was ticked in the app since, or edited to a later time, already has.
  Future<int> applyMetFromShade() async {
    var moved = 0;
    for (final (id, at) in await reminders.takeMet()) {
      final current = (await commitments())
          .where((c) => c.id == id)
          .firstOrNull;
      if (current == null || current.paused) continue;
      if (current.dueAt.isAfter(at.add(const Duration(minutes: 1)))) continue;
      try {
        if (await markCommitmentMet(id, at: at.toLocal()) != null) moved++;
      } catch (error) {
        // The hand-off was drained before the write. A failed write must
        // not lose the button's answer, so the press goes back — exactly
        // what a failed acknowledgement already does one method up.
        unawaited(NexCrashLog.handled('commitment.met', error));
        await NexReminderActions.requeueMet([(id, at)]);
      }
    }
    return moved;
  }

  /// A note whose reminder was just tapped, or found ringing.
  Future<void> ring(String noteId) async {
    if (ringing.value.contains(noteId)) return;
    await _setRinging({...ringing.value, noteId});
  }

  /// The note was looked at: stop the bell, and take its notification out of
  /// the shade (putting back the next time of a repeating one).
  Future<void> answerRinging(String noteId) async {
    // Only a note that is ringing has a notification to take away; anything
    // else leaves the alarm queue alone.
    if (!ringing.value.contains(noteId)) return;
    await _setRinging({...ringing.value}..remove(noteId));
    final note = await worker.getById(noteId);
    await reminders.dismissShown(
      noteId,
      note == null || note.deletedAt != null ? null : note,
    );
  }

  /// **Done** was pressed in the shade while the app was running.
  ///
  /// The answer is written to the note here too, rather than left to the
  /// background isolate's hand-off: while the app is in front that button is
  /// delivered to it directly, and a durable fact that exists only when the
  /// other path happened to run is the same ordering bug in a new place.
  Future<void> acknowledgeRinging(String noteId) async {
    try {
      await worker.markReminderAcked(noteId, DateTime.now().toUtc());
    } catch (error) {
      unawaited(NexCrashLog.handled('reminder.ack', error));
      // The next sync retries what this call could not write.
      await NexReminderActions.requeueAcknowledged([noteId]);
    }
    await clearAnswered(noteId, done: true);
    // Today's plan may already be armed with a line about this reminder.
    _queueDailyNudge();
    if (!ringing.value.contains(noteId)) return;
    await _setRinging({...ringing.value}..remove(noteId));
  }

  Future<void> _setRinging(Set<String> ids) async {
    if (setEquals(ids, ringing.value)) return;
    ringing.value = Set.unmodifiable(ids);
    await _preferences.setRingingNotes(ids);
  }

  /// A "remove when done" reminder was answered (2.8.4): its note goes to
  /// Recently deleted — never further — and the timeline offers Undo
  /// through [reminderCleared]. [done] is **Done** in the shade; otherwise
  /// the card was opened and closed, which counts only once the reminder's
  /// time has come. Answers whether the note was moved.
  Future<bool> clearAnswered(
    String noteId, {
    bool done = false,
    Note? note,
  }) async {
    try {
      final current = note ?? await worker.getById(noteId);
      final due = current?.dueAt;
      if (current == null ||
          current.deletedAt != null ||
          !current.dueClears ||
          due == null ||
          (!done && due.isAfter(DateTime.now().toUtc()))) {
        return false;
      }
      await deleteNote(noteId);
      reminderCleared.value = [...reminderCleared.value, noteId];
      return true;
    } catch (error) {
      unawaited(NexCrashLog.handled('reminder.clear', error));
      return false;
    }
  }

  /// Undo for [clearAnswered]: the note comes back as an ordinary note, its
  /// spent reminder gone, so closing it again does not send it away again.
  Future<void> keepCleared(Iterable<String> noteIds) async {
    for (final id in noteIds) {
      await undelete(id);
      await setDueAt(id, null, refresh: false);
    }
    await refreshTimeline();
  }
}

extension NexPlanEdits on NexServices {
  // Ephemeral UI state belongs to this exact undo receipt only.
  static final _wasRinging = Expando<bool>();
  static final _alarmError = Expando<bool>();
  bool planAlarmFailed(PlanEdit receipt) => _alarmError[receipt] == true;

  /// Only the planner owns this undo. Do not emit reminderCleared, whose
  /// timeline action intentionally restores a note *without* its reminder.
  Future<PlanEdit?> applyPlanEdit(PlanEdit edit, {bool refresh = true}) async {
    final receipt = await _inReminderLane(() async {
      final active =
          edit is ReminderEdit &&
          edit.answered != null &&
          ringing.value.contains(edit.expected.id);
      final result = await worker.editPlan(edit);
      if (result == null) return null;
      if (active) _wasRinging[result] = true;
      var scheduled = false;
      try {
        switch (result) {
          case ReminderEdit(:final expected):
            final id = expected.id;
            if (edit is ReminderEdit && edit.answered != null) {
              if (ringing.value.contains(id)) {
                await _setRinging({...ringing.value}..remove(id));
              }
              await reminders.cancel(id);
            } else if (_wasRinging[edit] == true && !expected.isDeleted) {
              // Restore the highlight only. Never replay a past one-shot.
              await _setRinging({...ringing.value, id});
            }
            if (!expected.isDeleted &&
                (expected.dueRepeat != NoteRepeat.once ||
                    expected.reminderAckedAt == null)) {
              scheduled = true;
              final armed = await reminders.schedule(expected);
              if (NexReminders.supported &&
                  !armed &&
                  (expected.dueRepeat != NoteRepeat.once ||
                      expected.dueAt?.isAfter(DateTime.now()) == true)) {
                _alarmError[result] = true;
              }
            }
          case RecurringEdit(:final expected):
            scheduled = true;
            await reminders.scheduleCommitment(expected);
          case ArrivalEdit(:final expected):
            scheduled = true;
            await _armScheduledTimer();
            await reminders.scheduleArrival(expected);
        }
      } catch (error) {
        _alarmError[result] = true;
        // A platform alarm failure must not discard a committed receipt.
        unawaited(NexCrashLog.handled('plan.alarm', error));
      }
      if (scheduled && reminders.lastError?.isNotEmpty == true) {
        _alarmError[result] = true;
      }
      return result;
    });
    if (refresh && receipt != null) await finishPlanEdits();
    return receipt;
  }

  Future<void> finishPlanEdits() async {
    if (!_planController.isClosed) _planController.add(null);
    _queueDailyNudge();
    try {
      await refreshTimeline();
    } catch (error) {
      unawaited(NexCrashLog.handled('plan.refresh', error));
    }
  }

  Future<int> undoPlanEdits(List<PlanEdit> receipts) async {
    var restored = 0;
    for (final receipt in receipts.reversed) {
      try {
        _alarmError[receipt] = null;
        final undo = await applyPlanEdit(receipt, refresh: false);
        if (undo != null) {
          restored++;
          if (planAlarmFailed(undo)) _alarmError[receipt] = true;
        }
      } catch (error) {
        unawaited(NexCrashLog.handled('plan.undo', error));
      }
    }
    if (restored > 0) await finishPlanEdits();
    return restored;
  }
}
