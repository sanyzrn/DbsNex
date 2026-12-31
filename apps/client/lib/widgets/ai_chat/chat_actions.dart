part of '../ai_chat_sheet.dart';

/// Carrying out confirmed assistant actions against fresh live state,
/// revalidating sensitive impact snapshots, and preserving Undo across partial
/// failures.

class _Refused implements Exception {
  const _Refused(this.message);
  final String message;
}

extension _ChatActions on _AiChatSheetState {
  Future<void> _runPending() async {
    final actions = _pending;
    if (actions.isEmpty) return;
    final confirmedImpact = _pendingImpact;
    final l10n = AppLocalizations.of(context);
    if (_needsSensitiveMeta(actions) &&
        (!confirmedImpact.ready || confirmedImpact.failed)) {
      _rebuild(() {
        _actionResult = l10n.assistantImpactLoadFailed;
      });
      return;
    }
    _rebuild(() {
      _pending = const [];
      _pendingImpact = const _PendingImpact(ready: true, failed: false);
      _pendingMetaGeneration++;
      _sending = true;
      _undoSteps = const [];
    });
    var ok = true;
    String? refusedMessage;
    var succeededWrites = 0;
    final writes = actions.where((action) => !action.isRead).length;
    final undoSteps = <Future<bool> Function()>[];
    final undoCtx = _UndoContext();
    try {
      final now = DateTime.now();
      _checkPastTimes(actions, now, l10n);
      await _preflightBatch(actions, confirmedImpact, l10n, now);

      for (final action in actions) {
        await _executeAction(
          action,
          confirmedImpact,
          undoSteps,
          undoCtx,
          l10n,
          now,
        );
        if (!action.isRead) succeededWrites++;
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
      // Preserve Undo for every reversible action that succeeded, even when a
      // later action in the batch failed.
      _undoSteps = undoSteps;
      _actionResult = ok
          ? l10n.assistantActionDone
          : succeededWrites > 0
          ? (refusedMessage != null
                ? '${l10n.assistantActionPartlyDone(succeededWrites, writes)} '
                      '$refusedMessage'
                : l10n.assistantActionPartlyDone(succeededWrites, writes))
          : (refusedMessage ?? l10n.assistantActionFailed);
    });
    unawaited(_loadNotesContext());
    _toBottom();
  }

  Future<void> _executeAction(
    AssistantAction action,
    _PendingImpact confirmedImpact,
    List<Future<bool> Function()> undoSteps,
    _UndoContext undoCtx,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    switch (action.kind) {
      case AssistantActionKind.create:
        await _createNote(action, undoSteps, l10n);
      case AssistantActionKind.edit:
        await _editNote(action, undoSteps, l10n, now);
      case AssistantActionKind.append:
        await _appendNote(action, undoSteps, l10n, now);
      case AssistantActionKind.caption:
        await _setCaption(action, undoSteps, l10n, now);
      case AssistantActionKind.emoji:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final prior = note.emoji;
        await widget.services.setNoteEmoji(note.id, action.emoji);
        final expectedEmoji = (await widget.services.getById(note.id))?.emoji;
        if (prior == expectedEmoji) return;
        undoSteps.add(
          () => _undoEmoji(note.id, prior: prior, expected: expectedEmoji),
        );
      case AssistantActionKind.delete:
        final id = action.noteId!;
        final note = await widget.services.getById(id);
        if (note == null) throw StateError('note not found');
        final wasPinned = note.pinnedAt != null;
        await widget.services.deleteNote(id);
        final stamp = await _captureTrashStamp(id);
        if (stamp == null) return;
        undoSteps.add(
          () => _undoDeleteNote(
            id,
            stamp: stamp,
            wasPinned: wasPinned,
            undoCtx: undoCtx,
          ),
        );
      case AssistantActionKind.archive:
        final id = action.noteId!;
        final note = await widget.services.getById(id);
        if (note == null) throw StateError('note not found');
        final priorSetAside = note.isSetAside(now);
        final priorUntil = note.setAsideUntil;
        final wasPinned = note.pinnedAt != null;
        final archived = await widget.services.setAside(id, until: action.at);
        if (!archived) throw _Refused(l10n.assistantActionFailed);
        final after = await widget.services.getById(id);
        final expectedAt = after?.setAsideAt;
        final expectedUntil = after?.setAsideUntil;
        undoSteps.add(
          () => _undoArchiveNote(
            id,
            priorSetAside: priorSetAside,
            priorUntil: priorUntil,
            wasPinned: wasPinned,
            expectedAt: expectedAt,
            expectedUntil: expectedUntil,
            undoCtx: undoCtx,
          ),
        );
      case AssistantActionKind.unarchive:
        final note = await widget.services.getById(action.noteId!);
        if (note == null || !note.isSetAside(now)) {
          throw StateError('note is not archived');
        }
        final priorUntil = note.setAsideUntil;
        await widget.services.bringBack(note.id);
        final postSnapshot = await _captureNoteSnapshot(note.id);
        if (postSnapshot == null) return;
        undoSteps.add(
          () => _undoUnarchiveNote(
            note.id,
            priorUntil: priorUntil,
            postSnapshot: postSnapshot,
            undoCtx: undoCtx,
          ),
        );
      case AssistantActionKind.schedule:
        await _schedule(action, undoSteps, l10n, now);
      case AssistantActionKind.sendNow:
        final released = await widget.services.releaseScheduledNow(
          action.noteId!,
        );
        if (released == null) throw StateError('scheduled note not found');
      case AssistantActionKind.discardScheduled:
        final id = action.noteId!;
        final priorReleaseAt = (await widget.services.scheduledNotes())
            .where((s) => s.id == id)
            .firstOrNull
            ?.releaseAt;
        await widget.services.discardScheduled(id);
        final stamp = await _captureTrashStamp(id);
        if (stamp == null) return;
        undoSteps.add(
          () => _undoDiscardScheduled(
            id,
            stamp: stamp,
            priorReleaseAt: priorReleaseAt,
            undoCtx: undoCtx,
          ),
        );
      case AssistantActionKind.tag:
        await _applyTags(action, undoSteps);
      case AssistantActionKind.merge:
        await _merge(action, undoSteps, undoCtx, l10n, now);
      case AssistantActionKind.toChecklist:
        await _toChecklist(action, undoSteps, undoCtx, l10n, now);
      case AssistantActionKind.check:
        await _check(action, undoSteps, l10n, now);
      case AssistantActionKind.setting:
        await _applySetting(action, undoSteps, l10n);
      case AssistantActionKind.remind:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final priorDue = note.dueAt;
        final priorRepeat = note.dueRepeat;
        final priorClears = note.dueClears;
        await widget.services.setDueAt(
          note.id,
          action.at,
          repeat: action.repeat,
          clears: action.clears,
        );
        final after = await widget.services.getById(note.id);
        undoSteps.add(
          () => _undoRemind(
            note.id,
            priorDue: priorDue,
            priorRepeat: priorRepeat,
            priorClears: priorClears,
            expectedDue: after?.dueAt,
            expectedRepeat: after?.dueRepeat ?? NoteRepeat.once,
            expectedClears: after?.dueClears ?? false,
          ),
        );
      case AssistantActionKind.pin:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final wasPinned = note.pinnedAt != null;
        final wantPin = action.flag ?? true;
        if (wantPin == wasPinned) return;
        if (wantPin) {
          if (!await widget.services.pinNote(note.id)) {
            throw _Refused(l10n.assistantPinLimitReached);
          }
        } else {
          await widget.services.unpinNote(note.id);
        }
        undoSteps.add(() => _undoPin(note.id, pinned: wantPin));
      case AssistantActionKind.title:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final prior = note.title;
        await widget.services.setTitle(note.id, action.text);
        final expectedTitle = (await widget.services.getById(note.id))?.title;
        if (prior == expectedTitle) return;
        undoSteps.add(
          () => _undoTitle(note.id, prior: prior, expected: expectedTitle),
        );
      case AssistantActionKind.restore:
        final id = action.noteId!;
        await widget.services.undelete(id);
        final restoredSnapshot = await _captureNoteSnapshot(id);
        if (restoredSnapshot == null) return;
        undoSteps.add(
          () => _undoRestoreNote(
            id,
            restoredSnapshot: restoredSnapshot,
            undoCtx: undoCtx,
          ),
        );
      case AssistantActionKind.folder:
        final receipt = await _moveToFolder(action.noteId!, action.folderName!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() => _undoFolderMove(receipt, undoCtx));
      case AssistantActionKind.unfolder:
        final receipt = await _removeFromFolder(action.noteId!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() => _undoFolderMove(receipt, undoCtx));
      case AssistantActionKind.renameFolder:
        await _renameFolder(
          action.folderName!,
          action.text!,
          undoSteps,
          undoCtx,
        );
      case AssistantActionKind.pinFolder:
        await _pinFolder(
          action.folderName!,
          action.flag ?? true,
          undoSteps,
          undoCtx,
        );
      case AssistantActionKind.deleteFolder:
        await _revalidateSensitiveAction(action, confirmedImpact, l10n);
        final confirmed =
            confirmedImpact.confirmedFolders[action.folderName!.toLowerCase()]!;
        final receipt = await _deleteFolder(
          confirmed,
          deleteNotes: action.flag ?? false,
        );
        if (receipt == null) throw _Refused(l10n.assistantImpactChanged);
        undoSteps.add(() => _undoFolderDelete(receipt, undoCtx));
      case AssistantActionKind.renameTag:
        await _renameTag(action, undoSteps);
      case AssistantActionKind.tagColor:
        await _setTagColor(action, undoSteps);
      case AssistantActionKind.deleteTag:
        await _revalidateSensitiveAction(action, confirmedImpact, l10n);
        await _deleteTag(action);
      case AssistantActionKind.mergeTag:
        await _revalidateSensitiveAction(action, confirmedImpact, l10n);
        await _mergeTag(action);
      case AssistantActionKind.commitment:
        await _saveCommitment(action, undoSteps, undoCtx);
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
        undoSteps.add(() => _restoreCommitment(met, updated.rev, undoCtx));
      case AssistantActionKind.commitmentSkip:
        final undo = await _skipCommitment(action, now, undoCtx);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentSnooze:
        final undo = await _snoozeCommitment(action, now, undoCtx);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentPause:
        final undo = await _pauseCommitment(action, now, undoCtx);
        if (undo != null) undoSteps.add(undo);
      case AssistantActionKind.commitmentDelete:
        final gone = await _commitmentByName(action.commitmentName);
        if (gone != null) await widget.services.deleteCommitment(gone.id);
      case AssistantActionKind.thread:
        await _addToThread(action, undoSteps);
        _threadsOf.clear();
      case AssistantActionKind.threadRemove:
        await _removeFromThread(action, undoSteps);
        _threadsOf.clear();
      case AssistantActionKind.threadRename:
        await _renameThread(action, undoSteps);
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
