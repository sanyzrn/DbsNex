part of '../ai_chat_sheet.dart';

/// Read-only lookups requested by the assistant, with consent checks and
/// disclosure logging.
extension _ChatLookups on _AiChatSheetState {
  Future<void> _runLookups() async {
    final generation = _sendGeneration;
    final queries = _lookups;
    _lookups = const [];
    if (_searchRounds >= 2 || queries.isEmpty) return;
    _searchRounds++;

    final findings = StringBuffer();
    for (final lookup in queries) {
      if (!mounted || generation != _sendGeneration) return;
      switch (lookup.kind) {
        case AssistantActionKind.cycle:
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
        case AssistantActionKind.threads:
          findings.writeln('Threads:');
          try {
            final threads = await widget.services.threads();
            if (threads.isEmpty) findings.writeln('(none)');
            for (final thread in threads) {
              final count = (await widget.services.threadNotes(thread.id))
                  .length;
              findings.writeln('- ${thread.name} ($count notes)');
            }
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.tags:
          findings.writeln('Tags:');
          try {
            final usage = await widget.services.tagUsage();
            final seen = <String>{};
            final entries = <String>[];
            for (final entry in usage) {
              seen.add(entry.tag.id);
              entries.add('#${entry.tag.name} (${entry.count})');
            }
            for (final tag in await widget.services.listTags()) {
              if (seen.add(tag.id)) entries.add('#${tag.name} (0)');
            }
            findings.writeln(entries.isEmpty ? '(none)' : entries.join(' '));
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.folders:
          findings.writeln('Folders:');
          try {
            final index = await widget.services.worker.folderIndex();
            _folderIndex = index;
            if (index.folders.isEmpty) {
              findings.writeln('(none)');
            } else {
              final counts = <String, int>{};
              for (final f in index.folders) {
                final key = f.name.trim().toLowerCase();
                counts[key] = (counts[key] ?? 0) + 1;
              }
              final ordinal = <String, int>{};
              for (final f in index.folders) {
                final key = f.name.trim().toLowerCase();
                final num = (ordinal[key] ?? 0) + 1;
                ordinal[key] = num;
                final suffix = (counts[key] ?? 0) > 1 ? ' #$num' : '';
                final pin = f.pinned ? ', pinned' : '';
                findings.writeln(
                  '- ${f.name}$suffix (${f.members.length} notes$pin)',
                );
              }
            }
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.archived:
          findings.writeln('Archived:');
          try {
            final archived = await widget.services.listSetAside();
            if (archived.isEmpty) {
              findings.writeln('(empty)');
            } else {
              _remember(archived.take(30));
              await _knowThreads(archived.take(30));
              for (final note in archived.take(30)) {
                if (_contextLine(note) case final line?) {
                  findings.writeln(line);
                }
              }
            }
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.scheduled:
          findings.writeln('Scheduled:');
          try {
            final waiting = await widget.services.scheduledNotes();
            _waiting = waiting;
            if (waiting.isEmpty) {
              findings.writeln('(empty)');
            } else {
              for (final note in waiting.take(30)) {
                findings.writeln(scheduledContextLine(note));
              }
            }
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.commitments:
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
        case AssistantActionKind.deleted:
          findings.writeln('Recently Deleted:');
          try {
            final gone = await widget.services.deletedNotes(limit: 30);
            if (gone.isEmpty) findings.writeln('(empty)');
            _remember(gone);
            await _knowThreads(gone);
            for (final note in gone) {
              if (_contextLine(note) case final line?) findings.writeln(line);
            }
          } catch (_) {
            findings.writeln('(could not be read)');
          }
        case AssistantActionKind.search:
          await _appendSearchLookup(findings, lookup);
        default:
          break;
      }
    }
    if (!mounted || generation != _sendGeneration) return;

    _rebuild(() {
      _sending = true;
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
      _failure = null;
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

  Future<void> _appendSearchLookup(
    StringBuffer findings,
    AssistantAction lookup,
  ) async {
    if (lookup.folderName != null) {
      final name = lookup.folderName!;
      findings.writeln('Notes in folder "$name":');
      try {
        final index = await widget.services.worker.folderIndex();
        _folderIndex = index;
        final resolved = _resolveFolder(index, name);
        if (resolved == null) {
          findings.writeln('(no such folder or ambiguous name)');
          return;
        }
        final found = await widget.services.worker.folderContents(
          resolved.id,
          limit: 30,
        );
        if (found.isEmpty) {
          findings.writeln('(empty)');
          return;
        }
        _remember(found);
        await _knowThreads(found);
        for (final note in found) {
          final line = _contextLine(note, limit: 1200);
          if (line != null) findings.writeln(line);
        }
      } catch (_) {
        findings.writeln('(could not be read)');
      }
      return;
    }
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
      return;
    }
    if (lookup.text == null) {
      findings.writeln(await _libraryStatistics());
      return;
    }
    final query = lookup.text!;
    List<Note> found;
    try {
      final parsed = parseSearchQuery(query);
      final filters = SearchFilters(query: parsed.text, types: parsed.types);
      found =
          await widget.services.fusedSearch(filters) ??
          await widget.services.search(filters);
      if (parsed.types.isEmpty && found.isEmpty) {
        found = await _searchFor(query, limit: 10);
      }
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

  String _lastUserQuestion() => nexSearchFold(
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

  /// Whether the person's own words asked for [lookup] so it may run without
  /// a confirmation card. Category reads and unrequested searches wait for
  /// confirmation to prevent prompt injection from widening disclosure.
  bool _asked(AssistantAction lookup) {
    final said = _lastUserQuestion();
    switch (lookup.kind) {
      case AssistantActionKind.deleted ||
          AssistantActionKind.commitments ||
          AssistantActionKind.archived ||
          AssistantActionKind.scheduled:
        return false;
      case AssistantActionKind.folders ||
          AssistantActionKind.threads ||
          AssistantActionKind.tags ||
          AssistantActionKind.cycle:
        return true;
      case AssistantActionKind.search:
        if (lookup.text == null &&
            lookup.tagName == null &&
            lookup.threadName == null &&
            lookup.folderName == null) {
          return widget.preferences.aiNotesContextCount > 0;
        }
        if (lookup.folderName case final folder?) {
          return _sharesWord(said, folder.replaceAll(RegExp(r'\s*#\d+$'), ''));
        }
        return _sharesWord(
          said,
          lookup.tagName ?? lookup.threadName ?? lookup.text ?? '',
        );
      default:
        return true;
    }
  }

  static bool _sharesWord(String said, String phrase) {
    final words = nexSearchFold(phrase.toLowerCase())
        .split(RegExp(r'[\s,.:;!?،؛؟"«»()]+'))
        .where((word) => word.length >= 2);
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
}
