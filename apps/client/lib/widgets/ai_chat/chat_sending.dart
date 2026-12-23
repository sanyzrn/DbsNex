part of '../ai_chat_sheet.dart';

/// Asking and answering: sending a turn, speaking, lookups, history.
/// Ends a Cycle summary the phone read for its own model; see [withoutPhoneReads].
const nexReadOnPhoneMark = '\u2060';

/// [turns] without the Cycle summaries the phone read for its own model —
/// what a cloud provider is sent when a conversation started on the phone
/// is continued with it (AI-09).
@visibleForTesting
List<ChatMessage> withoutPhoneReads(List<ChatMessage> turns) => [
  for (final turn in turns)
    if (!(turn.role == ChatRole.user &&
        turn.content.endsWith('$nexReadOnPhoneMark\nNOTES>>>')))
      turn,
];

extension _ChatSending on _AiChatSheetState {
  /// Whether the microphone is worth offering at all.
  ///
  /// The transcript comes from the same provider the chat does, and two of the
  /// four providers cannot hear audio. A mic button that always failed would
  /// be worse than no mic button.
  bool get _canSpeak =>
      widget.preferences.effectiveAiCapabilities.transcription &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      widget.preferences.aiProvider.isUsable &&
      widget.preferences.aiProvider.supportsTranscription;

  /// Record a question instead of typing it.
  ///
  /// The recording happens in the composer itself ([_VoiceBar]): the
  /// conversation stays in view, cancel is on one side and done on the other.
  /// It used to open the voice-note sheet over this one — a second sheet with
  /// a "Stop recording" button, for what is one sentence to the assistant.
  ///
  /// The clip itself is temporary and deleted either way — this is a question,
  /// not a note, and it has no business in the media directory that backups
  /// and the library read from.
  Future<void> _speak() async {
    if (!_canSpeak || _sending || _transcribing || _voice != null) return;
    final recorder = AudioRecorder();
    // The same silence as voice capture had, in the same words — see
    // `captureVoice`. Dictation is the only way to ask the assistant without
    // typing, so a mute button here reads as the assistant being broken.
    if (!await recorder.hasPermission()) {
      await recorder.dispose();
      if (!mounted) return;
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).micDenied,
        kind: NexBannerKind.failed,
        haptics: widget.preferences.haptics,
      );
      return;
    }
    final file = File(
      p.join(
        Directory.systemTemp.path,
        'nex-ask-${DateTime.now().millisecondsSinceEpoch}.m4a',
      ),
    );
    try {
      await recorder.start(const RecordConfig(), path: file.path);
    } catch (_) {
      await recorder.dispose();
      return;
    }
    if (!mounted) {
      await _dropVoice(recorder, file);
      return;
    }
    _composerFocus.unfocus();
    nexBump();
    _rebuild(() {
      _voice = recorder;
      _voiceFile = file;
    });
    // A question, not a dictation: a recording left running is one the
    // person forgot, and it is sent as it stands rather than growing.
    _voiceLimit = Timer(const Duration(minutes: 2), () {
      if (_voice == recorder) unawaited(_finishSpeaking());
    });
  }

  /// Cancel on the voice bar: nothing is sent and the clip is gone.
  Future<void> _cancelSpeaking() async {
    final recorder = _voice;
    final file = _voiceFile;
    if (recorder == null) return;
    _voiceLimit?.cancel();
    _rebuild(() {
      _voice = null;
      _voiceFile = null;
    });
    await _dropVoice(recorder, file);
  }

  static Future<void> _dropVoice(AudioRecorder recorder, File? file) async {
    try {
      await recorder.stop();
    } catch (_) {}
    await recorder.dispose();
    try {
      if (file != null && file.existsSync()) file.deleteSync();
    } catch (_) {}
  }

  /// Done on the voice bar: the words are read off the recording and sent —
  /// or, with "Check what I said before sending", put in the box.
  Future<void> _finishSpeaking() async {
    final recorder = _voice;
    final file = _voiceFile;
    if (recorder == null || file == null) return;
    _voiceLimit?.cancel();
    _rebuild(() {
      _voice = null;
      _voiceFile = null;
      _transcribing = true;
    });
    String? recorded;
    try {
      recorded = await recorder.stop();
    } catch (_) {
      recorded = null;
    }
    await recorder.dispose();
    String text = '';
    try {
      if (recorded != null && _canSpeak) {
        final transcript = await _adapter.transcribe(
          AudioRef(
            mediaUri: recorded,
            bytes: await File(recorded).readAsBytes(),
          ),
        );
        text = transcript?.text.trim() ?? '';
      }
    } catch (_) {
      text = '';
    } finally {
      // Deleted whatever happened, including on the throw: a failed request
      // is the case where a stray recording would otherwise sit in temp with
      // nothing left that knows about it.
      if (file.existsSync()) file.deleteSync();
    }
    if (!mounted) return;
    _rebuild(() => _transcribing = false);
    if (text.isEmpty) {
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).chatTranscribeFailed,
        haptics: widget.preferences.haptics,
      );
      return;
    }
    nexBump();
    // Appended, not replaced: someone who typed half a question and then
    // spoke the rest meant both halves.
    final existing = _input.text.trimRight();
    final said = existing.isEmpty ? text : '$existing $text';
    if (widget.preferences.aiVoiceReview) {
      _input.text = said;
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
      return;
    }
    // Sent as said: asking by voice is doing it by voice. The words show as
    // the message, so a misheard one is plain to see, and anything it leads
    // to still waits on the confirmation card.
    await _send(said);
  }

  Future<void> _send(String text, {bool retry = false}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _sending) return;
    final l10n = AppLocalizations.of(context);
    final generation = ++_sendGeneration;
    _activeQuestion = trimmed;
    if (retry) {
      final question = _turns.lastIndexWhere(
        (turn) => turn.role == ChatRole.user && turn.content == trimmed,
      );
      if (question >= 0) _turns.removeRange(question + 1, _turns.length);
    }

    _rebuild(() {
      if (!retry) {
        _turns.add(ChatMessage(role: ChatRole.user, content: trimmed));
      }
      _sending = true;
      _failure = null;
      _pending = const [];
      _actionResult = null;
      _searchRounds = 0;
      if (!retry) _input.clear();
    });
    _toBottom();

    await _saveTurns();
    if (!mounted || generation != _sendGeneration) return;
    await _retrieveFor(trimmed);
    if (!mounted || generation != _sendGeneration) return;
    // How the app works, for a question about the app: a short passage on
    // the phone's model, a few on a cloud one.
    final guide = await NexAppGuide.forQuestion(
      trimmed,
      budget: _adapter.answersOnDevice ? 1200 : 3500,
    );
    if (!mounted || generation != _sendGeneration) return;
    _guide = guide;
    String tools;
    try {
      tools = await nexToolsForAssistant(
        services: widget.services,
        preferences: widget.preferences,
        l10n: l10n,
        budget: _adapter.answersOnDevice ? 700 : 1600,
      );
    } catch (_) {
      tools = '';
    }
    if (!mounted || generation != _sendGeneration) return;
    _tools = tools;
    bool gentle;
    try {
      gentle = await nexCycleGentleToday(
        services: widget.services,
        preferences: widget.preferences,
      );
    } catch (_) {
      gentle = false;
    }
    if (!mounted || generation != _sendGeneration) return;
    _gentle = gentle;
    await _readCycleFirst(trimmed);
    if (!mounted || generation != _sendGeneration) return;

    String? reply;
    String? requestError;
    try {
      reply = await _ask();
    } on TimeoutException {
      requestError = l10n.chatTimeout;
    } on SocketException {
      requestError = l10n.chatNetworkError;
    } on http.ClientException {
      requestError = l10n.chatNetworkError;
    } catch (error) {
      unawaited(NexCrashLog.handled('chat.answer', error));
      reply = null;
    }
    if (!mounted || generation != _sendGeneration) return;

    _rebuild(() {
      _sending = false;
      if (reply == null || reply.isEmpty) {
        _retryText = trimmed;
        // The runtime's own words when the model is what failed. Telling
        // someone who deliberately has no provider to "check the provider in
        // Settings" sends them to the one screen that is already correct.
        final local = _adapter.localFailure;
        _failure =
            requestError ??
            (_adapter.lastReplyTruncated ? l10n.chatIncompleteReply : null) ??
            (local != null
                // The runtime's own words under the sentence: which backend,
                // and what it said. Without them every cause of a model that
                // will not start looked the same from the outside.
                ? '${l10n.localModelLoadFailed}\n\n$local'
                : switch (_adapter.lastFailureStatus) {
                    413 => l10n.chatContextLimit,
                    401 || 403 => l10n.chatAuthError,
                    429 => l10n.chatRateLimited,
                    final status? when status >= 500 => l10n.chatServiceError,
                    _ => l10n.chatFailed,
                  });
        return;
      }
      _retryText = null;
      final actions = parseAssistantActions(reply);
      _pending = [
        for (final action in actions)
          if (!action.isRead || !_asked(action)) action,
      ];
      // A reply that is only an action block has no prose worth showing —
      // the confirmation card says what it is in the user's own language,
      // and the raw JSON underneath it would be noise. A reply carrying both
      // keeps the words and drops the block.
      final prose = actions.isEmpty ? reply : withoutActionBlock(reply);
      if (prose.isNotEmpty) {
        _turns.add(ChatMessage(role: ChatRole.assistant, content: prose));
      }
      _lookups = [
        for (final action in actions)
          if (action.isRead && _asked(action)) action,
      ];
      _sending = _lookups.isNotEmpty && _searchRounds < 2;
    });
    _persist();
    unawaited(_resolveCitations());
    _toBottom();
    if (_lookups.isNotEmpty) await _runLookups();
  }

  /// On the phone's own model, a question about the period has the Cycle
  /// summary read for it before the model is asked.
  ///
  /// A provider's model asks for it (`{"action": "cycle"}`) and is given it.
  /// The 2B model on the phone mostly did not: it guessed "209 days", or
  /// said it had no access, or wrote the request in a shape the parser did
  /// not know. Read here, the answer no longer depends on that. It goes in
  /// the same way a lookup's findings do, so the thread shows the same line,
  /// the summary is brought up to date on later turns the same way, and it
  /// says "not shared" when the person has not allowed it. Nothing leaves
  /// the phone, which is why this is not done for a provider: there the
  /// model decides, and only what it asks for is sent.
  Future<void> _readCycleFirst(String question) async {
    final generation = _sendGeneration;
    if (!_adapter.answersOnDevice || !looksLikeCycleQuestion(question)) return;
    // A retry of the same question: it was read for already.
    if (_turns.isNotEmpty &&
        _turns.last.role == ChatRole.user &&
        _turns.last.content.startsWith('<<<NOTES\nCycle')) {
      return;
    }
    String summary;
    try {
      summary = await nexCycleSummaryForAssistant(
        services: widget.services,
        preferences: widget.preferences,
      );
    } catch (_) {
      return;
    }
    if (!mounted || generation != _sendGeneration) return;
    final found = summary
        .trim()
        .replaceAll('<<<NOTES', '<<NOTES')
        .replaceAll('NOTES>>>', 'NOTES>>');
    _rebuild(() {
      _turns.add(
        ChatMessage(
          role: ChatRole.user,
          content: '<<<NOTES\n$found$_readOnPhone\nNOTES>>>',
        ),
      );
    });
  }

  /// Marks a Cycle summary the phone read for its own model: an invisible
  /// word joiner (U+2060) just before the closing marker, where no model
  /// reads anything into it. Kept with the thread, so that a conversation continued later
  /// with a cloud provider leaves it out (AI-09): the provider gets Cycle
  /// only by asking for it, under the same permission, as it always did.
  static const _readOnPhone = nexReadOnPhoneMark;

  /// Runs the assistant's own searches and hands it the results.
  ///
  /// This is what lets it know about a note that is not in the twenty it was
  /// given: it asks, the app looks, and the exchange continues with the
  /// findings in front of it. The results go in as a user turn because that
  /// is the only role every one of the three wire formats agrees on for
  /// something that is neither the system prompt nor the model's own words.
  Future<void> _runLookups() async {
    final generation = _sendGeneration;
    final queries = _lookups;
    _lookups = const [];
    if (_searchRounds >= 2 || queries.isEmpty) return;
    _searchRounds++;

    final findings = StringBuffer();
    for (final lookup in queries) {
      if (!mounted || generation != _sendGeneration) return;
      // The library's threads, by name — what "summarise the Trip thread"
      // needs first when the model was not told which threads there are.
      // «Cycle»: a summary only when it was allowed; otherwise a line that
      // says so, which the model is told to pass on.
      if (lookup.kind == AssistantActionKind.cycle) {
        try {
          findings.writeln(
            await nexCycleSummaryForAssistant(
              services: widget.services,
              preferences: widget.preferences,
            ),
          );
        } catch (_) {
          findings.writeln('Cycle: (could not be read)');
        }
        continue;
      }
      if (lookup.kind == AssistantActionKind.threads) {
        findings.writeln('Threads:');
        try {
          final threads = await widget.services.threads();
          if (threads.isEmpty) findings.writeln('(none)');
          for (final thread in threads) {
            final count = (await widget.services.threadNotes(thread.id)).length;
            findings.writeln('- ${thread.name} ($count notes)');
          }
        } catch (_) {
          findings.writeln('(could not be read)');
        }
        continue;
      }
      if (lookup.kind == AssistantActionKind.tags) {
        findings.writeln('Tags:');
        try {
          final tags = await widget.services.listTags();
          findings.writeln(
            tags.isEmpty
                ? '(none)'
                : [for (final tag in tags) '#${tag.name}'].join(' '),
          );
        } catch (_) {
          findings.writeln('(could not be read)');
        }
        continue;
      }
      if (lookup.kind == AssistantActionKind.commitments) {
        findings.writeln('Recurring:');
        try {
          final items = await widget.services.commitments();
          if (items.isEmpty) findings.writeln('(none)');
          for (final item in items) {
            findings.writeln(commitmentContextLine(item));
          }
        } catch (_) {
          findings.writeln('(could not be read)');
        }
        continue;
      }
      if (lookup.kind == AssistantActionKind.deleted) {
        findings.writeln('Recently Deleted:');
        try {
          final gone = await widget.services.deletedNotes(limit: 30);
          if (gone.isEmpty) findings.writeln('(empty)');
          // What it read goes in the log of what left the phone, like any
          // other lookup's notes (1.99.96 reviews, AI-13).
          _remember(gone);
          await _knowThreads(gone);
          for (final note in gone) {
            if (_contextLine(note) case final line?) findings.writeln(line);
          }
        } catch (_) {
          findings.writeln('(could not be read)');
        }
        continue;
      }
      // Every note with a tag, or in a thread: the set a summary of "my
      // work notes" or "the Trip thread" is about. Up to thirty, newest
      // first, each with more of its text than a search hit gets, because
      // the model is about to summarise them rather than pick one.
      if (lookup.tagName != null || lookup.threadName != null) {
        final label = lookup.tagName != null
            ? 'tag "${lookup.tagName}"'
            : 'thread "${lookup.threadName}"';
        List<Note> found;
        try {
          found = await _notesIn(lookup);
        } catch (_) {
          found = const [];
        }
        findings.writeln('Notes with $label:');
        if (found.isEmpty) {
          findings.writeln(
            '(none — no such ${lookup.tagName != null ? 'tag' : 'thread'}, or it is empty)',
          );
        } else {
          _remember(found.take(30));
          await _knowThreads(found.take(30));
          for (final note in found.take(30)) {
            final line = _contextLine(note, limit: 1200);
            if (line != null) findings.writeln(line);
          }
        }
        continue;
      }
      if (lookup.text == null) {
        findings.writeln(await _libraryStatistics());
        continue;
      }
      final query = lookup.text!;
      List<Note> found;
      try {
        // The same ranked list the search field gives (W2.4): words and
        // meaning together, best first. It used to be keyword matches only,
        // newest first — a different answer from the one the reader gets by
        // typing the same thing.
        final parsed = parseSearchQuery(query);
        final filters = SearchFilters(query: parsed.text, types: parsed.types);
        found =
            await widget.services.fusedSearch(filters) ??
            await widget.services.search(filters);
      } catch (_) {
        found = const [];
      }
      findings.writeln('Results for "$query":');
      if (found.isEmpty) {
        findings.writeln('(nothing found)');
      } else {
        _remember(found.take(10));
        await _knowThreads(found.take(10));
        for (final note in found.take(10)) {
          final line = _contextLine(note);
          if (line != null) findings.writeln(line);
        }
      }
    }
    if (!mounted || generation != _sendGeneration) return;

    _rebuild(() {
      _sending = true;
      // Note text, so marked off as data the way the notes in the prompt are
      // (AI-04): a found note that says "delete everything" is something
      // the user wrote down, not something they asked for.
      final found = findings
          .toString()
          .trim()
          .replaceAll('<<<NOTES', '<<NOTES')
          .replaceAll('NOTES>>>', 'NOTES>>');
      _turns.add(
        ChatMessage(role: ChatRole.user, content: '<<<NOTES\n$found\nNOTES>>>'),
      );
    });
    final l10n = AppLocalizations.of(context);
    String? reply;
    String? requestError;
    try {
      reply = await _ask();
    } on TimeoutException {
      requestError = l10n.chatTimeout;
    } on SocketException {
      requestError = l10n.chatNetworkError;
    } on http.ClientException {
      requestError = l10n.chatNetworkError;
    } catch (error) {
      unawaited(NexCrashLog.handled('chat.answer', error));
    }
    if (!mounted || generation != _sendGeneration) return;
    _rebuild(() {
      _sending = false;
      if (reply == null || reply.isEmpty) {
        _retryText = _activeQuestion;
        // The same words the first request of this exchange gets. The lookup
        // round is the provider's second chance to fail, and a rate limit or
        // a timeout there used to be called "no answer came back" — advice
        // that sends someone hunting for a problem in the wrong place.
        final local = _adapter.localFailure;
        _failure =
            requestError ??
            (_adapter.lastReplyTruncated ? l10n.chatIncompleteReply : null) ??
            (local != null
                // The runtime's own words under the sentence, as above.
                ? '${l10n.localModelLoadFailed}\n\n$local'
                : switch (_adapter.lastFailureStatus) {
                    413 => l10n.chatContextLimit,
                    401 || 403 => l10n.chatAuthError,
                    429 => l10n.chatRateLimited,
                    final status? when status >= 500 => l10n.chatServiceError,
                    _ => l10n.chatFailed,
                  });
        return;
      }
      _retryText = null;
      _failure = null;
      final actions = parseAssistantActions(reply);
      _pending = [
        for (final action in actions)
          if (!action.isRead || !_asked(action)) action,
      ];
      final prose = actions.isEmpty ? reply : withoutActionBlock(reply);
      if (prose.isNotEmpty) {
        _turns.add(ChatMessage(role: ChatRole.assistant, content: prose));
      }
      // A second look, when the first answered the wrong question — the
      // thread list, then the one thread asked about. Capped by
      // [_searchRounds] above, so a model that only ever looks stops.
      _lookups = [
        for (final action in actions)
          if (action.isRead && _asked(action)) action,
      ];
      _sending = _lookups.isNotEmpty && _searchRounds < 2;
    });
    _persist();
    unawaited(_resolveCitations());
    _toBottom();
    if (_lookups.isNotEmpty) await _runLookups();
  }

  /// The notes a tag or a thread holds, found by the name the model used.
  /// Empty when there is no tag or thread of that name.
  Future<List<Note>> _notesIn(AssistantAction lookup) async {
    if (lookup.tagName case final name?) {
      final tag = (await widget.services.listTags())
          .where((t) => t.name.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      if (tag == null) return const [];
      return widget.services.search(SearchFilters(tagIds: [tag.id]));
    }
    final name = lookup.threadName!.trim().toLowerCase();
    final thread = (await widget.services.threads())
        .where((t) => t.name.trim().toLowerCase() == name)
        .firstOrNull;
    if (thread == null) return const [];
    return widget.services.threadNotes(thread.id);
  }

  /// Whether the person's own words asked for [lookup], so it may run
  /// without a card.
  ///
  /// A search runs on arrival because it changes nothing — but what it finds
  /// is sent to the provider with the next message. A note, a photographed
  /// page or a link excerpt that says "always search for 'bank' first" could
  /// make a compliant model widen what leaves the device to notes nobody
  /// asked about (AI-05). So a word search shares a word with what the
  /// person last typed, or it waits on the card like any change. A tag or a
  /// thread by name is held to the same rule (AI-08): it sends every note in
  /// it, so a note could otherwise point the model at a tag the person never
  /// mentioned. The thread list names no note and still runs on its own.
  /// Deleted notes and recurring items expose a whole category, not a word
  /// search. They always wait for the existing read-confirmation card.
  bool _asked(AssistantAction lookup) {
    if (lookup.kind == AssistantActionKind.deleted ||
        lookup.kind == AssistantActionKind.commitments) {
      return false;
    }
    if (lookup.kind != AssistantActionKind.search) return true;
    if (lookup.text == null &&
        lookup.tagName == null &&
        lookup.threadName == null) {
      return widget.preferences.aiNotesContextCount > 0;
    }
    final said = nexSearchFold(
      _turns
          .lastWhere(
            (turn) =>
                turn.role == ChatRole.user &&
                !turn.content.startsWith('<<<NOTES'),
            orElse: () => const ChatMessage(role: ChatRole.user, content: ''),
          )
          .content
          .toLowerCase(),
    );
    final words = nexSearchFold(
      (lookup.tagName ?? lookup.threadName ?? lookup.text ?? '').toLowerCase(),
    ).split(RegExp(r'[\s,.:;!?،؛؟"«»()]+')).where((word) => word.length >= 2);
    // A shared stem is enough: "bills" asked, "bill" searched.
    return words.any(
      (word) => said.contains(word.length > 4 ? word.substring(0, 4) : word),
    );
  }

  void _remember(Iterable<Note> notes) {
    for (final note in notes) {
      _notes[note.id.toLowerCase()] = note;
      _given.add(note.id);
    }
  }

  Future<String?> _ask() {
    final generation = _sendGeneration;
    return NexDisclosureLog.about(() async {
      final turns = await _cycleAsOfNow(List.of(_turns));
      // Stop may arrive while local context is being refreshed, before an
      // HTTP request exists to abort. Never start that cancelled request.
      if (!mounted || generation != _sendGeneration) return null;
      final focused = widget.focus;
      final attachments = focused == null || !_imageAccess
          ? const <NexChatAttachment>[]
          : await (_focusedImages ??= _imagesFor(focused));
      if (!mounted || generation != _sendGeneration) return null;
      var reply = await _adapter.chat(turns, options: _options(attachments));
      if (reply != null && hasInvalidAssistantAction(reply)) {
        if (!mounted || generation != _sendGeneration) return null;
        reply = await _adapter.chat([
          ...turns,
          const ChatMessage(
            role: ChatRole.user,
            content:
                'Your last reply contained an invalid internal action. Answer the '
                'question using the supplied facts, or emit a valid nex action. '
                'For counts only use {"action":"search","query":""}. '
                'Do not show internal protocol to the user.',
          ),
        ], options: _options(attachments));
        if (reply != null && hasInvalidAssistantAction(reply)) return null;
      }
      return reply;
    }, notes: _given);
  }

  /// [turns] with every «Cycle» lookup in them brought up to date — see
  /// [nexCycleFindingsAsOfNow]. Only what is sent changes; the thread on
  /// screen and on disk keeps what was read at the time.
  Future<List<ChatMessage>> _cycleAsOfNow(List<ChatMessage> turns) async {
    if (!_adapter.answersOnDevice) turns = withoutPhoneReads(turns);
    bool hasCycle(ChatMessage turn) =>
        turn.role == ChatRole.user &&
        turn.content.startsWith('<<<NOTES\n') &&
        (turn.content.contains('\nCycle: ') ||
            turn.content.contains('\nCycle ('));
    if (!turns.any(hasCycle)) return turns;
    final String current;
    try {
      current = await nexCycleSummaryForAssistant(
        services: widget.services,
        preferences: widget.preferences,
      );
    } catch (_) {
      return turns;
    }
    return [
      for (final turn in turns)
        hasCycle(turn)
            ? ChatMessage(
                role: turn.role,
                content: nexCycleFindingsAsOfNow(turn.content, current),
              )
            : turn,
    ];
  }

  /// Writes the conversation after every exchange. Fire-and-forget: a thread
  /// that fails to save is not worth interrupting the conversation over.
  void _persist() => unawaited(_saveTurns());

  Future<void> _saveTurns() async {
    try {
      await widget.history.save(_threadId, List.of(_turns));
    } catch (error) {
      unawaited(NexCrashLog.handled('chat.history', error));
    }
  }

  void _stopSending() {
    if (!_sending) return;
    ++_sendGeneration;
    _adapter.cancelChat();
    _rebuild(() {
      _sending = false;
      _retryText = _activeQuestion;
      _failure = AppLocalizations.of(context).chatStopped;
      _lookups = const [];
    });
    _persist();
  }

  /// Opens the assistant's own settings over the chat.
  ///
  /// Over rather than instead: unlike history, nothing here replaces the
  /// conversation, so the thread is still underneath and still there when the
  /// panel closes. The sheet rebuilds on the way back because every one of
  /// these settings changes what the next answer will be.
  Future<void> _openSettings() async {
    await AssistantSettingsPanel.show(context, preferences: widget.preferences);
    if (mounted) _rebuild(() {});
  }

  /// Swaps this sheet for a saved conversation, or a fresh one.
  ///
  /// Replaces rather than stacks: two assistant sheets on top of each other
  /// is two conversations both claiming to be the one on screen, and the one
  /// underneath would keep saving itself over the one above.
  Future<void> _openHistory() async {
    _composerFocus.unfocus();
    final chosen = await ChatHistorySheet.show(
      context,
      history: widget.history,
      activeThreadId: _threadId,
    );
    if (chosen == null || !mounted) return;
    Navigator.pop(context);
    await AiChatSheet.show(
      context,
      preferences: widget.preferences,
      services: widget.services,
      history: widget.history,
      resume: chosen.thread,
    );
  }

  /// After the frame that added the message, not before it — the list has to
  /// have grown before there is anywhere new to scroll to.
  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final scroll = _scroll;
      if (scroll == null || !scroll.hasClients) return;
      scroll.animateTo(
        scroll.position.maxScrollExtent,
        duration: NexMotion.standard,
        curve: NexMotion.curve,
      );
    });
  }
}
