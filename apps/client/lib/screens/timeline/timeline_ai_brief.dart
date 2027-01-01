part of '../timeline_screen.dart';

extension _TimelineAiBrief on TimelineScreenState {
  Future<void> _resumeRecap() async {
    final prefs = widget.preferences;
    if (Platform.isAndroid) await prefs.reloadRecap();
    if (!mounted || widget.locked) return;
    if (prefs.briefStyle.usesModel && prefs.showDaySummary && _briefAvailable) {
      final latest = _cachedBrief;
      if (latest != _aiSummaryText && (latest != null || _aiSummaryUsesCache)) {
        _rebuild(() => _showBrief(latest, fromCache: latest != null));
      }
    }
    await _loadAiSummary();
  }

  Future<void> _publishReport(String text, bool habits, DateTime now) async {
    if (!mounted || widget.locked || widget.widgets == null) return;
    final midnight = DateTime(now.year, now.month, now.day + 1);
    final boundary = _briefBoundary;
    final until = boundary != null && boundary.isBefore(midnight)
        ? boundary
        : midnight;
    if (await widget.preferences.storeLocalReport(text, until, habits) &&
        mounted) {
      await widget.widgets?.refresh();
    }
  }

  Future<void> _askAiSummary({required bool force}) async {
    await _briefCommitmentsReady;
    if (!mounted) return;
    force = force || _aiSummaryManualRequested;
    final prefs = widget.preferences;
    if (!_briefAvailable || (!force && !prefs.showDaySummary)) return;
    _briefPasses++;
    final usesModel = prefs.briefStyle.usesModel;
    final cached = usesModel ? _cachedBrief : null;
    if (cached != null && (!_aiSummaryUsesCache || _aiSummaryText != cached)) {
      _rebuild(() => _showBrief(cached, fromCache: true));
    }
    final habits = await widget.services.habitsForBrief();
    if (!mounted) return;
    // The library's own candidate set, before anything is built from it: the
    // source, the report and the fingerprint below all read this pass's
    // copy, not whatever the last pass happened to leave in the field.
    _briefCandidates = await widget.services.briefCandidates();
    if (!mounted) return;
    final briefNotes = _briefLibrary();
    // A manual refresh may have joined while the habits and the waiting notes
    // were being read — before the request decision below, so still in
    // time to be honoured by it.
    force = force || _aiSummaryManualRequested;
    _habitBriefSource = prefs.briefHabitsAllowed ? habits.source : '';
    final includesHabits = _habitBriefSource.isNotEmpty;
    final habitText = includesHabits
        ? habits.localText(
            AppLocalizations.of(context),
            includeCompleted: prefs.briefStyle == NexBriefStyle.report,
            maxWords: prefs.briefLength.words,
          )
        : '';
    if (!prefs.briefHabitsAllowed && prefs.aiDaySummaryIncludesHabits) {
      final notesOnly = usesModel ? _cachedBrief : null;
      _rebuild(
        () => _showBrief(
          notesOnly ?? _notesOnlyBrief(),
          fromCache: notesOnly != null,
        ),
      );
    }
    final length = prefs.briefLength;
    final depth = nexRecapDepthFor(length);
    final passNow = DateTime.now();
    final recap = nexRecapRequest(
      briefNotes,
      commitments: _model.commitments,
      now: passNow,
      depth: depth,
    );
    final notesSource = recap.text;
    final source = [
      notesSource,
      if (includesHabits) _habitBriefSource,
    ].where((s) => s.isNotEmpty).join('\n');
    if (source.isEmpty) {
      if (!usesModel) unawaited(_publishReport('', false, passNow));
      if ((!_aiSummaryUsesCache || !usesModel) && _aiSummaryText != null) {
        _rebuild(() => _showBrief(null));
      }
      return;
    }
    // One reading of the library, shared with the daily nudge, and the
    // ledger the model is held to. The statuses are computed here rather
    // than inferred from the lines, so "due later today" can never come back
    // as "done" or "overdue".
    //
    // The semantic pairs are the library's own embeddings' judgement about
    // which candidates are one subject — read locally for the styles that
    // hand a ledger to a model; the report style asks nobody, so it does not
    // pay for the read.
    final semanticPairs = prefs.briefStyle.usesModel
        ? await widget.services.briefSemanticPairs([
            for (final note in briefNotes) note.id,
          ])
        : const <({String a, String b})>[];
    if (!mounted) return;
    _briefSemanticPairs = semanticPairs;
    final attention = nexAttention(
      briefNotes,
      commitments: _model.commitments,
      now: passNow,
      horizon: depth.horizon,
      semanticPairs: semanticPairs,
      includeIdeas: usesModel,
      groupSubjects: usesModel,
    );
    // The next instant these facts change without a row being written. Stored
    // with the answer below and used to wake the card by itself.
    _briefBoundary = nexAttentionNextBoundary(attention);
    final style = prefs.briefStyle;
    final budget = nexBriefLines(
      '\n'.allMatches(source).length + 1,
      ceiling: length.lines,
    );
    final writtenBudget = style.usesModel
        ? (budget - 1).clamp(1, budget)
        : budget;
    final habitLines = habitText.isEmpty ? <String>[] : habitText.split('\n');
    // Spend the factual budget on notes in priority order first. Habit
    // progress may use spare room; it never reserves a row ahead of a note.
    final reportLines = style.statesFacts
        ? nexBriefReportLines(
            nexBriefFactsFromAttention(attention),
            AppLocalizations.of(context),
            maxLines: writtenBudget,
            maxWords: length.words,
            notes: briefNotes,
            now: passNow,
            depth: depth,
            clock: (local) => nexDueClock(context, local),
          )
        : const <NexBriefLine>[];
    _rememberBriefLines(reportLines);
    final noteLines = [for (final line in reportLines) line.text];
    final written = style.statesFacts
        ? [
            ...noteLines,
            ...habitLines.take(
              (writtenBudget - noteLines.length).clamp(0, writtenBudget),
            ),
          ].join('\n')
        : null;
    if (!style.usesModel) {
      if (mounted) {
        _rebuild(() {
          _aiSummaryLoading = false;
          if (force || written != _aiSummaryText || _localBriefAt == null) {
            _localBriefAt = widget.clock();
          }
          _showBrief(written, includesHabits: includesHabits);
        });
      }
      await _publishReport(written ?? '', includesHabits, passNow);
      if (mounted) _refreshDailyNudge();
      return;
    }
    if (!_aiSummaryUsesCache && _aiSummaryText != written) {
      _rebuild(() => _showBrief(written, includesHabits: includesHabits));
    }
    if (!force && !_briefForeground) return;
    final ledger = nexAttentionLedgerWithNotes(
      attention,
      budget: depth.ledgerBudget,
      includeSubjects: depth == NexRecapDepth.long,
    );
    final disclosedNotes = <String>{
      ...recap.noteIds,
      ...ledger.noteIds,
      for (final line in reportLines) ?line.noteId,
    }.toList();
    final fingerprint = _briefFingerprint(
      attention: attention,
      statusLedger: ledger.text,
      now: passNow,
    );
    final refresh = widget.services.briefRefresh;
    if (!force && !refresh.needs(fingerprint)) return;
    final config = prefs.aiProvider;
    // `notesSource` again rather than a second pass over the library: the
    // question is only whether the model has anything to read, and the
    // answer was settled a moment ago.
    final language =
        prefs.aiOutputLanguage == AiOutputLanguage.auto && notesSource.isEmpty
        ? _headlineLanguage
        : prefs.aiOutputLanguage;
    final unlimited = prefs.aiSummaryUnlimited;
    final instruction = prefs.briefInstruction;
    final settings = _briefSettingsSignature();
    String noteDriftKey(Note note) =>
        '${note.rev}|${note.updatedAt.millisecondsSinceEpoch}|'
        '${note.title ?? ''}\u0001${note.content ?? ''}\u0001'
        '${note.caption ?? ''}\u0001${note.ocrText ?? ''}\u0001'
        '${note.transcriptText ?? ''}\u0001${note.summaryText ?? ''}\u0001'
        '${note.linkExcerpt ?? ''}\u0001${note.attachmentCount}|'
        '${note.pinnedAt?.millisecondsSinceEpoch}|'
        '${note.tags.map((t) => t.name).join('\u0000')}|'
        '${note.dueAt?.millisecondsSinceEpoch}|'
        '${note.dueRepeat.index}|${note.reminderAckedAt?.millisecondsSinceEpoch}|'
        '${note.setAsideAt?.millisecondsSinceEpoch}|'
        '${note.setAsideUntil?.millisecondsSinceEpoch}|'
        '${note.deletedAt?.millisecondsSinceEpoch}';
    String commitmentDriftKey(NexCommitment item) =>
        '${item.rev}|${item.updatedAt.millisecondsSinceEpoch}|'
        '${item.title}|${item.dueAt.millisecondsSinceEpoch}|'
        '${item.paused}|${item.lastMetAt?.millisecondsSinceEpoch}|'
        '${item.metToday}';
    Set<String> pairKeys(List<({String a, String b})> pairs) => {
      for (final pair in pairs)
        pair.a.compareTo(pair.b) <= 0
            ? '${pair.a}\u0000${pair.b}'
            : '${pair.b}\u0000${pair.a}',
    };
    final semanticSnapshot = pairKeys(semanticPairs);
    final commitmentSnapshot = {
      for (final item in _model.commitments) item.id: commitmentDriftKey(item),
    };
    final lease = await _recapSync.begin(prefs.aiDaySummaryAt);
    if (lease == null) {
      _aiSummaryFlightAsked = true;
      await prefs.reloadRecap();
      if (mounted && !widget.locked && settings == _briefSettingsSignature()) {
        final latest = _cachedBrief;
        _rebuild(
          () => _showBrief(latest ?? written, fromCache: latest != null),
        );
      }
      return;
    }
    if (mounted) _rebuild(() => _aiSummaryLoading = true);
    try {
      if (!mounted || widget.locked || settings != _briefSettingsSignature()) {
        return;
      }
      final result = await refresh.refresh(
        fingerprint: fingerprint,
        dateKey: _aiSummaryDateKey(),
        force: force,
        includesHabits: includesHabits,
        // Read by the cache only when habits were included; building the
        // local report is a walk over the library and is not spent on the
        // briefs that cannot use it.
        notesOnlyFallback: includesHabits ? _notesOnlyBrief() : null,
        validUntil: _briefBoundary,
        canPersist: () async {
          if (!await _recapSync.valid(lease) || !mounted || widget.locked) {
            return false;
          }
          if (!mounted || settings != _briefSettingsSignature()) return false;
          final current = await widget.services.briefCandidates();
          if (!mounted || settings != _briefSettingsSignature()) return false;
          // Compare rev plus every disclosed note, reminder, set-aside,
          // commitment, and semantic cluster field.
          final noteStates = {
            for (final note in _briefCandidates) note.id: noteDriftKey(note),
          };
          if (current.length != noteStates.length ||
              current.any(
                (note) => noteStates[note.id] != noteDriftKey(note),
              )) {
            _briefCandidates = current;
            return false;
          }
          if (_model.commitments.length != commitmentSnapshot.length ||
              _model.commitments.any(
                (item) =>
                    commitmentSnapshot[item.id] != commitmentDriftKey(item),
              )) {
            return false;
          }
          final latestPairs = await widget.services.briefSemanticPairs([
            for (final note in current) note.id,
          ]);
          if (!mounted) return false;
          final latestPairKeys = pairKeys(latestPairs);
          if (latestPairKeys.length != semanticSnapshot.length ||
              !latestPairKeys.containsAll(semanticSnapshot)) {
            _briefSemanticPairs = latestPairs;
            return false;
          }
          if (includesHabits) {
            final latest = await widget.services.habitsForBrief();
            if (!mounted || latest.source != _habitBriefSource) return false;
          }
          return mounted &&
              settings == _briefSettingsSignature() &&
              fingerprint == _briefFingerprint();
        },
        request: () async {
          // Marked before anything can fail: the flag says a provider was
          // asked, not that it answered.
          _aiSummaryFlightAsked = true;
          if (includesHabits && !prefs.briefHabitsAllowed) return null;
          final adapter = CloudAIAdapter(
            config: config,
            outputLanguage: language,
            unlimitedSummary: unlimited,
          );
          try {
            final answer = await NexDisclosureLog.about(
              notes: disclosedNotes,
              () => adapter.digest(
                source,
                includesHabits: includesHabits,
                lines: budget,
                style: style,
                length: length,
                instruction: instruction,
                written: written ?? '',
                statusLedger: ledger.text,
                words: length.words,
                now: passNow,
                timeout: force
                    ? const Duration(minutes: 5)
                    : unlimited
                    ? const Duration(minutes: 3)
                    : CloudAIAdapter.ambientTimeout,
              ),
            );
            // Local facts are useful fallback text, never an AI success stamp.
            // Clean model silence preserves written facts (if any) or records
            // silence instead of raising a refresh failure.
            if (answer == null || answer.trim().isEmpty) {
              if (!adapter.saidNothing) return null;
              return (written != null && written.isNotEmpty)
                  ? written
                  : NexBriefRefresh.silence;
            }
            // A brief that calls nothing overdue on a day that has an overdue
            // item, or the day clear while something is waiting, is worse than
            // no model line at all: the local facts already said it correctly.
            // Rejecting it here keeps it out of the cache, the widget and the
            // notification, and the retry interval absorbs the request.
            final violations = nexAttentionViolations(answer, attention);
            if (violations.isNotEmpty) {
              // The reason names the claim and the fact that refused it, so a
              // recurrence in the diagnostics can be read without guessing
              // which sentence was the problem.
              unawaited(
                NexCrashLog.failed(
                  'brief.contradiction',
                  '${violations.first}',
                ),
              );
              return null;
            }
            if (nexBriefSaysNothing(answer)) {
              return (written != null && written.isNotEmpty)
                  ? written
                  : NexBriefRefresh.silence;
            }
            return nexJoinBrief(written ?? '', answer, maxLines: length.lines);
          } finally {
            adapter.close();
          }
        },
      );
      _lastBriefRefreshFailed = result.failed;
      if (!mounted || settings != _briefSettingsSignature()) return;
      // A changed library gets its own pass. Keep the last recap on screen
      // until a replacement has passed the persistence checks.
      if (fingerprint != _briefFingerprint()) return;
      if (result.updated) unawaited(widget.widgets?.refresh());
      final latest = _cachedBrief;
      _rebuild(
        () => _showBrief(
          latest ?? written,
          fromCache: latest != null,
          includesHabits: includesHabits,
        ),
      );
      if ((force || _aiSummaryManualRequested) && result.failed) {
        NexBannerHost.of(context)?.show(
          message: AppLocalizations.of(context).recapRefreshFailed,
          kind: NexBannerKind.failed,
        );
      }
      _refreshDailyNudge(
        freshlyGeneratedSummary:
            result.updated && prefs.aiDaySummarySource == _briefFingerprint(),
      );
    } finally {
      await _recapSync.end(lease);
      if (mounted) _rebuild(() => _aiSummaryLoading = false);
    }
  }

  String? get _cachedBrief =>
      CloudAIAdapter.cleanDecorativeReply(widget.preferences.lastRecap);

  void _showBrief(
    String? text, {
    bool fromCache = false,
    bool includesHabits = false,
  }) {
    final prefs = widget.preferences;
    _aiSummaryText = text;
    _aiSummaryUsesCache = fromCache;
    _aiSummaryHasHabits =
        prefs.briefHabitsAllowed &&
        (fromCache ? prefs.aiDaySummaryIncludesHabits : includesHabits);
  }

  /// Which language the generated line has to be written in: the app's own.
  ///
  /// It used to follow the script of the user's name, so a Persian interface
  /// with a name typed in Latin letters opened with an English sentence
  /// (2.4.0). The line is part of the interface, and the name is only a word
  /// in it — "صبحت بخیر، Saeed" reads naturally; a whole English line in a
  /// Persian app does not.
  AiOutputLanguage get _headlineLanguage =>
      Localizations.localeOf(context).languageCode == 'fa'
      ? AiOutputLanguage.persian
      : AiOutputLanguage.english;
}
