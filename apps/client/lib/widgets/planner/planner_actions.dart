part of 'plan_hub.dart';

enum _MoveOutcome { moved, changedOrUnavailable, pastRejected, failed }

extension _PlanHubActions on _PlanHubState {
  Future<void> _openInitialPlanEntry() async {
    final id = widget.initialPlanEntryId;
    if (!mounted || id == null) return;
    final prefs = widget.services.preferences;
    if (prefs.appLockEnabled && prefs.appLockClosed) return;
    final now = _now;
    final day = PlanWidgetSnapshot.day(now);
    final data = await PlanWidgetSnapshot.load(
      widget.services,
      from: day,
      until: PlanWidgetSnapshot.day(day, 1),
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final entries = buildPlanCalendarEntries(
      data,
      from: day,
      to: day,
      now: now,
    );
    final entry = entries[day]?.where((e) => e.id == id).firstOrNull;
    if (entry != null) await _openEntry(entry);
  }

  Future<void> _openMenuAction(_HubMenuAction action) async {
    switch (action) {
      case _HubMenuAction.recurring:
        await RecurringScreen.show(context, services: widget.services);
      case _HubMenuAction.scheduled:
        await Navigator.of(context).push<void>(
          NexPageRoute<void>(
            builder: (_) => ScheduledScreen(services: widget.services),
          ),
        );
      case _HubMenuAction.dailyNudge:
        await nexShowDailyNudgeSheet(
          context,
          services: widget.services,
          preferences: widget.services.preferences,
        );
    }
    if (mounted) await _reloadCore();
  }

  Future<void> _openEntry(PlanAgendaEntry entry) async {
    switch (entry.kind) {
      case PlanEntryKind.recurring:
        final c = entry.commitment;
        if (c == null) return;
        final saved = await CommitmentEditor.show(
          context,
          existing: c,
          services: widget.services,
        );
        if (saved == true && mounted) await _reloadCore();
      case PlanEntryKind.scheduledNote:
        final s = entry.scheduledNote;
        if (s == null) return;
        final changed = await nexShowScheduledNoteSheet(
          context,
          services: widget.services,
          note: s,
        );
        if (changed && mounted) await _reloadCore();
      case PlanEntryKind.noteReminder:
      case PlanEntryKind.archiveReturn:
        final n = entry.note;
        if (n == null) return;
        await nexOpenPlanNote(context, services: widget.services, note: n);
        if (mounted) await _reloadCore();
      case PlanEntryKind.dailyNudge:
        await nexShowDailyNudgeSheet(
          context,
          services: widget.services,
          preferences: widget.services.preferences,
        );
      case PlanEntryKind.loanDue:
        break;
      case PlanEntryKind.moduleDue:
        final due = entry.moduleDue;
        if (due == null) return;
        await nexOpenModuleNotification(
          context,
          target: NexModuleTarget(
            due.moduleId,
            kind: due.recordKind,
            id: due.recordId,
          ),
          services: widget.services,
          preferences: widget.services.preferences,
        );
    }
  }

  Future<void> _openPrivateGroup(PlanPrivateGroup group) async {
    final mod = nexModulesById[group.moduleId];
    if (mod is NexStoredModule) {
      await nexShowModulePeek(
        context,
        module: mod,
        services: widget.services,
        preferences: widget.services.preferences,
      );
    }
  }

  Future<void> _openQuickAdd({TimeOfDay? presetTime}) async {
    final now = _now;
    final defaultTime =
        presetTime ??
        (DateUtils.isSameDay(_selected, now)
            ? TimeOfDay(hour: (now.hour + 1).clamp(8, 22), minute: 0)
            : const TimeOfDay(hour: 10, minute: 0));
    final result = await nexShowPlannerQuickAddSheet(
      context,
      initialDate: _selected,
      initialTime: defaultTime,
      solar: _solar,
      now: now,
    );
    if (result == null || !mounted || _working) return;
    _working = true;
    try {
      final services = widget.services;
      final when = result.when;
      var savedOk = false;
      switch (result.kind) {
        case PlannerQuickAddKind.reminder:
          final note = await services.captureText(result.title);
          if (note != null) {
            await services.setDueAt(
              note.id,
              when.toUtc(),
              repeat: result.repeat,
            );
            savedOk = true;
          }
        case PlannerQuickAddKind.recurring:
          final id = 'plan-${DateTime.now().microsecondsSinceEpoch}';
          final stamp = DateTime.now();
          await services.saveCommitment(
            NexCommitment(
              id: id,
              title: result.title,
              cadence: result.cadence,
              every: 1,
              dueAt: when,
              lead: Duration.zero,
              createdAt: stamp,
              updatedAt: stamp,
            ),
          );
          savedOk = true;
        case PlannerQuickAddKind.scheduledNote:
          if (!when.isAfter(DateTime.now())) {
            if (mounted) {
              nexShowBanner(
                context,
                message: AppLocalizations.of(context).remindPast,
                kind: NexBannerKind.failed,
              );
            }
            return;
          }
          final note = await services.captureText(result.title);
          if (note != null) {
            final scheduled = await services.scheduleNote(
              note.id,
              when.toUtc(),
            );
            if (scheduled != null) {
              savedOk = true;
            } else {
              // Avoid leaving an unscheduled stray note behind.
              await services.deleteNote(note.id);
            }
          }
      }
      if (!mounted) return;
      if (!savedOk) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).plannerQuickAddFailed,
          kind: NexBannerKind.failed,
        );
        return;
      }
      // Keep the ribbon aligned when quick add chooses a date outside the
      // current rolling window. _reloadCore below also refreshes this range.
      _selectDay(when, ensureNotes: false);
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).plannerQuickAddSaved,
      );
      await _reloadCore();
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).plannerQuickAddFailed,
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      _working = false;
    }
  }

  Future<void> _toggleDone(PlanAgendaEntry entry) async {
    if (_working) return;
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final now = _now;

    if (entry.kind == PlanEntryKind.recurring &&
        entry.isNextOccurrence &&
        entry.commitment != null) {
      final before = entry.commitment!;
      if (!before.canComplete(now)) {
        nexShowBanner(
          context,
          message: l10n.plannerDoneOpens(
            nexDueExact(
              context,
              before.completionOpensAt,
              solarCalendar: _solar,
            ),
          ),
        );
        return;
      }
      _working = true;
      try {
        final saved = await services.markCommitmentMet(before.id, at: now);
        await _reloadCore();
        if (!mounted) return;
        if (saved == null) {
          nexShowBanner(
            context,
            message: l10n.plannerMoveConflictChanged,
            kind: NexBannerKind.failed,
          );
          return;
        }
        nexShowBanner(
          context,
          message: l10n.plannerRecurringUpdated,
          actionLabel: l10n.undo,
          onAction: () => unawaited(_restoreCommitment(before, saved.rev)),
        );
      } catch (_) {
        if (mounted) {
          nexShowBanner(
            context,
            message: l10n.plannerQuickAddFailed,
            kind: NexBannerKind.failed,
          );
        }
      } finally {
        _working = false;
      }
      return;
    }

    if (entry.kind == PlanEntryKind.noteReminder && entry.note != null) {
      final note = entry.note!;
      _working = true;
      try {
        await services.worker.markReminderAcked(note.id, now.toUtc());
        if (note.dueRepeat == NoteRepeat.once) {
          await services.reminders.cancel(note.id);
        }
        if (note.dueClears) {
          await services.clearAnswered(note.id, done: true, note: note);
        }
        await services.refreshTimeline();
        await _reloadCore();
        if (!mounted) return;
        nexShowBanner(context, message: l10n.planReminderDone);
      } catch (_) {
        if (mounted) {
          nexShowBanner(
            context,
            message: l10n.plannerQuickAddFailed,
            kind: NexBannerKind.failed,
          );
        }
      } finally {
        _working = false;
      }
    }
  }

  void _sayUndoUnavailable() {
    if (!mounted) return;
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).plannerUndoUnavailable,
      kind: NexBannerKind.failed,
    );
  }

  Future<void> _restoreCommitment(NexCommitment before, int expectedRev) async {
    try {
      final latest = (await widget.services.commitments())
          .where((c) => c.id == before.id)
          .firstOrNull;
      if (latest == null || latest.rev != expectedRev) {
        _sayUndoUnavailable();
        return;
      }
      await widget.services.saveCommitment(
        NexCommitment(
          id: before.id,
          title: before.title,
          cadence: before.cadence,
          every: before.every,
          dueAt: before.dueAt,
          createdAt: before.createdAt,
          updatedAt: DateTime.now(),
          lead: before.lead,
          windowStart: before.windowStart,
          windowEnd: before.windowEnd,
          lastMetAt: before.lastMetAt,
          metToday: before.metToday,
          metTodayOn: before.metTodayOn,
          paused: before.paused,
          notify: before.notify,
          details: before.details,
          rev: latest.rev + 1,
        ),
      );
      await _reloadCore();
    } catch (_) {
      _sayUndoUnavailable();
    }
  }

  Future<void> _restoreScheduled(
    String id,
    DateTime previousAt,
    DateTime movedTo,
  ) async {
    try {
      final current = (await widget.services.scheduledNotes())
          .where((s) => s.id == id)
          .firstOrNull;
      if (current == null ||
          current.releaseAt.toUtc() != movedTo.toUtc() ||
          !previousAt.toUtc().isAfter(DateTime.now().toUtc())) {
        _sayUndoUnavailable();
        return;
      }
      final ok = await widget.services.rescheduleNote(id, previousAt.toUtc());
      if (!ok) {
        _sayUndoUnavailable();
        return;
      }
      await _reloadCore();
    } catch (_) {
      _sayUndoUnavailable();
    }
  }

  Future<void> _restoreReminder(
    String id,
    DateTime previousAt,
    DateTime movedTo,
    NoteRepeat repeat,
    bool clears,
  ) async {
    try {
      final current = await widget.services.worker.getById(id);
      if (current == null ||
          current.isDeleted ||
          current.dueAt?.toUtc() != movedTo.toUtc()) {
        _sayUndoUnavailable();
        return;
      }
      await widget.services.setDueAt(
        id,
        previousAt.toUtc(),
        repeat: repeat,
        clears: clears,
      );
      await _reloadCore();
    } catch (_) {
      _sayUndoUnavailable();
    }
  }

  /// Applies a user-confirmed move after re-reading the record to guard
  /// against concurrent edits, sensitivity changes, and failed writes.
  Future<_MoveOutcome> _applyMove(
    PlanAgendaEntry entry,
    DateTime target, {
    bool showBanner = true,
  }) async {
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final previousAt = entry.at;

    try {
      switch (entry.kind) {
        case PlanEntryKind.recurring:
          final before = entry.commitment;
          if (before == null || !entry.isNextOccurrence) {
            return _MoveOutcome.changedOrUnavailable;
          }
          final latest = (await services.commitments())
              .where((c) => c.id == before.id)
              .firstOrNull;
          if (latest == null || latest.paused || latest.rev != before.rev) {
            return _MoveOutcome.changedOrUnavailable;
          }
          final saved = await services.saveCommitment(
            latest.copyWith(
              dueAt: target,
              updatedAt: DateTime.now(),
              details: {
                ...latest.details,
                'scheduledDue': latest.scheduledDue.toIso8601String(),
              },
            ),
          );
          if (showBanner && mounted) {
            nexShowBanner(
              context,
              message: l10n.plannerConflictMoved(
                nexReadableDate(
                  target,
                  solar: _solar,
                  persian: persian,
                  time: true,
                ),
              ),
              actionLabel: l10n.undo,
              onAction: () => unawaited(_restoreCommitment(latest, saved.rev)),
            );
          }
          return _MoveOutcome.moved;

        case PlanEntryKind.scheduledNote:
          final s = entry.scheduledNote;
          if (s == null) return _MoveOutcome.changedOrUnavailable;
          if (!target.isAfter(DateTime.now())) {
            return _MoveOutcome.pastRejected;
          }
          final latest = (await services.scheduledNotes())
              .where((x) => x.id == s.id)
              .firstOrNull;
          if (latest == null ||
              latest.releaseAt.toUtc() != s.releaseAt.toUtc()) {
            return _MoveOutcome.changedOrUnavailable;
          }
          final moved = await services.rescheduleNote(s.id, target.toUtc());
          if (!moved) return _MoveOutcome.failed;
          if (showBanner && mounted) {
            nexShowBanner(
              context,
              message: l10n.plannerConflictMoved(
                nexReadableDate(
                  target,
                  solar: _solar,
                  persian: persian,
                  time: true,
                ),
              ),
              actionLabel: l10n.undo,
              onAction: () =>
                  unawaited(_restoreScheduled(s.id, previousAt, target)),
            );
          }
          return _MoveOutcome.moved;

        case PlanEntryKind.noteReminder:
          final n = entry.note;
          if (n == null) return _MoveOutcome.changedOrUnavailable;
          final latest = await services.worker.getById(n.id);
          if (latest == null ||
              latest.isDeleted ||
              latest.dueAt?.toUtc() != n.dueAt?.toUtc() ||
              latest.dueRepeat != n.dueRepeat ||
              latest.reminderAckedAt != n.reminderAckedAt) {
            return _MoveOutcome.changedOrUnavailable;
          }
          await services.setDueAt(
            n.id,
            target.toUtc(),
            repeat: latest.dueRepeat,
            clears: latest.dueClears,
          );
          if (showBanner && mounted) {
            nexShowBanner(
              context,
              message: l10n.plannerConflictMoved(
                nexReadableDate(
                  target,
                  solar: _solar,
                  persian: persian,
                  time: true,
                ),
              ),
              actionLabel: l10n.undo,
              onAction: () => unawaited(
                _restoreReminder(
                  n.id,
                  previousAt,
                  target,
                  latest.dueRepeat,
                  latest.dueClears,
                ),
              ),
            );
          }
          return _MoveOutcome.moved;

        case PlanEntryKind.archiveReturn:
        case PlanEntryKind.dailyNudge:
        case PlanEntryKind.loanDue:
        case PlanEntryKind.moduleDue:
          return _MoveOutcome.changedOrUnavailable;
      }
    } catch (_) {
      return _MoveOutcome.failed;
    }
  }

  Future<void> _moveSingleAndReport(
    PlanAgendaEntry entry,
    DateTime target,
  ) async {
    final outcome = await _applyMove(entry, target);
    await _reloadCore();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    switch (outcome) {
      case _MoveOutcome.moved:
        return;
      case _MoveOutcome.changedOrUnavailable:
        nexShowBanner(
          context,
          message: l10n.plannerMoveConflictChanged,
          kind: NexBannerKind.failed,
        );
      case _MoveOutcome.pastRejected:
        nexShowBanner(
          context,
          message: l10n.remindPast,
          kind: NexBannerKind.failed,
        );
      case _MoveOutcome.failed:
        nexShowBanner(
          context,
          message: l10n.plannerQuickAddFailed,
          kind: NexBannerKind.failed,
        );
    }
  }

  Future<void> _moveEntryFlow(
    PlanAgendaEntry entry,
    List<PlanAgendaEntry> dayEntries,
  ) async {
    if (!canMoveEntryIndividually(entry)) return;
    final target = await nexShowPlannerRescheduleSheet(
      context,
      entry: entry,
      selectedDayEntries: dayEntries,
      now: _now,
      solar: _solar,
    );
    if (target == null || !mounted) return;
    await _moveSingleAndReport(entry, target);
  }

  Future<void> _bulkMoveOverdue(
    List<PlanAgendaEntry> entries, {
    required bool toTomorrow,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) async {
    // Defense in depth: re-check sensitivity and mutability before moving.
    final safe = [
      for (final e in entries)
        if (canRescheduleInBulk(e)) e,
    ];
    if (safe.isEmpty) return;

    final targetDay = toTomorrow
        ? DateTime(_today.year, _today.month, _today.day + 1)
        : _today;
    final occupied = List<PlanAgendaEntry>.of(byDay[targetDay] ?? const []);
    var movedCount = 0;
    var skippedCount = entries.length - safe.length;

    for (final entry in safe) {
      final after = toTomorrow
          ? DateTime(targetDay.year, targetDay.month, targetDay.day, 9)
          : _now.add(const Duration(minutes: 15));
      final slot = planFindFirstFreeSlot(
        occupied,
        day: targetDay,
        after: after,
      );
      // Never invent a past or conflicting fallback time when a day is full.
      if (slot == null ||
          (entry.kind == PlanEntryKind.scheduledNote &&
              !slot.isAfter(DateTime.now()))) {
        skippedCount++;
        continue;
      }
      final outcome = await _applyMove(entry, slot, showBanner: false);
      if (outcome == _MoveOutcome.moved) {
        occupied.add(
          PlanAgendaEntry(
            id: 'reserved:${entry.id}',
            kind: entry.kind,
            at: slot,
            title: '',
          ),
        );
        movedCount++;
      } else {
        skippedCount++;
      }
    }

    await _reloadCore();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    if (movedCount == 0 && skippedCount > 0) {
      nexShowBanner(
        context,
        message: l10n.plannerOverdueSkipped(0, skippedCount),
        kind: NexBannerKind.failed,
      );
    } else if (skippedCount > 0) {
      nexShowBanner(
        context,
        message: l10n.plannerOverdueSkipped(movedCount, skippedCount),
      );
    } else if (movedCount > 0) {
      nexShowBanner(context, message: l10n.plannerOverdueMoved(movedCount));
    }
  }

  Future<void> _openMonthSheet(
    List<PlanModuleDue> moduleDues,
    Map<DateTime, List<PlanAgendaEntry>> byDay,
  ) async {
    final l10n = AppLocalizations.of(context);
    final picked = await nexShowPlannerMonthSheet(
      context,
      selectedDay: _selected,
      today: _today,
      solar: _solar,
      showSecondary: _showSecondary,
      byDay: byDay,
      loadMonth: (from, to) async {
        final (notes, monthModuleDues) = await (
          widget.services.planNotes(
            from,
            DateTime(to.year, to.month, to.day + 1),
          ),
          nexLoadPlanModuleDues(
            widget.services,
            l10n,
            from: from,
            to: to,
            now: _now,
          ),
        ).wait;
        return buildPlanCalendarEntries(
          PlanCalendarData(
            commitments: _commitments,
            moduleDues: monthModuleDues,
            scheduledNotes: _scheduledNotes,
            reminderNotes: notes,
            archiveReturns: notes,
            dailyNudgeEnabled: widget.services.preferences.dailyNudge,
            dailyNudgeMinutes: widget.services.preferences.dailyNudgeMinutes,
          ),
          from: from,
          to: to,
          now: _now,
        );
      },
    );
    if (picked != null && mounted) {
      if (DateUtils.isSameDay(picked, _today)) {
        _jumpToday();
      } else {
        _selectDay(picked, ribbonStart: _offsetDay(picked, -3));
      }
    }
  }
}
