part of '../ai_chat_sheet.dart';

/// Asking and answering: sending a turn, voice, conversation controls, and
/// preloading confirmation metadata.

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
  bool get _canSpeak =>
      widget.preferences.effectiveAiCapabilities.transcription &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      widget.preferences.aiProvider.isUsable &&
      widget.preferences.aiProvider.supportsTranscription;

  Future<void> _speak() async {
    if (!_canSpeak || _sending || _transcribing || _voice != null) return;
    final recorder = AudioRecorder();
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
    _voiceLimit = Timer(const Duration(minutes: 2), () {
      if (_voice == recorder) unawaited(_finishSpeaking());
    });
  }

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
    final existing = _input.text.trimRight();
    final said = existing.isEmpty ? text : '$existing $text';
    if (widget.preferences.aiVoiceReview) {
      _input.text = said;
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
      return;
    }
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
      _pendingImpact = const _PendingImpact(ready: true, failed: false);
      _pendingMetaGeneration++;
      _actionResult = null;
      _undoSteps = const [];
      _searchRounds = 0;
      if (!retry) _input.clear();
    });
    _toBottom();

    await _saveTurns();
    if (!mounted || generation != _sendGeneration) return;
    await _retrieveFor(trimmed);
    if (!mounted || generation != _sendGeneration) return;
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
        final local = _adapter.localFailure;
        _failure =
            requestError ??
            (_adapter.lastReplyTruncated ? l10n.chatIncompleteReply : null) ??
            (local != null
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
      _pendingImpact = _needsSensitiveMeta(_pending)
          ? const _PendingImpact(ready: false, failed: false)
          : _PendingImpact(
              ready: true,
              failed: false,
              folderIndex: _folderIndex,
              waiting: _waiting,
            );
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
    if (_pending.isNotEmpty) unawaited(_preparePendingMeta(_pending));
    _persist();
    unawaited(_resolveCitations());
    _toBottom();
    if (_lookups.isNotEmpty) await _runLookups();
  }

  /// Preloads fresh folders, tag counts, and waiting scheduled notes needed to
  /// display accurate impact counts and gate sensitive confirmation cards.
  Future<void> _preparePendingMeta(List<AssistantAction> actions) async {
    final generation = ++_pendingMetaGeneration;
    if (actions.isEmpty) {
      if (mounted) {
        _rebuild(() {
          _pendingImpact = const _PendingImpact(ready: true, failed: false);
        });
      }
      return;
    }
    final sensitive = _needsSensitiveMeta(actions);
    final needsFolders = actions.any(
      (a) =>
          a.kind == AssistantActionKind.folder ||
          a.kind == AssistantActionKind.unfolder ||
          a.kind == AssistantActionKind.renameFolder ||
          a.kind == AssistantActionKind.pinFolder ||
          a.kind == AssistantActionKind.deleteFolder,
    );
    final needsTags = actions.any(
      (a) =>
          a.kind == AssistantActionKind.deleteTag ||
          a.kind == AssistantActionKind.mergeTag,
    );
    final needsWaiting = actions.any(
      (a) =>
          a.kind == AssistantActionKind.schedule ||
          a.kind == AssistantActionKind.sendNow ||
          a.kind == AssistantActionKind.discardScheduled,
    );
    if (sensitive && mounted) {
      _rebuild(() {
        _pendingImpact = const _PendingImpact(ready: false, failed: false);
      });
    }
    try {
      FolderIndex? freshFolders;
      final confirmedFolders = <String, HomeFolder>{};
      if (needsFolders) {
        freshFolders = await widget.services.worker.folderIndex();
        _folderIndex = freshFolders;
        for (final action in actions) {
          if (action.kind == AssistantActionKind.deleteFolder) {
            final resolved = _resolveFolder(freshFolders, action.folderName!);
            if (resolved != null) {
              confirmedFolders[action.folderName!.toLowerCase()] = resolved;
            }
          }
        }
      }
      Map<String, int> tagCounts = const {};
      if (needsTags) {
        tagCounts = await _loadLiveTagCounts();
      }
      List<ScheduledNote> waiting = _waiting;
      if (needsWaiting) {
        waiting = await widget.services.scheduledNotes();
        _waiting = waiting;
      }
      if (!mounted || generation != _pendingMetaGeneration) return;
      _rebuild(() {
        _pendingImpact = _PendingImpact(
          ready: true,
          failed: false,
          tagCounts: tagCounts,
          folderIndex: freshFolders ?? _folderIndex,
          confirmedFolders: confirmedFolders,
          waiting: waiting,
        );
      });
    } catch (_) {
      if (!mounted || generation != _pendingMetaGeneration) return;
      _rebuild(() {
        _pendingImpact = _PendingImpact(
          ready: !sensitive,
          failed: sensitive,
          folderIndex: _folderIndex,
          waiting: _waiting,
        );
      });
    }
  }

  void _dismissAllPending() {
    _pendingMetaGeneration++;
    _rebuild(() {
      _pending = const [];
      _pendingImpact = const _PendingImpact(ready: true, failed: false);
    });
  }

  void _dismissPendingIndices(List<int> indices) {
    final drop = indices.toSet();
    if (drop.isEmpty) return;
    _rebuild(() {
      _pending = [
        for (var i = 0; i < _pending.length; i++)
          if (!drop.contains(i)) _pending[i],
      ];
      if (_pending.isEmpty) {
        _pendingMetaGeneration++;
        _pendingImpact = const _PendingImpact(ready: true, failed: false);
      } else if (!_needsSensitiveMeta(_pending)) {
        _pendingImpact = _pendingImpact.copyWith(ready: true, failed: false);
      }
    });
  }

  void _newConversation() {
    ++_sendGeneration;
    _adapter.cancelChat();
    _rebuild(() {
      _sending = false;
      _turns.clear();
      _pending = const [];
      _pendingImpact = const _PendingImpact(ready: true, failed: false);
      _pendingMetaGeneration++;
      _lookups = const [];
      _actionResult = null;
      _undoSteps = const [];
      _failure = null;
      _retryText = null;
      _retrieved = '';
      _retrievedNotes = const [];
      _libraryStatsLine = '';
      _threadsOf.clear();
      _threadId = newUuidV7();
    });
    unawaited(_loadNotesContext());
  }

  Future<void> _regenerateLast() async {
    if (_sending) return;
    final lastUser = _turns.lastIndexWhere(
      (turn) =>
          turn.role == ChatRole.user && !turn.content.startsWith('<<<NOTES'),
    );
    if (lastUser < 0) return;
    final question = _turns[lastUser].content;
    _rebuild(() {
      _turns.removeRange(lastUser + 1, _turns.length);
      _pending = const [];
      _pendingImpact = const _PendingImpact(ready: true, failed: false);
      _pendingMetaGeneration++;
      _actionResult = null;
      _undoSteps = const [];
      _failure = null;
    });
    await _send(question, retry: true);
  }

  Future<void> _saveReplyAsNote(String content) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    try {
      final note = await widget.services.captureText(trimmed);
      if (note != null) {
        await widget.services.refreshTimeline();
        if (mounted) {
          nexShowBanner(
            context,
            message: l10n.assistantSavedAsNote,
            haptics: widget.preferences.haptics,
          );
        }
        return;
      }
    } catch (_) {}
    if (mounted) {
      nexShowBanner(
        context,
        message: l10n.captureFailed,
        kind: NexBannerKind.failed,
        haptics: widget.preferences.haptics,
      );
    }
  }

  Future<void> _readCycleFirst(String question) async {
    final generation = _sendGeneration;
    if (!_adapter.answersOnDevice || !looksLikeCycleQuestion(question)) return;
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

  static const _readOnPhone = nexReadOnPhoneMark;

  Future<String?> _ask() {
    final generation = _sendGeneration;
    return NexDisclosureLog.about(() async {
      final turns = await _cycleAsOfNow(List.of(_turns));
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

  Future<void> _openSettings() async {
    await AssistantSettingsPanel.show(context, preferences: widget.preferences);
    if (mounted) _rebuild(() {});
  }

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
