part of 'notebook_screen.dart';

/// Persistence, reminder arming, and archive transitions for [_NotebookEditor].
extension _NotebookEditorSave on _NotebookEditorState {
  Future<void> _save() async {
    if (_busy) return;
    final raw = _raw;
    final issues = widget.template.validate(raw);
    if (issues.isNotEmpty) {
      _applyFormChange(() {
        _issues = issues;
        _details = true;
      });
      _revealFirstIssue(issues);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final solar = NexModuleCalendar.solarOf(context);
    await _write(() async {
      final latest = widget.record == null
          ? _seed
          : await widget.store.get(widget.kind, _id);
      if (latest == null) throw StateError('Page disappeared');
      final saved = widget.template.encode(
        widget.sharedClients ? ({...latest}..remove('person')) : latest,
        raw,
      );
      if (!widget.sharedClients &&
          widget.continueLegacyCourse &&
          widget.template.titleKey == 'person') {
        final copiedPerson = notebookMap(_initial['person']);
        final copiedId = notebookText(copiedPerson['id']);
        if (copiedId.isNotEmpty &&
            saved['person'] != null &&
            notebookClientId(notebookText(saved['person'])) ==
                notebookClientId(notebookText(copiedPerson))) {
          saved['person'] = {
            ...copiedPerson,
            ...notebookMap(saved['person']),
            'id': copiedId,
          };
        }
      }
      if (_courseId case final courseId? when courseId.isNotEmpty) {
        saved['courseId'] = courseId;
      } else if (widget.continueLegacyCourse) {
        final sourceKey = notebookCourseKey(widget.template, _initial);
        final candidateKey = notebookCourseKey(widget.template, saved);
        if (sourceKey.isNotEmpty && candidateKey == sourceKey) {
          saved.remove('courseId');
        } else {
          saved['courseId'] = _id;
        }
      }
      _recordRhythmClearMarkers(saved, latest);
      // The reminder choice is part of the record, kept in step with the
      // fields it is measured from: 'off' leaves no lead behind, and records
      // `remind: false` when turned off deliberately so later rhythm actions
      // respect that choice.
      if (_reminderChoice == 'off') {
        saved.remove('reminderLead');
        saved.remove('reminderFields');
        if (_reminderExplicitlyOff ||
            latest['remind'] == true ||
            latest['remind'] == false ||
            _seed['remind'] == true ||
            _seed['remind'] == false) {
          saved['remind'] = false;
        } else {
          saved.remove('remind');
        }
      } else {
        saved['remind'] = true;
        saved['reminderLead'] = _reminderChoice;
        if (notebookReminderDueFields(widget.template).length > 1) {
          saved['reminderFields'] = _reminderFields.toList()..sort();
        } else {
          saved.remove('reminderFields');
        }
      }
      // The touch-up rhythm (2.9.18) and record rhythm (2.9.19):
      final booking = notebookRhythmBooking(
        widget.template,
        saved,
        latest,
        DateTime.now(),
        solar: solar,
      );
      var outcome = _NotebookOutcome.saved;
      if (booking != null && saved['archived'] != true) {
        saved[booking.field] = notebookDateText(booking.day);
        saved.remove('cycleCleared');
        saved.remove('rhythmDueClearedFor');
        if (widget.template.rhythm case final rhythm?) {
          notebookRhythmLogCompletion(saved, rhythm);
        }
        outcome = _NotebookOutcome.cycle;
        if (_reminderChoice != 'off' ||
            (widget.record == null && !_reminderExplicitlyOff)) {
          saved['remind'] = true;
          saved['reminderLead'] =
              _reminderChoice == '1h' || _reminderChoice == '1d'
              ? _reminderChoice
              : 'at';
        }
      }
      if (widget.bookingClient case final client?) {
        saved['person'] = {
          ...notebookMap(client.body['person']),
          'id': client.id,
        };
      } else if (widget.sharedClients) {
        final person = notebookMap(saved['person']);
        final canonical = notebookClientId(notebookText(person));
        if (canonical.isNotEmpty) {
          final selectedId = _clientPerson['id'];
          final sameName =
              notebookClientId(notebookText(_clientPerson)) == canonical;
          final id = selectedId is String && selectedId.isNotEmpty && sameName
              ? selectedId
              : canonical;
          final linked = {if (sameName) ..._clientPerson, ...person, 'id': id};
          await ensureNotebookClient(widget.store, linked, id: id);
          saved['person'] = linked;
        } else {
          saved.remove('person');
        }
      }
      await widget.store.put(widget.kind, _id, saved);
      await _draft.clear();
      // Check if an active future manual reminder exists before arming an
      // automatic replacement so we can keep record state in sync if arming
      // fails.
      final manualAlarm = saved['remind'] == true
          ? await widget.store.get('__reminder', '${widget.kind}:$_id')
          : null;
      final manualAtRaw = manualAlarm?['at'];
      final manualAt = manualAtRaw is String
          ? DateTime.tryParse(manualAtRaw)
          : null;
      final hasActiveManual =
          manualAt != null && manualAt.isAfter(DateTime.now());
      // The reminders the page now stands for, armed from what it now is —
      // a change of date moves the ring, and a turn of "remind" off takes
      // it away, without waiting for the app to start again. A reminder
      // that cannot be armed is said in words, not left to be discovered.
      final armed = await armNotebookReminders(
        widget.store,
        widget.template,
        ModuleRecord(
          module: widget.store.module,
          kind: widget.kind,
          id: _id,
          body: saved,
          updatedAt: DateTime.now(),
        ),
        l10n,
      );
      if (!armed && saved['remind'] == true) {
        if (hasActiveManual) {
          saved['remind'] = false;
          saved.remove('reminderLead');
          await widget.store.put(widget.kind, _id, saved);
        } else if (latest['remind'] == true) {
          final previousLead = notebookText(latest['reminderLead']);
          if (previousLead.isNotEmpty) {
            saved['reminderLead'] = previousLead;
          } else {
            saved.remove('reminderLead');
          }
          await widget.store.put(widget.kind, _id, saved);
        }
        if (mounted) {
          nexShowBanner(
            context,
            message: notebookScreenStrings(context, 'reminderSetFailed'),
            kind: NexBannerKind.failed,
          );
        }
      }
      return (outcome: outcome, cycle: booking?.day);
    });
  }

  Future<void> _archive() {
    final l10n = AppLocalizations.of(context);
    return _write(() async {
      if (!await _draft.flush()) throw StateError('Could not keep the draft');
      final body = await widget.store.get(widget.kind, _id);
      if (body == null) throw StateError('Page disappeared');
      final nextArchived = body['archived'] != true;
      final updated = {...body, 'archived': nextArchived};
      await widget.store.put(widget.kind, _id, updated);
      final armed = await armNotebookReminders(
        widget.store,
        widget.template,
        ModuleRecord(
          module: widget.store.module,
          kind: widget.kind,
          id: _id,
          body: updated,
          updatedAt: DateTime.now(),
        ),
        l10n,
      );
      if (!armed && !nextArchived && updated['remind'] == true && mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'reminderSetFailed'),
          kind: NexBannerKind.failed,
        );
      }
      return (
        outcome: _seed['archived'] == true
            ? _NotebookOutcome.restored
            : _NotebookOutcome.archived,
        cycle: null,
      );
    });
  }

  Future<void> _write(Future<_NotebookSaveResult> Function() action) async {
    if (_busy) return;
    _applyFormChange(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await action();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(result);
      }
    } catch (_) {
      if (mounted) {
        _applyFormChange(() {
          _busy = false;
          _error = 'saveError';
        });
      }
    }
  }
}
