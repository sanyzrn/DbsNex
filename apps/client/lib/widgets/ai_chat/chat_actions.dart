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
    try {
      final now = DateTime.now();
      _checkPastTimes(actions, now, l10n);
      await _preflightBatch(actions, confirmedImpact, l10n, now);

      for (final action in actions) {
        await _executeAction(action, confirmedImpact, undoSteps, l10n, now);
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

  Future<void> _undoLastActions() async {
    final steps = _undoSteps;
    if (steps.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    _rebuild(() {
      _undoSteps = const [];
      _sending = true;
    });
    var undone = 0;
    for (final step in steps.reversed) {
      try {
        if (await step()) undone++;
      } catch (_) {}
    }
    await widget.services.refreshTimeline();
    await _knowFolders();
    if (!mounted) return;
    _rebuild(() {
      _sending = false;
      _actionResult = undone == steps.length
          ? l10n.assistantActionUndone
          : undone > 0
          ? l10n.assistantUndoPartial(undone, steps.length)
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

  Future<Map<String, int>> _loadLiveTagCounts() async {
    final (usage, allTags) = await (
      widget.services.tagUsage(),
      widget.services.listTags(),
    ).wait;
    final counts = <String, int>{
      for (final tag in allTags) tag.name.toLowerCase(): 0,
    };
    for (final entry in usage) {
      counts[entry.tag.name.toLowerCase()] = entry.count;
    }
    return counts;
  }

  bool _sameFolderSnapshot(HomeFolder a, HomeFolder b) =>
      a.id == b.id &&
      a.revision == b.revision &&
      a.archived == b.archived &&
      a.scheduled == b.scheduled &&
      a.members.length == b.members.length &&
      a.members.toSet().containsAll(b.members);

  Future<void> _revalidateSensitiveAction(
    AssistantAction action,
    _PendingImpact confirmedImpact,
    AppLocalizations l10n,
  ) async {
    switch (action.kind) {
      case AssistantActionKind.deleteTag:
        final key = action.tagName!.toLowerCase();
        final expected = confirmedImpact.tagCounts[key];
        final live = await _loadLiveTagCounts();
        if (expected == null || live[key] != expected) {
          throw _Refused(l10n.assistantImpactChanged);
        }
      case AssistantActionKind.mergeTag:
        final fromKey = action.tagName!.toLowerCase();
        final intoKey = action.text!.toLowerCase();
        final expected = confirmedImpact.tagCounts[fromKey];
        final live = await _loadLiveTagCounts();
        if (expected == null ||
            live[fromKey] != expected ||
            !live.containsKey(intoKey)) {
          throw _Refused(l10n.assistantImpactChanged);
        }
      case AssistantActionKind.deleteFolder:
        final key = action.folderName!.toLowerCase();
        final expected = confirmedImpact.confirmedFolders[key];
        final fresh = (await widget.services.worker.folderIndex()).find(
          expected?.id ?? '',
        );
        if (expected == null ||
            fresh == null ||
            !_sameFolderSnapshot(expected, fresh)) {
          throw _Refused(l10n.assistantImpactChanged);
        }
      default:
        break;
    }
  }

  Future<void> _preflightBatch(
    List<AssistantAction> actions,
    _PendingImpact confirmedImpact,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final activeNotes = <String, Note>{};
    final activeTypes = <String, NoteType>{};
    final archivedIds = <String>{};
    final deletedNotesMap = <String, Note>{};
    final waitingIds = <String>{};

    final needsDeleted = actions.any(
      (a) => a.kind == AssistantActionKind.restore,
    );
    if (needsDeleted) {
      for (final note in await widget.services.deletedNotes()) {
        deletedNotesMap[note.id] = note;
      }
    }
    final needsWaiting = actions.any(
      (a) =>
          a.kind == AssistantActionKind.sendNow ||
          a.kind == AssistantActionKind.discardScheduled ||
          (a.kind == AssistantActionKind.schedule && a.noteId != null),
    );
    if (needsWaiting) {
      final waiting = await widget.services.scheduledNotes();
      _waiting = waiting;
      for (final item in waiting) {
        waitingIds.add(item.id);
      }
    }

    // Seed initial live state for every referenced note id.
    for (final action in actions) {
      if (action.kind == AssistantActionKind.restore ||
          action.kind == AssistantActionKind.sendNow ||
          action.kind == AssistantActionKind.discardScheduled) {
        continue;
      }
      for (final id in action.noteTargets) {
        if (activeNotes.containsKey(id) || waitingIds.contains(id)) continue;
        final note = await widget.services.getById(id);
        if (note != null) {
          activeNotes[id] = note;
          activeTypes[id] = note.type;
          if (note.isSetAside(now)) archivedIds.add(id);
        }
      }
    }

    // Simulate note lifecycle transitions across the batch so valid sequences
    // (e.g., unarchive -> edit) pass while incompatible ones fail before any
    // write runs.
    final deletedIds = deletedNotesMap.keys.toSet();
    final simActive = activeTypes.keys.toSet();
    for (final action in actions) {
      switch (action.kind) {
        case AssistantActionKind.restore:
          final id = action.noteId!;
          if (!deletedIds.contains(id)) {
            throw StateError('restore target not in trash');
          }
          deletedIds.remove(id);
          simActive.add(id);
          final restored = deletedNotesMap[id];
          if (restored != null) {
            activeTypes[id] = restored.type;
            if (restored.isSetAside(now)) archivedIds.add(id);
          }
        case AssistantActionKind.unarchive:
          final id = action.noteId!;
          if (!simActive.contains(id) || !archivedIds.contains(id)) {
            throw StateError('note is not archived');
          }
          archivedIds.remove(id);
        case AssistantActionKind.archive:
          final id = action.noteId!;
          if (!simActive.contains(id)) throw StateError('note not found');
          archivedIds.add(id);
        case AssistantActionKind.delete:
          final id = action.noteId!;
          if (!simActive.contains(id)) throw StateError('note not found');
          simActive.remove(id);
          archivedIds.remove(id);
          deletedIds.add(id);
        case AssistantActionKind.sendNow:
          final id = action.noteId!;
          if (!waitingIds.contains(id)) {
            throw StateError('scheduled note not found');
          }
          waitingIds.remove(id);
          simActive.add(id);
          activeTypes[id] = NoteType.text;
        case AssistantActionKind.discardScheduled:
          final id = action.noteId!;
          if (!waitingIds.contains(id)) {
            throw StateError('scheduled note not found');
          }
          waitingIds.remove(id);
          deletedIds.add(id);
        case AssistantActionKind.schedule when action.noteId != null:
          final id = action.noteId!;
          if (waitingIds.contains(id)) break;
          if (!simActive.contains(id)) throw StateError('note not found');
          if (archivedIds.contains(id)) {
            throw _Refused(l10n.assistantArchivedReadOnly);
          }
          final note = activeNotes[id];
          if (activeTypes[id] != NoteType.text ||
              (note != null &&
                  (note.attachmentCount > 0 ||
                      (note.content ?? '').trim().isEmpty))) {
            throw _Refused(l10n.assistantScheduleNotAllowed);
          }
          simActive.remove(id);
          waitingIds.add(id);
        case AssistantActionKind.caption:
          final id = action.noteId!;
          if (!simActive.contains(id)) throw StateError('note not found');
          if (archivedIds.contains(id)) {
            throw _Refused(l10n.assistantArchivedReadOnly);
          }
          final type = activeTypes[id];
          if (type == NoteType.text || type == NoteType.checklist) {
            throw _Refused(l10n.assistantCaptionOnlyMedia);
          }
        case AssistantActionKind.toChecklist:
          final id = action.noteId!;
          if (!simActive.contains(id)) throw StateError('note not found');
          if (archivedIds.contains(id)) {
            throw _Refused(l10n.assistantArchivedReadOnly);
          }
          if (activeTypes[id] != NoteType.text) {
            throw _Refused(l10n.assistantToChecklistTextOnly);
          }
          simActive.remove(id);
          deletedIds.add(id);
        case AssistantActionKind.merge:
          final ids = action.noteIds.toSet().toList();
          if (ids.length < 2) throw _Refused(l10n.assistantEmptyNoteRefused);
          final types = <NoteType>{};
          final activeDue =
              <({DateTime dueAt, NoteRepeat repeat, bool clears})>{};
          for (final id in ids) {
            if (!simActive.contains(id)) throw StateError('note not found');
            if (archivedIds.contains(id)) {
              throw _Refused(l10n.assistantArchivedReadOnly);
            }
            types.add(activeTypes[id]!);
            final note = activeNotes[id];
            if (note != null &&
                note.dueAt != null &&
                (note.dueRepeat != NoteRepeat.once ||
                    note.dueAt!.isAfter(now))) {
              activeDue.add((
                dueAt: note.dueAt!.toUtc(),
                repeat: note.dueRepeat,
                clears: note.dueClears,
              ));
            }
          }
          final compatible =
              (types.length == 1 &&
              (types.single == NoteType.text ||
                  types.single == NoteType.checklist));
          if (!compatible) throw _Refused(l10n.assistantMergeIncompatibleType);
          if (activeDue.length > 1) {
            throw _Refused(l10n.assistantMergeConflictingReminders);
          }
          for (final id in ids) {
            simActive.remove(id);
            deletedIds.add(id);
          }
        case AssistantActionKind.edit ||
            AssistantActionKind.append ||
            AssistantActionKind.check:
          final id = action.noteId!;
          if (!simActive.contains(id)) throw StateError('note not found');
          if (archivedIds.contains(id)) {
            throw _Refused(l10n.assistantArchivedReadOnly);
          }
        case AssistantActionKind.emoji ||
            AssistantActionKind.tag ||
            AssistantActionKind.remind ||
            AssistantActionKind.pin ||
            AssistantActionKind.title ||
            AssistantActionKind.folder ||
            AssistantActionKind.unfolder ||
            AssistantActionKind.thread ||
            AssistantActionKind.threadRemove:
          for (final id in action.noteTargets) {
            if (!simActive.contains(id)) throw StateError('note not found');
          }
        default:
          break;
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
        if (action.kind == AssistantActionKind.unfolder &&
            !index.owner.containsKey(action.noteId!)) {
          throw StateError('note is not in a folder');
        }
        if ((action.kind == AssistantActionKind.renameFolder ||
                action.kind == AssistantActionKind.pinFolder) &&
            _resolveFolder(index, action.folderName!) == null) {
          throw StateError('folder not found or ambiguous');
        }
        if (action.kind == AssistantActionKind.deleteFolder) {
          await _revalidateSensitiveAction(action, confirmedImpact, l10n);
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

    // Tag validation + sensitive count revalidation.
    final needsTags = actions.any(
      (a) =>
          a.kind == AssistantActionKind.renameTag ||
          a.kind == AssistantActionKind.tagColor ||
          a.kind == AssistantActionKind.deleteTag ||
          a.kind == AssistantActionKind.mergeTag,
    );
    if (needsTags) {
      final liveCounts = await _loadLiveTagCounts();
      for (final action in actions) {
        if (action.kind == AssistantActionKind.renameTag ||
            action.kind == AssistantActionKind.tagColor) {
          if (!liveCounts.containsKey(action.tagName!.toLowerCase())) {
            throw StateError('tag not found');
          }
        }
        if (action.kind == AssistantActionKind.deleteTag ||
            action.kind == AssistantActionKind.mergeTag) {
          await _revalidateSensitiveAction(action, confirmedImpact, l10n);
        }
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
  }

  Future<void> _executeAction(
    AssistantAction action,
    _PendingImpact confirmedImpact,
    List<Future<bool> Function()> undoSteps,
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
        undoSteps.add(() async {
          await widget.services.setNoteEmoji(note.id, prior);
          return true;
        });
      case AssistantActionKind.delete:
        final id = action.noteId!;
        final note = await widget.services.getById(id);
        if (note == null) throw StateError('note not found');
        final wasPinned = note.pinnedAt != null;
        await widget.services.deleteNote(id);
        undoSteps.add(() async {
          await widget.services.undelete(id);
          if (wasPinned) await widget.services.pinNote(id);
          return true;
        });
      case AssistantActionKind.archive:
        final id = action.noteId!;
        final note = await widget.services.getById(id);
        if (note == null) throw StateError('note not found');
        await widget.services.setAside(id, until: action.at);
        undoSteps.add(() async {
          await widget.services.bringBack(id);
          return true;
        });
      case AssistantActionKind.unarchive:
        final note = await widget.services.getById(action.noteId!);
        if (note == null || !note.isSetAside(now)) {
          throw StateError('note is not archived');
        }
        final priorUntil = note.setAsideUntil;
        await widget.services.bringBack(note.id);
        undoSteps.add(
          () => widget.services.setAside(note.id, until: priorUntil),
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
        await widget.services.discardScheduled(id);
        undoSteps.add(() async {
          await widget.services.undelete(id);
          return true;
        });
      case AssistantActionKind.tag:
        await _applyTags(action, undoSteps);
      case AssistantActionKind.merge:
        await _merge(action, undoSteps, l10n, now);
      case AssistantActionKind.toChecklist:
        await _toChecklist(action, undoSteps, l10n, now);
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
        undoSteps.add(() async {
          final canRestore =
              priorDue == null ||
              priorRepeat != NoteRepeat.once ||
              priorDue.isAfter(DateTime.now());
          if (!canRestore) return false;
          await widget.services.setDueAt(
            note.id,
            priorDue,
            repeat: priorRepeat,
            clears: priorClears,
          );
          return true;
        });
      case AssistantActionKind.pin:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final wasPinned = note.pinnedAt != null;
        if (action.flag ?? true) {
          if (!await widget.services.pinNote(note.id)) {
            throw _Refused(l10n.assistantPinLimitReached);
          }
          undoSteps.add(() async {
            if (!wasPinned) await widget.services.unpinNote(note.id);
            return true;
          });
        } else {
          await widget.services.unpinNote(note.id);
          undoSteps.add(() async {
            if (wasPinned) return widget.services.pinNote(note.id);
            return true;
          });
        }
      case AssistantActionKind.title:
        final note = await widget.services.getById(action.noteId!);
        if (note == null) throw StateError('note not found');
        final prior = note.title;
        await widget.services.setTitle(note.id, action.text);
        undoSteps.add(() async {
          await widget.services.setTitle(note.id, prior);
          return true;
        });
      case AssistantActionKind.restore:
        final id = action.noteId!;
        await widget.services.undelete(id);
        undoSteps.add(() async {
          await widget.services.deleteNote(id);
          return true;
        });
      case AssistantActionKind.folder:
        final receipt = await _moveToFolder(action.noteId!, action.folderName!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() async {
          final undone = await widget.services.changeFolder(receipt);
          return undone != null && undone.skipped == 0;
        });
      case AssistantActionKind.unfolder:
        final receipt = await _removeFromFolder(action.noteId!);
        if (receipt == null) throw StateError('folder change refused');
        undoSteps.add(() async {
          final undone = await widget.services.changeFolder(receipt);
          return undone != null && undone.skipped == 0;
        });
      case AssistantActionKind.renameFolder:
        final undo = await _renameFolder(action.folderName!, action.text!);
        if (undo == null) throw StateError('folder change refused');
        undoSteps.add(undo);
      case AssistantActionKind.pinFolder:
        final undo = await _pinFolder(action.folderName!, action.flag ?? true);
        if (undo == null) throw StateError('folder change refused');
        undoSteps.add(undo);
      case AssistantActionKind.deleteFolder:
        await _revalidateSensitiveAction(action, confirmedImpact, l10n);
        final confirmed =
            confirmedImpact.confirmedFolders[action.folderName!.toLowerCase()]!;
        final receipt = await _deleteFolder(
          confirmed,
          deleteNotes: action.flag ?? false,
        );
        if (receipt == null) throw _Refused(l10n.assistantImpactChanged);
        undoSteps.add(() async {
          final undone = await widget.services.changeFolder(receipt);
          return undone != null && undone.skipped == 0;
        });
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
        await _saveCommitment(action, undoSteps);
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
