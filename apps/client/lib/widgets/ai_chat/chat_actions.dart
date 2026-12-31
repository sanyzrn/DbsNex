part of '../ai_chat_sheet.dart';

/// Carrying out what the assistant proposed, once the person agrees, plus
/// Undo for reversible writes.

class _Refused implements Exception {
  const _Refused(this.message);
  final String message;
}

extension _ChatActions on _AiChatSheetState {
  Future<void> _runPending() async {
    final actions = _pending;
    if (actions.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    _rebuild(() {
      _pending = const [];
      _sending = true;
      _undoSteps = const [];
    });
    var ok = true;
    String? refusedMessage;
    var attempted = 0;
    final writes = actions.where((action) => !action.isRead).length;
    final undoSteps = <Future<void> Function()>[];
    try {
      final now = DateTime.now();
      _checkPastTimes(actions, now, l10n);
      final loadedNotes = await _validateTargets(actions, l10n, now);

      for (final action in actions) {
        if (!action.isRead) attempted++;
        await _executeAction(action, loadedNotes, undoSteps, l10n, now);
      }
    } on _Refused catch (refused) {
      ok = false;
      refusedMessage = refused.message;
    } catch (_) {
      ok = false;
    }

    final searches = [
      for (final action in actions)
        if (action.isRead) action,
    ];
    if (ok && searches.isNotEmpty) {
      if (mounted) _rebuild(() => _sending = false);
      _searchRounds = 0;
      _lookups = searches;
      await _runLookups();
      if (searches.length == actions.length) return;
    }
    await widget.services.refreshTimeline();
    await _knowFolders();
    if (!mounted) return;
    _rebuild(() {
      _sending = false;
      _undoSteps = ok ? undoSteps : const [];
      _actionResult = ok
          ? l10n.assistantActionDone
          : refusedMessage != null
          ? (attempted > 1
                ? '${l10n.assistantActionPartlyDone(attempted - 1, writes)} $refusedMessage'
                : refusedMessage)
          : attempted > 1
          ? l10n.assistantActionPartlyDone(attempted - 1, writes)
          : l10n.assistantActionFailed;
    });
    unawaited(_loadNotesContext());
    _toBottom();
  }

  Future<void> _undoLastActions() async {
    final steps = _undoSteps;
    if (steps.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    _rebuild(() {
      _undoSteps = const [];
      _sending = true;
    });
    var ok = true;
    for (final step in steps.reversed) {
      try {
        await step();
      } catch (_) {
        ok = false;
      }
    }
    await widget.services.refreshTimeline();
    await _knowFolders();
    if (!mounted) return;
    _rebuild(() {
      _sending = false;
      _actionResult = ok
          ? l10n.assistantActionUndone
          : l10n.assistantUndoUnavailable;
    });
    unawaited(_loadNotesContext());
    _toBottom();
  }

  void _checkPastTimes(
    List<AssistantAction> actions,
    DateTime now,
    AppLocalizations l10n,
  ) {
    for (final action in actions) {
      final isOneOffReminder =
          (action.kind == AssistantActionKind.remind ||
              action.kind == AssistantActionKind.create) &&
          action.repeat == NoteRepeat.once &&
          action.at != null &&
          !action.at!.isAfter(now);
      final isPastDelivery =
          action.kind == AssistantActionKind.create &&
          action.deliverAt != null &&
          !action.deliverAt!.isAfter(now);
      final isPastArchive =
          action.kind == AssistantActionKind.archive &&
          action.at != null &&
          !action.at!.isAfter(now);
      final isPastSchedule =
          action.kind == AssistantActionKind.schedule &&
          action.at != null &&
          !action.at!.isAfter(now);
      final isPastSnooze =
          action.kind == AssistantActionKind.commitmentSnooze &&
          action.at != null &&
          !action.at!.isAfter(now);
      if (isOneOffReminder ||
          isPastDelivery ||
          isPastArchive ||
          isPastSchedule ||
          isPastSnooze) {
        throw _Refused(l10n.assistantReminderPastFailed);
      }
    }
  }

  Future<Map<String, Note>> _validateTargets(
    List<AssistantAction> actions,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final loaded = <String, Note>{};
    final activeIds = <String>{
      for (final action in actions)
        if (action.kind != AssistantActionKind.restore &&
            action.kind != AssistantActionKind.sendNow &&
            action.kind != AssistantActionKind.discardScheduled &&
            action.kind != AssistantActionKind.schedule)
          ...action.noteTargets,
    };
    for (final id in activeIds) {
      final note = await widget.services.getById(id);
      if (note == null) {
        throw StateError('an action names a note that is not there');
      }
      loaded[id] = note;
    }

    // Archived notes are read-only until unarchived; caption applies only to
    // non-text/non-checklist notes.
    for (final action in actions) {
      if (_editsArchived(action.kind)) {
        for (final id in action.noteTargets) {
          if (loaded[id]?.isSetAside(now) == true) {
            throw _Refused(l10n.assistantArchivedReadOnly);
          }
        }
      }
      if (action.kind == AssistantActionKind.unarchive) {
        final note = loaded[action.noteId!];
        if (note == null || !note.isSetAside(now)) {
          throw StateError('note is not archived');
        }
      }
      if (action.kind == AssistantActionKind.caption) {
        final note = loaded[action.noteId!];
        if (note == null ||
            note.type == NoteType.text ||
            note.type == NoteType.checklist) {
          throw _Refused(l10n.assistantCaptionOnlyMedia);
        }
      }
    }

    // Scheduled notes validation.
    final scheduledActions = actions.where(
      (a) =>
          a.kind == AssistantActionKind.sendNow ||
          a.kind == AssistantActionKind.discardScheduled ||
          (a.kind == AssistantActionKind.schedule && a.noteId != null),
    );
    if (scheduledActions.isNotEmpty) {
      final waiting = await widget.services.scheduledNotes();
      _waiting = waiting;
      final waitingIds = {for (final item in waiting) item.id};
      for (final action in scheduledActions) {
        final id = action.noteId!;
        if (action.kind == AssistantActionKind.sendNow ||
            action.kind == AssistantActionKind.discardScheduled) {
          if (!waitingIds.contains(id)) {
            throw StateError('scheduled note not found');
          }
          continue;
        }
        if (waitingIds.contains(id)) continue;
        final note = await widget.services.getById(id);
        if (note == null) throw StateError('note not found');
        if (note.isSetAside(now)) {
          throw _Refused(l10n.assistantArchivedReadOnly);
        }
        if (note.type != NoteType.text ||
            note.attachmentCount > 0 ||
            (note.content ?? '').trim().isEmpty) {
          throw _Refused(l10n.assistantScheduleNotAllowed);
        }
        loaded[id] = note;
      }
    }

    // Trash validation.
    final restoring = <String>{
      for (final action in actions)
        if (action.kind == AssistantActionKind.restore) ?action.noteId,
    };
    if (restoring.isNotEmpty) {
      final deleted = {
        for (final note in await widget.services.deletedNotes()) note.id,
      };
      if (!restoring.every(deleted.contains)) {
        throw StateError('restore target not in trash');
      }
    }

    // Folder validation against fresh index.
    final needsFolder = actions.any(
      (a) =>
          a.kind == AssistantActionKind.folder ||
          a.kind == AssistantActionKind.unfolder ||
          a.kind == AssistantActionKind.renameFolder ||
          a.kind == AssistantActionKind.pinFolder ||
          a.kind == AssistantActionKind.deleteFolder,
    );
    if (needsFolder) {
      final index = await widget.services.worker.folderIndex();
      _folderIndex = index;
      for (final action in actions) {
        if (action.kind == AssistantActionKind.folder &&
            _isAmbiguousFolder(index, action.folderName!)) {
          throw StateError('ambiguous folder name');
        }
        if (action.kind == AssistantActionKind.unfolder) {
          if (!index.owner.containsKey(action.noteId!)) {
            throw StateError('note is not in a folder');
          }
        }
        if (action.kind == AssistantActionKind.renameFolder ||
            action.kind == AssistantActionKind.pinFolder ||
            action.kind == AssistantActionKind.deleteFolder) {
          if (_resolveFolder(index, action.folderName!) == null) {
            throw StateError('folder not found or ambiguous');
          }
        }
      }
    }

    // Thread validation.
    final needsThreads = actions.any(
      (a) =>
          a.kind == AssistantActionKind.threadRemove ||
          a.kind == AssistantActionKind.threadRename ||
          a.kind == AssistantActionKind.threadDelete,
    );
    if (needsThreads) {
      final threadNames = {
        for (final thread in await widget.services.threads())
          thread.name.trim().toLowerCase(),
      };
      for (final action in actions) {
        if ((action.kind == AssistantActionKind.threadRemove ||
                action.kind == AssistantActionKind.threadRename ||
                action.kind == AssistantActionKind.threadDelete) &&
            !threadNames.contains(action.threadName!.trim().toLowerCase())) {
          throw StateError('thread not found');
        }
      }
    }

    // Tag validation.
    final tagNames = <String>{
      for (final action in actions)
        if (action.tagName case final name?) name.toLowerCase(),
      for (final action in actions)
        if (action.kind == AssistantActionKind.mergeTag)
          if (action.text case final into?) into.toLowerCase(),
    };
    if (tagNames.isNotEmpty) {
      final known = {
        for (final tag in await widget.services.listTags())
          tag.name.toLowerCase(),
      };
      if (!tagNames.every(known.contains)) {
        throw StateError('tag not found');
      }
    }

    // Commitment validation (including paused & early-window refusals).
    final namedCommitments = actions.where(
      (a) =>
          a.kind == AssistantActionKind.commitmentMet ||
          a.kind == AssistantActionKind.commitmentDelete ||
          a.kind == AssistantActionKind.commitmentSkip ||
          a.kind == AssistantActionKind.commitmentSnooze ||
          a.kind == AssistantActionKind.commitmentPause,
    );
    if (namedCommitments.isNotEmpty) {
      final all = await widget.services.commitments();
      final byName = {for (final c in all) c.title.toLowerCase(): c};
      for (final action in namedCommitments) {
        final item = byName[action.commitmentName!.toLowerCase()];
        if (item == null) throw StateError('commitment not found');
        if (action.kind == AssistantActionKind.commitmentMet) {
          if (item.paused) throw _Refused(l10n.assistantCommitmentPaused);
          if (!item.canComplete(now)) {
            final opens = nexDisplayDate(
              item.completionOpensAt,
              solar: widget.preferences.solarCalendar,
              persian: l10n.localeName == 'fa',
              time: true,
            );
            throw _Refused(l10n.assistantCommitmentNotYet(opens));
          }
        }
      }
    }

    return loaded;
  }

  static bool _editsArchived(AssistantActionKind kind) => switch (kind) {
    AssistantActionKind.edit ||
    AssistantActionKind.append ||
    AssistantActionKind.caption ||
    AssistantActionKind.check ||
    AssistantActionKind.toChecklist ||
    AssistantActionKind.merge ||
    AssistantActionKind.schedule => true,
    _ => false,
  };

  Future<void> _executeAction(
    AssistantAction action,
    Map<String, Note> loadedNotes,
    List<Future<void> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    switch (action.kind) {
      case AssistantActionKind.create:
        await _createNote(action, l10n);
      case AssistantActionKind.edit:
        await _editNote(action, loadedNotes[action.noteId!]!, l10n);
      case AssistantActionKind.append:
        await _appendNote(action, loadedNotes[action.noteId!]!, l10n);
      case AssistantActionKind.caption:
        await _setCaption(action, loadedNotes[action.noteId!]!, l10n);
      case AssistantActionKind.emoji:
        final note = loadedNotes[action.noteId!]!;
        final prior = note.emoji;
        await widget.services.setNoteEmoji(note.id, action.emoji);
        undoSteps.add(() => widget.services.setNoteEmoji(note.id, prior));
      case AssistantActionKind.delete:
        final id = action.noteId!;
        await widget.services.deleteNote(id);
        undoSteps.add(() => widget.services.undelete(id));
      case AssistantActionKind.archive:
        final id = action.noteId!;
        await widget.services.setAside(id, until: action.at);
        undoSteps.add(() => widget.services.bringBack(id));
      case AssistantActionKind.unarchive:
        final note = loadedNotes[action.noteId!]!;
        final priorUntil = note.setAsideUntil;
        await widget.services.bringBack(note.id);
        undoSteps.add(
          () => widget.services.setAside(note.id, until: priorUntil),
        );
      case AssistantActionKind.schedule:
        await _schedule(action, l10n);
      case AssistantActionKind.sendNow:
        await widget.services.releaseScheduledNow(action.noteId!);
      case AssistantActionKind.discardScheduled:
        final id = action.noteId!;
        await widget.services.discardScheduled(id);
        undoSteps.add(() => widget.services.undelete(id));
      case AssistantActionKind.tag:
        await _applyTags(action);
      case AssistantActionKind.merge:
        await _merge(action, loadedNotes, l10n);
      case AssistantActionKind.toChecklist:
        await _toChecklist(action, loadedNotes[action.noteId!]!, l10n);
      case AssistantActionKind.check:
        await _check(action);
      case AssistantActionKind.setting:
        await _applySetting(action, undoSteps, l10n);
      case AssistantActionKind.remind:
        await widget.services.setDueAt(
          action.noteId!,
          action.at,
          repeat: action.repeat,
          clears: action.clears,
        );
      case AssistantActionKind.pin:
        final note = loadedNotes[action.noteId!]!;
        final wasPinned = note.pinnedAt != null;
        if (action.flag ?? true) {
          if (!await widget.services.pinNote(note.id)) {
            throw _Refused(l10n.assistantPinLimitReached);
          }
          undoSteps.add(() async {
            if (!wasPinned) await widget.services.unpinNote(note.id);
          });
        } else {
          await widget.services.unpinNote(note.id);
          undoSteps.add(() async {
            if (wasPinned) await widget.services.pinNote(note.id);
          });
        }
      case AssistantActionKind.title:
        final note = loadedNotes[action.noteId!]!;
        final prior = note.title;
        await widget.services.setTitle(note.id, action.text);
        undoSteps.add(() => widget.services.setTitle(note.id, prior));
      case AssistantActionKind.restore:
        await widget.services.undelete(action.noteId!);
      case AssistantActionKind.folder:
        final receipt = await _moveToFolder(action.noteId!, action.folderName!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() => widget.services.changeFolder(receipt));
      case AssistantActionKind.unfolder:
        final receipt = await _removeFromFolder(action.noteId!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() => widget.services.changeFolder(receipt));
      case AssistantActionKind.renameFolder:
        final undo = await _renameFolder(action.folderName!, action.text!);
        if (undo == null) throw StateError('folder change refused');
        undoSteps.add(undo);
      case AssistantActionKind.pinFolder:
        final undo = await _pinFolder(action.folderName!, action.flag ?? true);
        if (undo == null) throw StateError('folder change refused');
        undoSteps.add(undo);
      case AssistantActionKind.deleteFolder:
        final receipt = await _deleteFolder(
          action.folderName!,
          deleteNotes: action.flag ?? false,
        );
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() => widget.services.changeFolder(receipt));
      case AssistantActionKind.renameTag:
        await _renameTag(action);
      case AssistantActionKind.tagColor:
        await _setTagColor(action);
      case AssistantActionKind.deleteTag:
        await _deleteTag(action);
      case AssistantActionKind.mergeTag:
        await _mergeTag(action);
      case AssistantActionKind.commitment:
        await _saveCommitment(action);
      case AssistantActionKind.commitmentMet:
        final met = await _commitmentByName(action.commitmentName);
        if (met == null) throw StateError('commitment not found');
        final updated = await widget.services.markCommitmentMet(met.id);
        if (updated == null) {
          final opens = nexDisplayDate(
            met.completionOpensAt,
            solar: widget.preferences.solarCalendar,
            persian: l10n.localeName == 'fa',
            time: true,
          );
          throw _Refused(
            met.paused
                ? l10n.assistantCommitmentPaused
                : l10n.assistantCommitmentNotYet(opens),
          );
        }
        undoSteps.add(() => _restoreCommitment(met, updated.rev));
      case AssistantActionKind.commitmentSkip:
        final undo = await _skipCommitment(action, now);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentSnooze:
        final undo = await _snoozeCommitment(action, now);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentPause:
        final undo = await _pauseCommitment(action, now);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentDelete:
        final gone = await _commitmentByName(action.commitmentName);
        if (gone != null) {
          await widget.services.deleteCommitment(gone.id);
        }
      case AssistantActionKind.thread:
        await _addToThread(action);
        _threadsOf.clear();
      case AssistantActionKind.threadRemove:
        await _removeFromThread(action);
        _threadsOf.clear();
      case AssistantActionKind.threadRename:
        await _renameThread(action);
        _threadsOf.clear();
      case AssistantActionKind.threadDelete:
        await _deleteThread(action);
        _threadsOf.clear();
      case AssistantActionKind.search ||
          AssistantActionKind.threads ||
          AssistantActionKind.cycle ||
          AssistantActionKind.tags ||
          AssistantActionKind.folders ||
          AssistantActionKind.archived ||
          AssistantActionKind.scheduled ||
          AssistantActionKind.commitments ||
          AssistantActionKind.deleted:
        break;
    }
  }
}
