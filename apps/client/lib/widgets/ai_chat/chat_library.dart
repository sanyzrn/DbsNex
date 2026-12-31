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

/// Note, folder, schedule, thread, tag, and commitment mutation helpers.
extension _ChatLibrary on _AiChatSheetState {
  Future<void> _createNote(
    AssistantAction action,
    AppLocalizations l10n,
  ) async {
    final Note? created;
    if (action.items.isNotEmpty) {
      created = await widget.services.captureChecklist([
        for (final line in action.items) ChecklistItem(text: line, done: false),
      ]);
    } else {
      final text = action.text?.trim() ?? '';
      if (text.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      created = await widget.services.captureText(text);
    }
    if (created == null) throw StateError('create failed');
    if (action.title != null) {
      await widget.services.setTitle(created.id, action.title);
    }
    for (final tagName in action.addTags) {
      await widget.services.addTag(noteId: created.id, name: tagName);
    }
    if (action.deliverAt case final deliverAt?) {
      final scheduled = await widget.services.scheduleNote(
        created.id,
        deliverAt,
      );
      if (scheduled == null) {
        await widget.services.deleteNote(created.id);
        throw _Refused(l10n.assistantScheduleNotAllowed);
      }
      return;
    }
    if (action.at case final at?) {
      await widget.services.setDueAt(
        created.id,
        at,
        repeat: action.repeat,
        clears: action.clears,
      );
    }
    if (action.folderName case final folderName?) {
      await _moveToFolder(created.id, folderName);
    }
  }

  Future<void> _editNote(
    AssistantAction action,
    Note note,
    AppLocalizations l10n,
  ) async {
    final text = action.text!;
    if (note.type == NoteType.text || note.type == NoteType.checklist) {
      await widget.services.updateNote(note.id, text);
      return;
    }
    final saved = await widget.services.replaceCaption(
      note.id,
      text,
      expectedCaption: note.caption,
    );
    if (!saved) throw _Refused(l10n.assistantActionFailed);
  }

  Future<void> _appendNote(
    AssistantAction action,
    Note note,
    AppLocalizations l10n,
  ) async {
    if (note.type == NoteType.checklist) {
      final additions = action.items.isNotEmpty
          ? action.items
          : (action.text ?? '')
                .split('\n')
                .map(
                  (line) => line.trim().replaceFirst(RegExp(r'^[-*]\s*'), ''),
                )
                .where((line) => line.isNotEmpty)
                .toList();
      if (additions.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      final items = [
        ...parseChecklist(note.content),
        for (final line in additions) ChecklistItem(text: line, done: false),
      ];
      await widget.services.updateNote(note.id, formatChecklist(items));
      return;
    }
    final text = (action.text ?? action.items.join('\n')).trim();
    if (text.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
    if (note.type != NoteType.text) {
      final saved = await widget.services.appendCaption(note.id, text);
      if (!saved) throw _Refused(l10n.assistantActionFailed);
      return;
    }
    final existing = (note.content ?? '').trimRight();
    final updated = existing.isEmpty ? text : '$existing\n$text';
    await widget.services.updateNote(note.id, updated);
  }

  Future<void> _setCaption(
    AssistantAction action,
    Note note,
    AppLocalizations l10n,
  ) async {
    final saved = await widget.services.replaceCaption(
      note.id,
      action.text ?? '',
      expectedCaption: note.caption,
    );
    if (!saved) throw _Refused(l10n.assistantActionFailed);
  }

  Future<void> _schedule(AssistantAction action, AppLocalizations l10n) async {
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
      return;
    }
    final waiting = await widget.services.scheduledNotes();
    if (waiting.any((item) => item.id == noteId)) {
      final moved = await widget.services.rescheduleNote(noteId, at);
      if (!moved) throw _Refused(l10n.assistantActionFailed);
      return;
    }
    final scheduled = await widget.services.scheduleNote(noteId, at);
    if (scheduled == null) throw _Refused(l10n.assistantScheduleNotAllowed);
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

  Future<Future<void> Function()?> _renameFolder(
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
      if (latest == null) return;
      await widget.services.changeFolder(
        FolderChange(FolderAction.update, latest.edit(name: priorName)),
      );
    };
  }

  Future<Future<void> Function()?> _pinFolder(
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
      if (latest == null) return;
      await widget.services.changeFolder(
        FolderChange(FolderAction.update, latest.edit(pinned: priorPinned)),
      );
    };
  }

  Future<FolderChange?> _deleteFolder(
    String rawName, {
    required bool deleteNotes,
  }) async {
    final index = await widget.services.worker.folderIndex();
    final folder = _resolveFolder(index, rawName);
    if (folder == null) return null;
    return widget.services.changeFolder(
      FolderChange(
        deleteNotes ? FolderAction.trash : FolderAction.dissolve,
        folder,
      ),
    );
  }

  Future<void> _addToThread(AssistantAction action) async {
    final name = action.threadName!.trim();
    final threads = await widget.services.threads();
    final existing = threads
        .where((t) => t.name.trim().toLowerCase() == name.toLowerCase())
        .firstOrNull;
    final thread = existing ?? await widget.services.createThread(name);
    for (final id in action.noteIds) {
      await widget.services.addToThread(thread.id, id);
    }
  }

  Future<void> _removeFromThread(AssistantAction action) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null) return;
    for (final id in action.noteTargets) {
      await widget.services.removeFromThread(thread.id, id);
    }
  }

  Future<void> _renameThread(AssistantAction action) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null || action.text == null) return;
    await widget.services.renameThread(thread.id, action.text!);
  }

  Future<void> _deleteThread(AssistantAction action) async {
    final thread = await _threadNamed(action.threadName);
    if (thread == null) return;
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

  Future<void> _renameTag(AssistantAction action) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null || action.text == null) return;
    await widget.services.renameTag(tag.id, action.text!);
  }

  Future<void> _setTagColor(AssistantAction action) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null) return;
    await widget.services.setTagColor(tagId: tag.id, color: action.text);
  }

  Future<void> _deleteTag(AssistantAction action) async {
    final tag = await _tagNamed(action.tagName);
    if (tag == null) return;
    await widget.services.deleteTag(tag.id);
  }

  Future<void> _mergeTag(AssistantAction action) async {
    final source = await _tagNamed(action.tagName);
    final target = await _tagNamed(action.text);
    if (source == null || target == null || source.id == target.id) return;
    await widget.services.mergeTag(sourceId: source.id, targetId: target.id);
  }

  Future<void> _saveCommitment(AssistantAction action) async {
    final name = action.commitmentName!;
    final cadence = action.cadence!;
    final every = action.every ?? 1;
    final now = DateTime.now();
    final existing = await _commitmentByName(name);
    if (existing != null) {
      await widget.services.saveCommitment(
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
      return;
    }
    await widget.services.saveCommitment(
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
  }

  Future<Future<void> Function()?> _skipCommitment(
    AssistantAction action,
    DateTime now,
  ) async {
    final existing = await _commitmentByName(action.commitmentName);
    if (existing == null) return null;
    final saved = await widget.services.saveCommitment(existing.skipped(now));
    return () => _restoreCommitment(existing, saved.rev);
  }

  Future<Future<void> Function()?> _snoozeCommitment(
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

  Future<Future<void> Function()?> _pauseCommitment(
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

  Future<void> _restoreCommitment(NexCommitment before, int expectedRev) async {
    final latest = (await widget.services.commitments())
        .where((c) => c.id == before.id)
        .firstOrNull;
    if (latest == null || latest.rev != expectedRev) return;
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

  Future<void> _merge(
    AssistantAction action,
    Map<String, Note> loadedNotes,
    AppLocalizations l10n,
  ) async {
    final notes = <Note>[for (final id in action.noteIds) ?loadedNotes[id]];
    if (notes.length < 2) {
      throw _Refused(l10n.assistantEmptyNoteRefused);
    }
    final text =
        action.text ??
        notes
            .map((note) => (note.content ?? note.displayText ?? '').trim())
            .where((part) => part.isNotEmpty)
            .join('\n\n');
    if (text.trim().isEmpty) {
      throw _Refused(l10n.assistantEmptyNoteRefused);
    }
    final created = await widget.services.captureText(text);
    if (created == null) throw StateError('merge capture failed');

    final titles = notes
        .map((n) => n.title?.trim() ?? '')
        .where((t) => t.isNotEmpty)
        .toSet();
    if (titles.length == 1) {
      await widget.services.setTitle(created.id, titles.single);
    }
    final emojis = notes
        .map((n) => n.emoji?.trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toSet();
    if (emojis.length == 1) {
      await widget.services.setNoteEmoji(created.id, emojis.single);
    }
    final seenTags = <String>{};
    for (final note in notes) {
      for (final tag in note.tags) {
        if (seenTags.add(tag.name.toLowerCase())) {
          await widget.services.addTag(noteId: created.id, name: tag.name);
        }
      }
    }
    final index = await widget.services.worker.folderIndex();
    final folders = {for (final note in notes) index.owner[note.id]};
    if (folders.length == 1 && folders.single != null) {
      final folder = index.find(folders.single!);
      if (folder != null) {
        await widget.services.changeFolder(
          FolderChange(
            FolderAction.assign,
            folder,
            selection: index.selection([created.id]),
          ),
        );
      }
    }
    final threadSets = <Set<String>>[];
    for (final note in notes) {
      final threads = await widget.services.threadsForNote(note.id);
      threadSets.add({for (final t in threads) t.id});
    }
    if (threadSets.isNotEmpty) {
      var shared = threadSets.first;
      for (final next in threadSets.skip(1)) {
        shared = shared.intersection(next);
      }
      for (final threadId in shared) {
        await widget.services.addToThread(threadId, created.id);
      }
    }
    final anyPinned = notes.any((note) => note.pinnedAt != null);
    for (final note in notes) {
      if (note.pinnedAt != null) await widget.services.unpinNote(note.id);
      await widget.services.deleteNote(note.id);
    }
    if (anyPinned) await widget.services.pinNote(created.id);
    _threadsOf.clear();
  }

  Future<void> _toChecklist(
    AssistantAction action,
    Note note,
    AppLocalizations l10n,
  ) async {
    final source = action.text ?? note.content ?? note.displayText ?? '';
    final items = [
      for (final line in source.split('\n'))
        if (line.trim().isNotEmpty)
          ChecklistItem(
            text: line.trim().replaceFirst(RegExp(r'^[-*]\s*'), ''),
            done: false,
          ),
    ];
    if (items.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
    final created = await widget.services.captureChecklist(items);
    if (created == null) throw StateError('checklist capture failed');

    if (note.title != null && note.title!.trim().isNotEmpty) {
      await widget.services.setTitle(created.id, note.title);
    }
    if (note.emoji != null && note.emoji!.isNotEmpty) {
      await widget.services.setNoteEmoji(created.id, note.emoji);
    }
    if (note.cardCover != null) {
      await widget.services.setNoteCardCover(created.id, note.cardCover);
    }
    for (final tag in note.tags) {
      await widget.services.addTag(noteId: created.id, name: tag.name);
    }
    final index = await widget.services.worker.folderIndex();
    final ownerId = index.owner[note.id];
    if (ownerId != null) {
      final folder = index.find(ownerId);
      if (folder != null) {
        await widget.services.changeFolder(
          FolderChange(
            FolderAction.assign,
            folder,
            selection: index.selection([created.id]),
          ),
        );
      }
    }
    for (final thread in await widget.services.threadsForNote(note.id)) {
      await widget.services.addToThread(thread.id, created.id);
    }
    final due = note.dueAt;
    if (due != null &&
        (note.dueRepeat != NoteRepeat.once || due.isAfter(DateTime.now()))) {
      await widget.services.setDueAt(
        created.id,
        due,
        repeat: note.dueRepeat,
        clears: note.dueClears,
      );
    }
    final wasPinned = note.pinnedAt != null;
    if (wasPinned) await widget.services.unpinNote(note.id);
    await widget.services.deleteNote(note.id);
    if (wasPinned) await widget.services.pinNote(created.id);
    _threadsOf.clear();
  }

  Future<void> _check(AssistantAction action) async {
    final note = await widget.services.getById(action.noteId!);
    final items = parseChecklist(note?.content);
    final index = action.index!;
    if (index >= items.length) throw RangeError.index(index, items);
    final want = action.flag;
    if (want != null && items[index].done == want) return;
    await widget.services.toggleChecklistItem(action.noteId!, index);
  }

  Future<void> _applyTags(AssistantAction action) async {
    final existing = await widget.services.listTags();
    for (final name in action.removeTags) {
      final match = existing.where(
        (tag) => tag.name.toLowerCase() == name.toLowerCase(),
      );
      if (match.isEmpty) continue;
      await widget.services.removeTag(
        noteId: action.noteId!,
        tagId: match.first.id,
      );
    }
    for (final name in action.addTags) {
      await widget.services.addTag(noteId: action.noteId!, name: name);
    }
  }
}
