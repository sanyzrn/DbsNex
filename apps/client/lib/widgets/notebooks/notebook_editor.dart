part of 'notebook_screen.dart';

class _NotebookEditor extends StatefulWidget {
  const _NotebookEditor({
    required this.store,
    required this.template,
    required this.kind,
    required this.clients,
    required this.sharedClients,
    this.record,
    this.copy,
    this.copyFrom,
    this.continueLegacyCourse = false,
    this.bookingClient,
    this.previousVisit,
    this.siblings = const [],
  });

  final NexModuleStore store;
  final NotebookTemplate template;
  final String kind;
  final List<ModuleRecord> clients;
  final bool sharedClients;
  final ModuleRecord? record;
  final Map<String, Object?>? copy;
  final String? copyFrom;
  final bool continueLegacyCourse;

  /// Opened from a client's history as the next appointment: a separate
  /// record of its own, the customer already selected, and the words of a
  /// booking rather than of an edit.
  final ModuleRecord? bookingClient;
  bool get booking => bookingClient != null;

  /// The latest visit of the same customer, for the optional "use details
  /// from previous visit". Nothing of it is copied until the person asks.
  final Map<String, Object?>? previousVisit;

  /// The other records of this notebook, so the head of a saved page can
  /// recall the visit before it. Read-only: nothing here is copied unless
  /// the person asks for it.
  final List<ModuleRecord> siblings;

  @override
  State<_NotebookEditor> createState() => _NotebookEditorState();
}

class _NotebookEditorState extends State<_NotebookEditor> {
  late final _seed = widget.record?.body ?? const <String, Object?>{};
  late final _initial = () {
    final base = widget.copy ?? _seed;
    final person = widget.bookingClient?.body['person'];
    return person == null ? base : {...base, 'person': person};
  }();
  // The form the person arranged: hidden fields stay in the template —
  // their values ride along in the record — but the editor neither shows
  // nor edits them, and a save leaves them exactly as they were.
  late final _fields = [
    for (final field in widget.template.fields)
      if (!field.hidden) field,
  ];
  late final _draft = NexModuleFormDraft(
    widget.store,
    _draftKey,
    widget.bookingClient == null
        ? _seed
        : {
            'bookingClientId': widget.bookingClient!.id,
            'template': widget.template.key,
          },
    _controllers,
    () => {
      ..._draftValues(),
      'recordId': _id,
      if (widget.sharedClients) 'clientPerson': _clientPerson,
      'usedPreviousDetails': _usedPreviousDetails,
      'reminderChoice': _reminderChoice,
      'reminderExplicitlyOff': _reminderExplicitlyOff,
      if (_courseId != null) 'courseId': _courseId,
    },
    snapshotText: _draftDateText,
    ignoredBaseFields: widget.record == null ? const {} : const {'archived'},
  );

  /// The day a draft compares, not the way a field happens to spell it. The
  /// date field shows the same day on the app's calendar (2.9.14): opening a
  /// page on the Jalali calendar rewrites every seeded or saved date into
  /// «۱۴۰۵/۰۹/۱۷» on its first frame. That rewrite is not an edit, and a
  /// draft written for it would make an untouched visit come back as if the
  /// person had typed something.
  String _draftDateText(String key, String text) {
    if (!_fields.any(
      (field) => field.key == key && field.input == NotebookInput.date,
    )) {
      return text;
    }
    final day = notebookDay(text);
    return day == null ? text : notebookDateText(day);
  }

  Object? _draftDateValue(Object? value) {
    final day = notebookDay(value);
    return day == null ? value : notebookDateText(day);
  }

  /// The values a draft keeps, with every dated row column read as the day it
  /// is rather than the way the calendar currently spells it. [snapshotText]
  /// covers the fields with controllers; rows live in [_values].
  Map<String, Object?> _draftValues() {
    final values = <String, Object?>{..._values};
    for (final field in _fields) {
      if (!values.containsKey(field.key)) continue;
      if (field.input == NotebookInput.date) {
        values[field.key] = _draftDateValue(values[field.key]);
      } else if (field.input == NotebookInput.rows) {
        values[field.key] = [
          for (final row in notebookRows(values[field.key]))
            {
              ...row,
              for (final column in field.columns)
                if (column.input == NotebookInput.date &&
                    row.containsKey(column.key))
                  column.key: _draftDateValue(row[column.key]),
            },
        ];
      }
    }
    return values;
  }

  String get _draftKey {
    final kind = widget.kind;
    if (widget.record case final record?) return '$kind:${record.id}';
    final template = widget.template.key;
    if (widget.bookingClient case final client?) {
      return '$kind:$template:booking:${Uri.encodeComponent(client.id)}:new';
    }
    final from = widget.copyFrom;
    return '$kind:$template:${from == null ? '' : 'copy:$from:'}new';
  }

  final _controllers = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  late var _clientPerson = notebookMap(_initial['person']);
  late String _id = widget.record?.id ?? widget.store.newId();
  late String? _courseId = () {
    final existing = notebookText(_initial['courseId']);
    if (existing.isNotEmpty) return existing;
    if (widget.continueLegacyCourse) return null;
    // Brand-new sessions in a course template receive their own course ID so
    // repeat courses for the same student and different students sharing a
    // name never mix. Existing legacy sessions stay without a course ID so we
    // never guess which course they belong to.
    if (widget.record == null &&
        notebookFamilyOf(widget.store.module) == NotebookFamily.sessions &&
        _hasCourse) {
      return _id;
    }
    return null;
  }();
  Map<String, NotebookWords> _issues = {};
  bool _busy = false;
  bool _loading = true;
  bool _details = false;
  bool _usedPreviousDetails = false;
  int _rowsRevision = 0;
  String? _error;

  /// The reminder this record stands for, as the person chose to hear about
  /// it — 'off', or one of the lead keys. Part of the record from the save
  /// on: the choice is written with everything else and armed with it, so
  /// the reminder is always what the record now says.
  late String _reminderChoice = _seed['remind'] == true
      ? (notebookText(_seed['reminderLead']) == '1h' ||
                notebookText(_seed['reminderLead']) == '1d'
            ? notebookText(_seed['reminderLead'])
            : 'at')
      : 'off';

  /// True when the person deliberately turned reminders off (either saved
  /// as `remind: false` or tapped Off during this edit), so "Done today" or
  /// rhythm booking never silently re-enables a reminder they turned off.
  late bool _reminderExplicitlyOff = _seed['remind'] == false;

  /// Whether this notebook's form can carry a reminder at all — a day to
  /// ring on. A journal of numbered sessions or a blank personal notebook
  /// with no date field has nothing to remind about, and the section stays
  /// out rather than promising what cannot ring.
  bool get _canRemind =>
      notebookReminderMoment(widget.template, _initial) != null ||
      widget.template.fields.any(
        (field) => field.input == NotebookInput.date || field.due,
      );

  bool get _hasMoney =>
      widget.template.fields.any((field) => field.input == NotebookInput.money);

  bool get _visitNotebook => widget.sharedClients;

  /// Whether this notebook's records run in an identified course — the
  /// person or group its title names — with a craft worth carrying, so the
  /// "book the next session" flow is offered on it.
  bool get _hasCourse =>
      const ['person', 'group'].contains(widget.template.titleKey) &&
      widget.template.repeatVisitFields != null;

  bool _hasController(NotebookField field) => !const {
    NotebookInput.choice,
    NotebookInput.rows,
    NotebookInput.checks,
  }.contains(field.input);

  Map<String, Object?> get _raw => {
    ..._values,
    for (final entry in _controllers.entries) entry.key: entry.value.text,
  };

  @override
  void initState() {
    super.initState();
    for (final field in _fields) {
      final value = _initial[field.key];
      if (_hasController(field)) {
        final day = notebookDay(value);
        final text = day != null && field.input == NotebookInput.date
            ? notebookDateText(day)
            : widget.record == null &&
                  field.required &&
                  field.input == NotebookInput.date
            ? notebookDateText(DateTime.now())
            : notebookText(value);
        _controllers[field.key] = field.input == NotebookInput.money
            ? NexMoneyController(text: text)
            : TextEditingController(text: text);
      } else {
        _values[field.key] = value;
      }
    }
    unawaited(_load());
  }

  Future<void> _load() async {
    final restored = await _draft.load();
    if (!mounted) return;
    if (_draft.loadFailed) {
      setState(() => _loading = false);
      return;
    }
    if (restored != null) {
      _draft.apply(
        widget.booking ? ({...restored}..remove('person')) : restored,
      );
      for (final key in _values.keys.toList()) {
        if (restored.containsKey(key)) _values[key] = restored[key];
      }
      if (restored['recordId'] case final String id
          when widget.record == null && id.isNotEmpty) {
        _id = id;
      }
      if (widget.sharedClients &&
          !widget.booking &&
          restored.containsKey('clientPerson')) {
        _clientPerson = notebookMap(restored['clientPerson']);
      }
      _usedPreviousDetails = restored['usedPreviousDetails'] == true;
      if (restored['reminderChoice'] case final String choice
          when const {'off', 'at', '1h', '1d'}.contains(choice)) {
        _reminderChoice = choice;
      }
      if (restored['reminderExplicitlyOff'] is bool) {
        _reminderExplicitlyOff = restored['reminderExplicitlyOff'] == true;
      }
      if (restored['courseId'] case final String courseId
          when widget.record == null && courseId.isNotEmpty) {
        _courseId = courseId;
      }
      _details = true;
    }
    // The values on screen now are the baseline: the calendar settling a
    // date into its own spelling is not an edit. A copy is written once, on
    // purpose, because its values are not the ones any record already holds.
    _draft.resume(markCurrentAsClean: widget.copy == null);
    if (widget.copy != null) _draft.changed();
    setState(() => _loading = false);
  }

  void _retryDraft() {
    setState(() => _loading = true);
    unawaited(_load());
  }

  @override
  void dispose() {
    _draft.close();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _visible(NotebookField field) => widget.template.shows(field, _raw);

  bool _primary(NotebookField field) =>
      field.required ||
      field.featured ||
      field.key == widget.template.statusKey ||
      field.key == widget.template.titleKey;

  Future<void> _save() async {
    if (_busy) return;
    final raw = _raw;
    final issues = widget.template.validate(raw);
    if (issues.isNotEmpty) {
      setState(() {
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
      final manualAt = manualAtRaw is String ? DateTime.tryParse(manualAtRaw) : null;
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

  final _anchors = <String, GlobalKey>{};

  /// Runs one change to the form's own values and repaints with it — the
  /// hook the quick log (2.9.18) writes its row through, kept on the state
  /// itself because a repaint is the state's own to give.
  void _applyFormChange(VoidCallback change) => setState(change);

  void _revealPayments() {
    if (_busy) return;
    final opening = NexMotion.of(context, NexMotion.standard);
    setState(() => _details = true);
    _scrollToPaymentsAfterOpening(opening);
  }

  /// Brings the first field that needs attention into view and gives it the
  /// keyboard's focus path, however far down the form or deep in the optional
  /// details it is. The message under the form names it; this takes the
  /// person there.
  void _revealFirstIssue(Map<String, NotebookWords> issues) {
    final first = _fields
        .map((field) => field.key)
        .firstWhere(
          (key) => issues.keys.any((issue) => issue.split('.').first == key),
          orElse: () => '',
        );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _anchors[first]?.currentContext;
      if (!mounted || target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: NexMotion.of(target, NexMotion.standard),
          curve: NexMotion.curve,
        ),
      );
    });
  }

  Future<void> _archive() => _write(() async {
    if (!await _draft.flush()) throw StateError('Could not keep the draft');
    final body = await widget.store.get(widget.kind, _id);
    if (body == null) throw StateError('Page disappeared');
    await widget.store.put(widget.kind, _id, {
      ...body,
      'archived': body['archived'] != true,
    });
    return (
      outcome: _seed['archived'] == true
          ? _NotebookOutcome.restored
          : _NotebookOutcome.archived,
      cycle: null,
    );
  });

  Future<void> _write(Future<_NotebookSaveResult> Function() action) async {
    if (_busy) return;
    setState(() {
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
        setState(() {
          _busy = false;
          _error = 'saveError';
        });
      }
    }
  }

  Future<void> _chooseClient(TextEditingController controller) async {
    final client = await nexShowSheet<ModuleRecord>(
      context: context,
      builder: (sheet) => _NotebookClientPicker(clients: widget.clients),
    );
    if (!mounted || client == null) return;
    _clientPerson = {...notebookMap(client.body['person']), 'id': client.id};
    controller.text = notebookText(client.body['person']);
    _draft.changed();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final isArchived = _seed['archived'] == true;
    final previous = widget.previousVisit;
    final ready = !_loading && !_draft.loadFailed;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(_title(context)),
        actions: [
          // The record, out of the app: two taps, no export, no file — a
          // plain text that carries exactly what the record says, and the
          // amounts only when the screen is showing them.
          if (widget.record != null) ...[
            IconButton(
              key: const ValueKey('notebook-share'),
              tooltip: words(context, 'shareSummary'),
              icon: const Icon(Icons.share_outlined),
              onPressed: _busy || !ready ? null : _shareSummary,
            ),
            IconButton(
              key: const ValueKey('notebook-copy'),
              tooltip: words(context, 'copySummary'),
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: _busy || !ready ? null : _copySummary,
            ),
            // An order with amounts keeps a receipt of its own: the one
            // text a customer keeps — what it holds, what is paid and what
            // is still owed — shared exactly as the amounts are shown.
            if (widget.template.orderAmounts)
              IconButton(
                key: const ValueKey('notebook-share-invoice'),
                tooltip: words(context, 'shareInvoice'),
                icon: const Icon(Icons.receipt_long_outlined),
                onPressed: _busy || !ready ? null : _shareInvoice,
              ),
          ],
          if (_hasMoney) const _NotebookPrivacyButton(),
          if (widget.record != null && widget.template.key == 'housekeeping')
            IconButton(
              tooltip: words(context, 'copyWeek'),
              icon: const Icon(Icons.copy_outlined),
              onPressed: _busy || !ready ? null : _copyWeek,
            ),
          // An icon with its tooltip, as a page's secondary action: the
          // editor's bar has no room for the word at large text, and this
          // one sits beside the copy-week action rather than alone.
          if (widget.record != null)
            IconButton(
              key: const ValueKey('notebook-archive'),
              tooltip: words(context, isArchived ? 'restore' : 'archive'),
              onPressed: _busy || !ready ? null : _archive,
              icon: Icon(
                isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
            ),
        ],
      ),
      bottomNavigationBar: !ready
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  NexSpacing.md,
                  NexSpacing.xs,
                  NexSpacing.md,
                  NexSpacing.sm,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_issues.isNotEmpty)
                      _Notice(
                        key: const ValueKey('notebook-invalid'),
                        message: _issueLine(context),
                      ),
                    if (_error case final error?)
                      _Notice(
                        key: const ValueKey('notebook-save-error'),
                        message: words(context, error),
                      ),
                    FilledButton.icon(
                      key: const ValueKey('notebook-save'),
                      onPressed: _busy ? null : _save,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: Text(
                        _busy ? words(context, 'working') : _saveLabel(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _draft.loadFailed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: words(context, 'draftReadError'),
              action: TextButton(
                onPressed: _retryDraft,
                child: Text(words(context, 'retry')),
              ),
            )
          : SingleChildScrollView(
              key: const ValueKey('notebook-editor-scroll'),
              padding: const EdgeInsetsDirectional.all(NexSpacing.md),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _recordHead(context),
                  if (widget.record != null &&
                      widget.template.repeatVisitFields != null &&
                      _visitNotebook)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('notebook-copy-visit'),
                        onPressed: _busy ? null : _copyVisit,
                        icon: const Icon(Icons.content_copy_outlined),
                        label: Text(words(context, 'copyVisit')),
                      ),
                    ),
                  // The course's next session, in one tap (2.9.19): the
                  // student or group already chosen, the craft carried, the
                  // day suggested — a session of its own, opened from the
                  // session it follows.
                  if (widget.record != null &&
                      notebookFamilyOf(widget.store.module) ==
                          NotebookFamily.sessions &&
                      _hasCourse)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('notebook-next-session'),
                        onPressed: _busy ? null : _copySession,
                        icon: const Icon(Icons.forward_outlined),
                        label: Text(words(context, 'nextSessionNew')),
                      ),
                    ),
                  if (widget.booking &&
                      previous != null &&
                      widget.template.repeatVisitFields != null &&
                      !_usedPreviousDetails)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: const ValueKey('notebook-use-previous'),
                        onPressed: _busy ? null : _usePreviousDetails,
                        icon: const Icon(Icons.library_books_outlined),
                        label: Text(words(context, 'usePreviousDetails')),
                      ),
                    ),
                  for (final field in _fields.where(
                    (field) => _primary(field) && _visible(field),
                  ))
                    _field(field),
                  if (_canRemind)
                    _NotebookReminderSection(
                      template: widget.template,
                      raw: _raw,
                      choice: _reminderChoice,
                      onChoice: (choice) {
                        setState(() {
                          _reminderChoice = choice;
                          _reminderExplicitlyOff = choice == 'off';
                        });
                        _draft.changed();
                      },
                      store: widget.record == null ? null : widget.store,
                      kind: widget.kind,
                      recordId: widget.record?.id,
                      initial: notebookDay(_seed[widget.template.dateKey]),
                      onCustomSet: widget.record == null
                          ? null
                          : (at) => unawaited(_onCustomReminderSet(at)),
                    ),
                  if (_fields.any(
                    (field) => !_primary(field) && _visible(field),
                  ))
                    NexMoreDetails(
                      title: words(context, 'details'),
                      toggleKey: const ValueKey('notebook-details'),
                      open: _details,
                      onChanged: (value) => setState(() => _details = value),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final field in _fields.where(
                            (field) => !_primary(field) && _visible(field),
                          ))
                            _field(field),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _field(NotebookField field) {
    final controller = _controllers[field.key];
    return Padding(
      key: _anchors.putIfAbsent(field.key, GlobalKey.new),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NotebookFieldView(
            key: field.input == NotebookInput.rows
                ? ValueKey((field.key, _usedPreviousDetails, _rowsRevision))
                : null,
            enabled: !_busy && !(widget.booking && field.key == 'person'),
            field: field,
            id: field.key,
            controller: controller,
            value: _values[field.key],
            issues: _issues,
            store: widget.store,
            onChanged: (value) {
              if (controller != null) return;
              setState(() {
                _values[field.key] = value;
                _draft.changed();
              });
            },
          ),
          if (widget.sharedClients &&
              !widget.booking &&
              field.key == 'person' &&
              controller != null &&
              widget.clients.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.person_search_outlined),
                onPressed: _busy ? null : () => _chooseClient(controller),
                label: Text(notebookScreenStrings(context, 'client')),
              ),
            ),
        ],
      ),
    );
  }
}
