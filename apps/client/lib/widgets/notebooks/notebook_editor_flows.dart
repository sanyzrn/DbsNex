part of 'notebook_screen.dart';

/// The one-tap flows a record offers (2.9.18–2.9.19): the repeat of a visit
/// with its craft carried, the week of housekeeping copied on, the next
/// session of a course booked, and the completion of a maintenance rhythm —
/// each a separate page of its own, written through the form's own values,
/// never around them. An extension on the editor's state, so the flows and
/// the form share one family.
extension _NotebookEditorFlows on _NotebookEditorState {
  /// The optional part of a booking: the suitable fields of the last visit,
  /// offered once and never forced. The date, the amounts, the photos, the
  /// reminder and the archive state of the old visit are never among them —
  /// a new appointment starts on its own day.
  Map<String, Object?> _repeatVisitDetails(Map<String, Object?> source) => {
    for (final field in _fields)
      if (widget.template.repeatVisitFields!.contains(field.key) &&
          source[field.key] != null)
        field.key: field.input == NotebookInput.rows
            ? [
                for (final row in notebookRows(source[field.key]))
                  {
                    for (final column in field.columns)
                      if (row.containsKey(column.key))
                        column.key: row[column.key],
                  },
              ]
            : source[field.key],
  };

  void _usePreviousDetails() {
    final previous = widget.previousVisit;
    if (previous == null || widget.template.repeatVisitFields == null) return;
    _applyFormChange(() {
      _usedPreviousDetails = true;
      _details = true;
      for (final entry in _repeatVisitDetails(previous).entries) {
        if (_controllers[entry.key] case final controller?) {
          controller.text = notebookText(entry.value);
        } else {
          _values[entry.key] = entry.value;
        }
      }
      _draft.changed();
    });
  }

  Future<void> _copyVisit() async {
    final person = notebookMap(_seed['person']);
    final savedId = person['id'];
    final clientId = savedId is String && savedId.isNotEmpty
        ? savedId
        : notebookClientId(notebookText(_seed['person']));
    final client = widget.clients
        .where((row) => row.id == clientId)
        .firstOrNull;
    final copy = <String, Object?>{
      ..._repeatVisitDetails(_seed),
      'person': {
        ...person,
        ...notebookMap(client?.body['person']),
        'name': notebookText(client?.body['person'] ?? _seed['person']),
        'id': clientId,
      },
    };
    await _notebookPush<void>(
      context,
      _NotebookEditor(
        store: widget.store,
        template: widget.template,
        kind: widget.kind,
        clients: widget.clients,
        sharedClients: true,
        copy: copy,
        copyFrom: _id,
      ),
    );
  }

  Future<void> _copyWeek() async {
    final raw = _raw;
    final week = notebookDay(raw['week']) ?? DateTime.now();
    final next = DateTime(week.year, week.month, week.day + 7);
    final copy = {
      ...raw,
      'week': notebookDateText(next),
      'tasks': [
        for (final row in notebookRows(raw['tasks']))
          {
            ...row,
            'done': null,
            if (notebookDay(row['target']) case final day?)
              'target': notebookDateText(
                DateTime(day.year, day.month, day.day + 7),
              ),
            if (row['done'] is List && (row['done'] as List).contains('done'))
              'last': row['target'],
          },
      ],
    };
    await _notebookPush<void>(
      context,
      _NotebookEditor(
        store: widget.store,
        template: widget.template,
        kind: widget.kind,
        clients: widget.clients,
        sharedClients: widget.sharedClients,
        copy: copy,
        copyFrom: _id,
      ),
    );
  }

  /// The completion of a record's own rhythm (2.9.19), in one tap: the work
  /// is logged as done today — the day it was done is written into the
  /// record, the history gains its row, and the next due day is the rhythm's
  /// own arithmetic from today. All of it through the form's own values, so
  /// the person reads back what was written before saving it; the day is
  /// still theirs to correct, and the save re-books and re-arms from
  /// whatever the record then says.
  void _rhythmDone() {
    final rhythm = widget.template.rhythm;
    if (rhythm == null || _busy) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final solar = NexModuleCalendar.solarOf(context);
    final every = notebookWholeRial(
      notebookText(_raw[rhythm.every]),
      money: false,
    );
    final next = every == null || every < 1
        ? null
        : notebookRhythmAdvance(
            today,
            every,
            notebookText(_raw[rhythm.unit]),
            solar: solar,
          );
    _applyFormChange(() {
      _controllers[rhythm.from]?.text = notebookDateText(today);
      if (next != null) {
        _controllers[rhythm.due]?.text = notebookDateText(next);
      }
      final rows = [...notebookRows(_values[rhythm.log] ?? _seed[rhythm.log])];
      if (!rows.any((row) => notebookDay(row[rhythm.logDate]) == today)) {
        _values[rhythm.log] = [
          ...rows,
          {rhythm.logDate: notebookDateText(today)},
        ];
        _rowsRevision++;
      }
      // A completion asks for its own next turn — unless the person
      // deliberately turned reminders off on this record.
      if (_reminderChoice == 'off' && !_reminderExplicitlyOff) {
        _reminderChoice = 'at';
      }
      _details = true;
      _draft.changed();
    });
    nexShowBanner(
      context,
      message: notebookScreenStrings(context, 'rhythmDoneMarked'),
    );
  }

  /// The next session of the course this record belongs to (2.9.19): the
  /// student or group already written in, the craft of this one carried —
  /// the skill, the level, the subject — and the day already suggested: the
  /// next date the record names, a week on otherwise. A session of its own,
  /// like the salon's one-tap repeat: the attendance, the homework and the
  /// notes of this one stay this one's.
  Future<void> _copySession() async {
    final template = widget.template;
    final day = notebookDay(_seed[template.dateKey]) ?? DateTime.now();
    DateTime? next;
    for (final field in template.fields) {
      if (!field.due) continue;
      final candidate = notebookDay(_seed[field.key]);
      if (candidate == null || candidate.isBefore(day)) continue;
      if (next == null || candidate.isBefore(next)) next = candidate;
    }
    next ??= DateTime(day.year, day.month, day.day + 7);
    final courseId = notebookText(_seed['courseId']);
    final hasProgramField = _fields.any(
      (field) => field.key == 'programSessions',
    );
    final copy = {
      ..._repeatVisitDetails(_seed),
      template.titleKey: _seed[template.titleKey],
      template.dateKey!: notebookDateText(next),
      if (courseId.isNotEmpty) 'courseId': courseId,
      if (hasProgramField && _seed['programSessions'] != null)
        'programSessions': _seed['programSessions'],
    };
    await _notebookPush<void>(
      context,
      _NotebookEditor(
        store: widget.store,
        template: template,
        kind: widget.kind,
        clients: widget.clients,
        sharedClients: widget.sharedClients,
        copy: copy,
        copyFrom: _id,
        continueLegacyCourse: courseId.isEmpty,
      ),
    );
  }

  /// Tracks deliberate clears of follow-up / maintenance due dates so
  /// reopening and re-saving does not resurrect a date the person cleared,
  /// while preserving first-time automatic suggestions.
  void _recordRhythmClearMarkers(
    Map<String, Object?> saved,
    Map<String, Object?> latest,
  ) {
    if (widget.template.cycle case final cycle?) {
      if (saved.containsKey(cycle.field)) {
        saved.remove('cycleCleared');
      } else if (latest.containsKey(cycle.field) ||
          _seed.containsKey(cycle.field)) {
        saved['cycleCleared'] = true;
      }
    }
    if (widget.template.rhythm case final rhythm?) {
      final done = notebookDay(saved[rhythm.from]);
      if (saved.containsKey(rhythm.due)) {
        saved.remove('rhythmDueClearedFor');
      } else if (done != null &&
          (latest.containsKey(rhythm.due) || _seed.containsKey(rhythm.due)) &&
          (notebookDay(latest[rhythm.from]) == done ||
              notebookDay(_seed[rhythm.from]) == done)) {
        saved['rhythmDueClearedFor'] = notebookDateText(done);
      } else if (done != null &&
          notebookDay(saved['rhythmDueClearedFor']) != done) {
        saved.remove('rhythmDueClearedFor');
      }
    }
  }

  /// Disarms automatic lead reminders when the person sets a custom one-time
  /// alarm so one page never rings twice.
  Future<void> _onCustomReminderSet(DateTime _) async {
    final hadAuto = _reminderChoice != 'off' || _seed['remind'] == true;
    if (mounted) {
      _applyFormChange(() {
        _reminderChoice = 'off';
        _reminderExplicitlyOff = true;
      });
      _draft.changed();
    }
    if (!hadAuto) return;
    for (final lead in NotebookReminderLead.values) {
      await widget.store.clearReminder(
        notebookReminderKey(_id, lead, kind: widget.kind),
      );
    }
    if (!mounted || _busy) return;
    final latest = await widget.store.get(widget.kind, _id);
    if (!mounted || _busy) return;
    if (latest != null && latest['remind'] == true) {
      final updated = {...latest}
        ..['remind'] = false
        ..remove('reminderLead');
      await widget.store.put(widget.kind, _id, updated);
    }
    if (mounted) {
      nexShowBanner(
        context,
        message: notebookScreenStrings(context, 'reminderCustomReplacedAuto'),
      );
    }
  }
}
