part of '../ai_chat_sheet.dart';

/// Pre-execution validation for confirmed assistant batches: rejects past
/// times, simulates chained note and library transitions, and revalidates
/// sensitive tag/folder snapshots before any write executes.
extension _ChatPreflight on _AiChatSheetState {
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

    // Folder simulation and validation against fresh index.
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
      final simNames = <String, String>{
        for (final f in index.folders) f.id: f.name.trim().toLowerCase(),
      };
      final simOwners = Map<String, String?>.of(index.owner);
      var nextSimFolder = 0;

      bool isAmbiguousSim(String rawName) {
        final trimmed = rawName.trim();
        if (RegExp(r'^(.*?)\s*#(\d+)$').hasMatch(trimmed)) return false;
        final wanted = trimmed.toLowerCase();
        var count = 0;
        for (final name in simNames.values) {
          if (name == wanted && ++count > 1) return true;
        }
        return false;
      }

      String? resolveSim(String rawName) {
        final match = RegExp(r'^(.*?)\s*#(\d+)$').firstMatch(rawName.trim());
        final wantedName = (match?.group(1) ?? rawName).trim().toLowerCase();
        final ordinal = match == null ? null : int.tryParse(match.group(2)!);
        final matches = [
          for (final entry in simNames.entries)
            if (entry.value == wantedName) entry.key,
        ];
        if (matches.isEmpty) return null;
        if (ordinal != null) {
          return ordinal >= 1 && ordinal <= matches.length
              ? matches[ordinal - 1]
              : null;
        }
        return matches.length == 1 ? matches.first : null;
      }

      for (final action in actions) {
        switch (action.kind) {
          case AssistantActionKind.folder:
            final raw = action.folderName!;
            if (isAmbiguousSim(raw)) throw StateError('ambiguous folder name');
            var id = resolveSim(raw);
            if (id == null) {
              final clamped = _clampFolderName(raw);
              if (clamped.isEmpty) throw StateError('folder name empty');
              id = 'sim:${nextSimFolder++}';
              simNames[id] = clamped.toLowerCase();
            }
            simOwners[action.noteId!] = id;
          case AssistantActionKind.unfolder:
            if (simOwners[action.noteId!] == null) {
              throw StateError('note is not in a folder');
            }
            simOwners.remove(action.noteId!);
          case AssistantActionKind.renameFolder:
            final id = resolveSim(action.folderName!);
            final clamped = _clampFolderName(action.text!);
            if (id == null || clamped.isEmpty) {
              throw StateError('folder not found or ambiguous');
            }
            simNames[id] = clamped.toLowerCase();
          case AssistantActionKind.pinFolder:
            if (resolveSim(action.folderName!) == null) {
              throw StateError('folder not found or ambiguous');
            }
          case AssistantActionKind.deleteFolder:
            await _revalidateSensitiveAction(action, confirmedImpact, l10n);
            final id = resolveSim(action.folderName!);
            if (id != null) {
              simNames.remove(id);
              simOwners.removeWhere((_, owner) => owner == id);
            }
          default:
            break;
        }
      }
    }

    // Thread simulation and validation.
    final needsThreads = actions.any(
      (a) =>
          a.kind == AssistantActionKind.threadRemove ||
          a.kind == AssistantActionKind.threadRename ||
          a.kind == AssistantActionKind.threadDelete,
    );
    if (needsThreads) {
      final simThreads = {
        for (final thread in await widget.services.threads())
          thread.name.trim().toLowerCase(),
      };
      for (final action in actions) {
        switch (action.kind) {
          case AssistantActionKind.thread:
            simThreads.add(action.threadName!.trim().toLowerCase());
          case AssistantActionKind.threadRemove:
            if (!simThreads.contains(action.threadName!.trim().toLowerCase())) {
              throw StateError('thread not found');
            }
          case AssistantActionKind.threadRename:
            final oldKey = action.threadName!.trim().toLowerCase();
            if (!simThreads.contains(oldKey)) {
              throw StateError('thread not found');
            }
            simThreads.remove(oldKey);
            simThreads.add(action.text!.trim().toLowerCase());
          case AssistantActionKind.threadDelete:
            final key = action.threadName!.trim().toLowerCase();
            if (!simThreads.contains(key)) {
              throw StateError('thread not found');
            }
            simThreads.remove(key);
          default:
            break;
        }
      }
    }

    // Tag simulation + sensitive count revalidation.
    final needsTags = actions.any(
      (a) =>
          a.kind == AssistantActionKind.renameTag ||
          a.kind == AssistantActionKind.tagColor ||
          a.kind == AssistantActionKind.deleteTag ||
          a.kind == AssistantActionKind.mergeTag,
    );
    if (needsTags) {
      final liveCounts = await _loadLiveTagCounts();
      final simTags = liveCounts.keys.toSet();
      for (final action in actions) {
        switch (action.kind) {
          case AssistantActionKind.tag || AssistantActionKind.create:
            for (final name in action.addTags) {
              simTags.add(name.trim().toLowerCase());
            }
          case AssistantActionKind.renameTag:
            final oldKey = action.tagName!.toLowerCase();
            if (!simTags.contains(oldKey)) throw StateError('tag not found');
            simTags.remove(oldKey);
            simTags.add(action.text!.trim().toLowerCase());
          case AssistantActionKind.tagColor:
            if (!simTags.contains(action.tagName!.toLowerCase())) {
              throw StateError('tag not found');
            }
          case AssistantActionKind.deleteTag || AssistantActionKind.mergeTag:
            await _revalidateSensitiveAction(action, confirmedImpact, l10n);
            simTags.remove(action.tagName!.toLowerCase());
          default:
            break;
        }
      }
    }

    // Commitment simulation (including paused & early-window refusals).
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
      final simCommitments = <String, ({bool paused, DateTime? opensAt})>{
        for (final c in all)
          c.title.toLowerCase(): (
            paused: c.paused,
            opensAt: c.canComplete(now) ? null : c.completionOpensAt,
          ),
      };
      for (final action in actions) {
        switch (action.kind) {
          case AssistantActionKind.commitment:
            final key = action.commitmentName!.toLowerCase();
            final prev = simCommitments[key];
            simCommitments[key] = (
              paused: action.flag ?? prev?.paused ?? false,
              opensAt: prev?.opensAt,
            );
          case AssistantActionKind.commitmentPause:
            final key = action.commitmentName!.toLowerCase();
            final entry = simCommitments[key];
            if (entry == null) throw StateError('commitment not found');
            simCommitments[key] = (
              paused: action.flag ?? true,
              opensAt: entry.opensAt,
            );
          case AssistantActionKind.commitmentSkip ||
              AssistantActionKind.commitmentSnooze:
            if (!simCommitments.containsKey(
              action.commitmentName!.toLowerCase(),
            )) {
              throw StateError('commitment not found');
            }
          case AssistantActionKind.commitmentDelete:
            final key = action.commitmentName!.toLowerCase();
            if (!simCommitments.containsKey(key)) {
              throw StateError('commitment not found');
            }
            simCommitments.remove(key);
          case AssistantActionKind.commitmentMet:
            final entry = simCommitments[action.commitmentName!.toLowerCase()];
            if (entry == null) throw StateError('commitment not found');
            if (entry.paused) throw _Refused(l10n.assistantCommitmentPaused);
            if (entry.opensAt != null) {
              final opens = nexDisplayDate(
                entry.opensAt!,
                solar: widget.preferences.solarCalendar,
                persian: l10n.localeName == 'fa',
                time: true,
              );
              throw _Refused(l10n.assistantCommitmentNotYet(opens));
            }
          default:
            break;
        }
      }
    }
  }
}
