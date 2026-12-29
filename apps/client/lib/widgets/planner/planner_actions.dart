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
        final next = before.complete(now);
        final saved = next == null
            ? null
            : await services.applyPlanEdit(RecurringEdit(before, next));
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
          message: services.planAlarmFailed(saved)
              ? _alarmWarning
              : l10n.plannerRecurringUpdated,
          actionLabel: l10n.undo,
          onAction: () => unawaited(_undoEdits([saved])),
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
        final at =
            note.dueRepeat == NoteRepeat.once ||
                DateUtils.isSameDay(now, entry.at)
            ? now
            : entry.at;
        final receipt = await services.applyPlanEdit(
          ReminderEdit.done(note, at),
        );
        await _reloadCore();
        if (!mounted) return;
        if (receipt == null) {
          nexShowBanner(
            context,
            message: l10n.plannerMoveConflictChanged,
            kind: NexBannerKind.failed,
          );
          return;
        }
        nexShowBanner(
          context,
          message: services.planAlarmFailed(receipt)
              ? _alarmWarning
              : l10n.planReminderDone,
          actionLabel: l10n.undo,
          onAction: () => unawaited(_undoEdits([receipt])),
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
    }
  }

  String get _alarmWarning =>
      AppLocalizations.of(context).planAlarmUpdateFailed;
  Future<void> _undoEdits(List<PlanEdit> receipts) async {
    final count = await widget.services.undoPlanEdits(receipts);
    if (!mounted) return;
    await _reloadCore();
    if (!mounted) return;
    final alarmFailed = receipts.any(widget.services.planAlarmFailed);
    if (count == receipts.length && !alarmFailed) return;
    final expired = receipts.whereType<ArrivalEdit>().any(
      (r) => !r.target.isAfter(DateTime.now()),
    );
    final l10n = AppLocalizations.of(context);
    final fa = l10n.localeName.startsWith('fa');
    final skipped = nexDigits('${receipts.length - count}', persian: fa);
    nexShowBanner(
      context,
      kind: NexBannerKind.failed,
      message: count == receipts.length
          ? _alarmWarning
          : expired && receipts.length == 1
          ? l10n.planUndoExpired
          : receipts.length == 1
          ? l10n.plannerUndoUnavailable
          : l10n.planUndoSkipped(skipped),
    );
  }

  Future<_MoveOutcome> _applyMove(
    PlanAgendaEntry entry,
    DateTime target, {
    List<PlanEdit>? batch,
  }) async {
    if (!mounted) return _MoveOutcome.changedOrUnavailable;
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    try {
      final PlanEdit edit;
      switch (entry.kind) {
        case PlanEntryKind.recurring:
          final before = entry.commitment;
          if (before == null ||
              !entry.isNextOccurrence ||
              before.dueAt.isAtSameMomentAs(target)) {
            return _MoveOutcome.changedOrUnavailable;
          }
          edit = RecurringEdit(
            before,
            before.copyWith(
              dueAt: target,
              updatedAt: DateTime.now(),
              details: {
                ...before.details,
                'scheduledDue': before.scheduledDue.toIso8601String(),
              },
            ),
          );
        case PlanEntryKind.scheduledNote:
          final scheduled = entry.scheduledNote;
          if (scheduled == null) return _MoveOutcome.changedOrUnavailable;
          if (!target.isAfter(DateTime.now())) return _MoveOutcome.pastRejected;
          edit = ArrivalEdit(scheduled, target.toUtc());
        case PlanEntryKind.noteReminder:
          final note = entry.note;
          if (note == null) return _MoveOutcome.changedOrUnavailable;
          edit = ReminderEdit.move(note, target.toUtc());
        default:
          return _MoveOutcome.changedOrUnavailable;
      }
      final receipt = await services.applyPlanEdit(
        edit,
        refresh: batch == null,
      );
      if (receipt == null) return _MoveOutcome.changedOrUnavailable;
      if (batch != null) {
        batch.add(receipt);
      } else if (mounted) {
        nexShowBanner(
          context,
          message: services.planAlarmFailed(receipt)
              ? _alarmWarning
              : l10n.plannerConflictMoved(
                  nexReadableDate(
                    target,
                    solar: _solar,
                    persian: persian,
                    time: true,
                  ),
                ),
          actionLabel: l10n.undo,
          onAction: () => unawaited(_undoEdits([receipt])),
        );
      }
      return _MoveOutcome.moved;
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
    final services = widget.services;
    final receipts = <PlanEdit>[];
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
      final outcome = await _applyMove(entry, slot, batch: receipts);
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

    if (receipts.isNotEmpty) await services.finishPlanEdits();
    if (!mounted) return;
    await _reloadCore();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    nexShowBanner(
      context,
      message: receipts.any(services.planAlarmFailed)
          ? _alarmWarning
          : skippedCount > 0
          ? l10n.plannerOverdueSkipped(movedCount, skippedCount)
          : l10n.plannerOverdueMoved(movedCount),
      kind: receipts.isEmpty ? NexBannerKind.failed : NexBannerKind.done,
      actionLabel: receipts.isEmpty ? null : l10n.undo,
      onAction: receipts.isEmpty ? null : () => unawaited(_undoEdits(receipts)),
    );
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
