part of '../ai_chat_sheet.dart';

/// True when [rawName] omits a `#N` ordinal and matches more than one folder.
bool _isAmbiguousFolder(FolderIndex index, String rawName) {
  final trimmed = rawName.trim();
  if (RegExp(r'^(.*?)\s*#(\d+)$').hasMatch(trimmed)) return false;
  final wanted = trimmed.toLowerCase();
  var count = 0;
  for (final folder in index.folders) {
    if (folder.name.trim().toLowerCase() == wanted && ++count > 1) return true;
  }
  return false;
}

/// Resolves a folder by case-insensitive name, honoring an optional `#N`
/// suffix when multiple folders share the same name. Returns null when missing
/// or ambiguous.
HomeFolder? _resolveFolder(FolderIndex index, String rawName) {
  final match = RegExp(r'^(.*?)\s*#(\d+)$').firstMatch(rawName.trim());
  final wantedName = (match?.group(1) ?? rawName).trim().toLowerCase();
  final ordinal = match == null ? null : int.tryParse(match.group(2)!);
  final matches = [
    for (final folder in index.folders)
      if (folder.name.trim().toLowerCase() == wantedName) folder,
  ];
  if (matches.isEmpty) return null;
  if (ordinal != null) {
    return ordinal >= 1 && ordinal <= matches.length
        ? matches[ordinal - 1]
        : null;
  }
  return matches.length == 1 ? matches.first : null;
}

/// Maximum Home folder name length (matches manual `askHomeFolderName`).
const _maxFolderNameLength = 32;

String _clampFolderName(String name) {
  final trimmed = name.trim();
  final chars = trimmed.characters;
  return chars.length <= _maxFolderNameLength
      ? trimmed
      : chars.take(_maxFolderNameLength).toString().trim();
}

/// Folder, schedule, thread, tag, and commitment mutation helpers.
extension _ChatLibrary on _AiChatSheetState {
  Future<void> _schedule(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final at = action.at!;
    final noteId = action.noteId;
    if (noteId == null) {
      final text = action.text?.trim() ?? '';
      if (text.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      final created = await widget.services.captureText(text);
      if (created == null) throw StateError('schedule capture failed');
      final scheduled = await widget.services.scheduleNote(created.id, at);
      if (scheduled == null) {
        await widget.services.deleteNote(created.id);
        throw _Refused(l10n.assistantScheduleNotAllowed);
      }
      undoSteps.add(() async {
        await widget.services.discardScheduled(created.id);
        return true;
      });
      return;
    }
    final waiting = await widget.services.scheduledNotes();
    final existingWaiting = waiting
        .where((item) => item.id == noteId)
        .firstOrNull;
    if (existingWaiting != null) {
      final priorAt = existingWaiting.releaseAt;
      final moved = await widget.services.rescheduleNote(noteId, at);
      if (!moved) throw _Refused(l10n.assistantActionFailed);
      undoSteps.add(() async {
        if (!priorAt.isAfter(DateTime.now().toUtc())) return false;
        return widget.services.rescheduleNote(noteId, priorAt);
      });
      return;
    }
    final note = await widget.services.getById(noteId);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
    if (note.type != NoteType.text ||
        note.attachmentCount > 0 ||
        (note.content ?? '').trim().isEmpty) {
      throw _Refused(l10n.assistantScheduleNotAllowed);
    }
    final wasPinned = note.pinnedAt != null;
    final priorDue = note.dueAt;
    final priorRepeat = note.dueRepeat;
    final priorClears = note.dueClears;
    final scheduled = await widget.services.scheduleNote(noteId, at);
    if (scheduled == null) throw _Refused(l10n.assistantScheduleNotAllowed);
    undoSteps.add(() async {
      final released = await widget.services.releaseScheduledNow(noteId);
      if (released == null) return false;
      if (priorDue != null &&
          (priorRepeat != NoteRepeat.once ||
              priorDue.isAfter(DateTime.now()))) {
        await widget.services.setDueAt(
          noteId,
          priorDue,
          repeat: priorRepeat,
          clears: priorClears,
        );
      }
      if (wasPinned) await widget.services.pinNote(noteId);
      return true;
    });
  }

  Future<FolderChange?> _moveToFolder(String noteId, String rawName) async {
    final index = await widget.services.worker.folderIndex();
    final existing = _resolveFolder(index, rawName);
    if (existing != null) {
      return widget.services.changeFolder(
        FolderChange(
          FolderAction.assign,
          existing,
          selection: index.selection([noteId]),
        ),
      );
    }
    final clamped = _clampFolderName(rawName);
    if (clamped.isEmpty) return null;
    return widget.services.changeFolder(
      FolderChange(
        FolderAction.create,
        HomeFolder(newUuidV7(), clamped),
        selection: index.selection([noteId]),
      ),
    );
  }

  Future<FolderChange?> _removeFromFolder(String noteId) async {
    final index = await widget.services.worker.folderIndex();
    final ownerId = index.owner[noteId];
    if (ownerId == null) return null;
    final folder = index.find(ownerId);
    if (folder == null) return null;
    return widget.services.changeFolder(
      FolderChange(FolderAction.remove, folder, selection: {noteId: ownerId}),
    );
  }

  Future<Future<bool> Function()?> _renameFolder(
    String rawOldName,
    String rawNewName,
  ) async {
    final index = await widget.services.worker.folderIndex();
    final folder = _resolveFolder(index, rawOldName);
    final newName = _clampFolderName(rawNewName);
    if (folder == null || newName.isEmpty) return null;
    final priorName = folder.name;
    final result = await widget.services.changeFolder(
      FolderChange(FolderAction.update, folder.edit(name: newName)),
    );
    if (result == null) return null;
    return () async {
      final latest = (await widget.services.worker.folderIndex()).find(
        folder.id,
      );
      if (latest == null) return false;
      final reverted = await widget.services.changeFolder(
        FolderChange(FolderAction.update, latest.edit(name: priorName)),
      );
      return reverted != null;
    };
  }

  Future<Future<bool> Function()?> _pinFolder(
    String rawName,
    bool pinned,
  ) async {
    final index = await widget.services.worker.folderIndex();
    final folder = _resolveFolder(index, rawName);
    if (folder == null) return null;
    final priorPinned = folder.pinned;
    final result = await widget.services.changeFolder(
      FolderChange(FolderAction.update, folder.edit(pinned: pinned)),
    );
    if (result == null) return null;
    return () async {
      final latest = (await widget.services.worker.folderIndex()).find(
        folder.id,
      );
      if (latest == null) return false;
      final reverted = await widget.services.changeFolder(
        FolderChange(FolderAction.update, latest.edit(pinned: priorPinned)),
      );
      return reverted != null;
    };
  }

  Future<FolderChange?> _deleteFolder(
    HomeFolder confirmedFolder, {
    required bool deleteNotes,
  }) => widget.services.changeFolder(
    FolderChange(
      deleteNotes ? FolderAction.trash : FolderAction.dissolve,
      confirmedFolder,
    ),
  );

  Future<void> _addToThread(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final name = action.threadName!.trim();
    final threads = await widget.services.threads();
    final existing = threads
        .where((t) => t.name.trim().toLowerCase() == name.toLowerCase())
        .firstOrNull;
    final created = existing == null;
    final thread = existing ?? await widget.services.createThread(name);
    final existingNotes = {
      for (final note in await widget.services.threadNotes(thread.id)) note.id,
    };
    final added = <String>[];
    for (final id in action.noteIds) {
      await widget.services.addToThread(thread.id, id);
      if (!existingNotes.contains(id)) added.add(id);
    }
    undoSteps.add(() async {
      if (created) {
        await widget.services.deleteThread(thread.id);
      } else {
        for (final id in added) {
          await widget.services.removeFromThread(thread.id, id);
        }
      }
      _threadsOf.clear();
      return true;
    });
  }

  Future<void> _removeFromThread(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null) throw StateError('thread not found');
    final members = {
      for (final note in await widget.services.threadNotes(thread.id)) note.id,
    };
    final removed = <String>[];
    for (final id in action.noteTargets) {
      await widget.services.removeFromThread(thread.id, id);
      if (members.contains(id)) removed.add(id);
    }
    if (removed.isEmpty) return;
    undoSteps.add(() async {
      for (final id in removed) {
        await widget.services.addToThread(thread.id, id);
      }
      _threadsOf.clear();
      return true;
    });
  }

  Future<void> _renameThread(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null || action.text == null) {
      throw StateError('thread not found');
    }
    final priorName = thread.name;
    await widget.services.renameThread(thread.id, action.text!);
    undoSteps.add(() async {
      await widget.services.renameThread(thread.id, priorName);
      _threadsOf.clear();
      return true;
    });
  }

  Future<void> _deleteThread(AssistantAction action) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null) throw StateError('thread not found');
    await widget.services.deleteThread(thread.id);
  }

  Future<NoteThread?> _threadNamed(String? name) async {
    if (name == null) return null;
    final lowered = name.trim().toLowerCase();
    for (final thread in await widget.services.threads()) {
      if (thread.name.trim().toLowerCase() == lowered) return thread;
    }
    return null;
  }

  Future<void> _renameTag(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null || action.text == null) throw StateError('tag not found');
    final priorName = tag.name;
    await widget.services.renameTag(tag.id, action.text!);
    undoSteps.add(() async {
      await widget.services.renameTag(tag.id, priorName);
      return true;
    });
  }

  Future<void> _setTagColor(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null) throw StateError('tag not found');
    final priorColor = tag.color;
    await widget.services.setTagColor(tagId: tag.id, color: action.text);
    undoSteps.add(() async {
      await widget.services.setTagColor(tagId: tag.id, color: priorColor);
      return true;
    });
  }

  Future<void> _deleteTag(AssistantAction action) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null) throw StateError('tag not found');
    await widget.services.deleteTag(tag.id);
  }

  Future<void> _mergeTag(AssistantAction action) async {
    final source = await _tagNamed(action.tagName);
    final target = await _tagNamed(action.text);
    if (source == null || target == null || source.id == target.id) {
      throw StateError('tag not found');
    }
    await widget.services.mergeTag(sourceId: source.id, targetId: target.id);
  }

  Future<void> _saveCommitment(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final name = action.commitmentName!;
    final cadence = action.cadence!;
    final every = action.every ?? 1;
    final now = DateTime.now();
    final existing = await _commitmentByName(name);
    if (existing != null) {
      final saved = await widget.services.saveCommitment(
        existing.copyWith(
          title: name,
          cadence: cadence,
          every: every,
          dueAt: action.at,
          notify: action.notify,
          lead: action.leadHours == null
              ? null
              : Duration(hours: action.leadHours!),
          paused: action.flag,
          updatedAt: now,
        ),
      );
      undoSteps.add(() => _restoreCommitment(existing, saved.rev));
      return;
    }
    final created = await widget.services.saveCommitment(
      NexCommitment(
        id: newUuidV7(),
        title: name,
        cadence: cadence,
        every: every,
        dueAt:
            action.at ??
            DateTime(
              now.year,
              now.month,
              now.day,
              9,
            ).add(const Duration(days: 1)),
        notify: action.notify ?? true,
        lead: action.leadHours == null
            ? null
            : Duration(hours: action.leadHours!),
        paused: action.flag ?? false,
        createdAt: now,
        updatedAt: now,
      ),
    );
    undoSteps.add(() async {
      await widget.services.deleteCommitment(created.id);
      return true;
    });
  }

  Future<Future<bool> Function()?> _skipCommitment(
    AssistantAction action,
    DateTime now,
  ) async {
    final existing = await _commitmentByName(action.commitmentName);
    if (existing == null) return null;
    final saved = await widget.services.saveCommitment(existing.skipped(now));
    return () => _restoreCommitment(existing, saved.rev);
  }

  Future<Future<bool> Function()?> _snoozeCommitment(
    AssistantAction action,
    DateTime now,
  ) async {
    final existing = await _commitmentByName(action.commitmentName);
    if (existing == null || action.at == null) return null;
    final saved = await widget.services.saveCommitment(
      existing.copyWith(
        dueAt: action.at!,
        details: {
          ...existing.details,
          'scheduledDue': existing.scheduledDue.toIso8601String(),
        },
        updatedAt: now,
      ),
    );
    return () => _restoreCommitment(existing, saved.rev);
  }

  Future<Future<bool> Function()?> _pauseCommitment(
    AssistantAction action,
    DateTime now,
  ) async {
    final existing = await _commitmentByName(action.commitmentName);
    if (existing == null) return null;
    final saved = await widget.services.saveCommitment(
      existing.copyWith(paused: action.flag ?? true, updatedAt: now),
    );
    return () => _restoreCommitment(existing, saved.rev);
  }

  Future<bool> _restoreCommitment(NexCommitment before, int expectedRev) async {
    final latest = (await widget.services.commitments())
        .where((c) => c.id == before.id)
        .firstOrNull;
    if (latest == null || latest.rev != expectedRev) return false;
    await widget.services.saveCommitment(
      NexCommitment(
        id: before.id,
        title: before.title,
        cadence: before.cadence,
        every: before.every,
        dueAt: before.dueAt,
        createdAt: before.createdAt,
        updatedAt: DateTime.now(),
        lead: before.lead,
        windowStart: before.windowStart,
        windowEnd: before.windowEnd,
        lastMetAt: before.lastMetAt,
        metToday: before.metToday,
        metTodayOn: before.metTodayOn,
        paused: before.paused,
        notify: before.notify,
        details: before.details,
        rev: latest.rev + 1,
      ),
    );
    return true;
  }

  Future<NexCommitment?> _commitmentByName(String? name) async {
    if (name == null) return null;
    final lowered = name.toLowerCase();
    for (final one in await widget.services.commitments()) {
      if (one.title.toLowerCase() == lowered) return one;
    }
    return null;
  }

  Future<Tag?> _tagNamed(String? name) async {
    if (name == null) return null;
    final lowered = name.toLowerCase();
    for (final tag in await widget.services.listTags()) {
      if (tag.name.toLowerCase() == lowered) return tag;
    }
    return null;
  }
}
