part of '../ai_chat_sheet.dart';

/// Note creation, editing, checklist conversion, merging, and lossless
/// attachment copying. Every operation reads fresh live state before mutating
/// and records a safe LIFO undo closure when reversible.
extension _ChatNoteOps on _AiChatSheetState {
  Future<void> _copyAttachments(
    String targetNoteId,
    Iterable<NoteAttachment> attachments,
  ) async {
    for (final att in attachments) {
      final added = await widget.services.attachStored(
        targetNoteId,
        mediaUri: att.mediaUri,
        mediaHash: att.mediaHash,
        kind: att.kind,
        name: att.name,
        mimeType: att.mimeType,
        durationMs: att.durationMs,
        refresh: false,
      );
      if (added == null) throw StateError('attachment copy failed');
      if (att.caption != null) {
        await widget.services.setAttachmentCaption(added.id, att.caption);
      }
      if (att.ocrText != null) {
        await widget.services.worker.attachmentSetOcr(added.id, att.ocrText);
      }
      if (att.transcriptText != null) {
        await widget.services.worker.attachmentSetTranscript(
          added.id,
          att.transcriptText,
        );
      }
    }
  }

  Future<void> _createNote(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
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
    final createdId = created.id;
    FolderChange? folderReceipt;
    try {
      if (action.title != null) {
        await widget.services.setTitle(createdId, action.title);
      }
      for (final tagName in action.addTags) {
        await widget.services.addTag(noteId: createdId, name: tagName);
      }
      if (action.deliverAt case final deliverAt?) {
        final scheduled = await widget.services.scheduleNote(
          createdId,
          deliverAt,
        );
        if (scheduled == null) {
          throw _Refused(l10n.assistantScheduleNotAllowed);
        }
        final postRev = (await widget.services.getById(createdId))?.rev;
        undoSteps.add(() async {
          final current = (await widget.services.scheduledNotes())
              .where((s) => s.id == createdId)
              .firstOrNull;
          if (current == null ||
              !_sameInstant(current.releaseAt, scheduled.releaseAt) ||
              current.content != scheduled.content ||
              (await widget.services.getById(createdId))?.rev != postRev) {
            return false;
          }
          await widget.services.discardScheduled(createdId);
          return true;
        });
        return;
      }
      if (action.at case final at?) {
        await widget.services.setDueAt(
          createdId,
          at,
          repeat: action.repeat,
          clears: action.clears,
        );
      }
      if (action.folderName case final folderName?) {
        final receipt = await _moveToFolder(createdId, folderName);
        if (receipt == null) throw StateError('folder change refused');
        folderReceipt = receipt;
      }
    } catch (_) {
      await widget.services.deleteNote(createdId);
      rethrow;
    }
    final post = await _captureNoteSnapshot(createdId);
    if (post == null) return;
    undoSteps.add(() async {
      if (!await _matchesNoteSnapshot(createdId, post, checkRev: true)) {
        return false;
      }
      if (folderReceipt != null) {
        await widget.services.changeFolder(folderReceipt);
      }
      await widget.services.deleteNote(createdId);
      return true;
    });
  }

  Future<void> _editNote(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
    final text = action.text!;
    if (note.type == NoteType.text) {
      final prior = note.content ?? '';
      await widget.services.updateNote(note.id, text);
      undoSteps.add(() async {
        final current = await widget.services.getById(note.id);
        if (current == null ||
            current.type != NoteType.text ||
            current.isSetAside() ||
            await _isScheduled(note.id) ||
            (current.content ?? '') != text) {
          return false;
        }
        await widget.services.updateNote(note.id, prior);
        return true;
      });
      return;
    }
    if (note.type == NoteType.checklist) {
      final prior = note.content ?? '';
      final parsed = parseChecklist(text);
      final hasTaskMarks = RegExp(
        r'^\s*[-*]?\s*\[[ xX]\]',
        multiLine: true,
      ).hasMatch(text);
      final next = formatChecklist(
        hasTaskMarks ? parsed : restoreTicks(parsed, parseChecklist(prior)),
      );
      if (next.trim().isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      await widget.services.updateNote(note.id, next);
      undoSteps.add(() async {
        final current = await widget.services.getById(note.id);
        if (current == null ||
            current.type != NoteType.checklist ||
            current.isSetAside() ||
            await _isScheduled(note.id) ||
            (current.content ?? '') != next) {
          return false;
        }
        await widget.services.updateNote(note.id, prior);
        return true;
      });
      return;
    }
    final priorCaption = note.caption;
    final saved = await widget.services.replaceCaption(
      note.id,
      text,
      expectedCaption: priorCaption,
    );
    if (!saved) throw _Refused(l10n.assistantActionFailed);
    final expectedCaption = (await widget.services.getById(note.id))?.caption;
    undoSteps.add(
      () => _undoCaption(
        note.id,
        priorCaption: priorCaption,
        expectedCaption: expectedCaption,
      ),
    );
  }

  Future<void> _appendNote(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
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
      final prior = note.content ?? '';
      final items = [
        ...parseChecklist(prior),
        for (final line in additions) ChecklistItem(text: line, done: false),
      ];
      final updated = formatChecklist(items);
      await widget.services.updateNote(note.id, updated);
      undoSteps.add(() async {
        final current = await widget.services.getById(note.id);
        if (current == null ||
            current.type != NoteType.checklist ||
            current.isSetAside() ||
            await _isScheduled(note.id) ||
            (current.content ?? '') != updated) {
          return false;
        }
        await widget.services.updateNote(note.id, prior);
        return true;
      });
      return;
    }
    final text = (action.text ?? action.items.join('\n')).trim();
    if (text.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
    if (note.type != NoteType.text) {
      final priorCaption = note.caption;
      final saved = await widget.services.appendCaption(note.id, text);
      if (!saved) throw _Refused(l10n.assistantActionFailed);
      final expectedCaption = (await widget.services.getById(note.id))?.caption;
      undoSteps.add(
        () => _undoCaption(
          note.id,
          priorCaption: priorCaption,
          expectedCaption: expectedCaption,
        ),
      );
      return;
    }
    final prior = note.content ?? '';
    final existing = prior.trimRight();
    final updated = existing.isEmpty ? text : '$existing\n$text';
    await widget.services.updateNote(note.id, updated);
    undoSteps.add(() async {
      final current = await widget.services.getById(note.id);
      if (current == null ||
          current.type != NoteType.text ||
          current.isSetAside() ||
          await _isScheduled(note.id) ||
          (current.content ?? '') != updated) {
        return false;
      }
      await widget.services.updateNote(note.id, prior);
      return true;
    });
  }

  Future<void> _setCaption(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
    if (note.type == NoteType.text || note.type == NoteType.checklist) {
      throw _Refused(l10n.assistantCaptionOnlyMedia);
    }
    final priorCaption = note.caption;
    final trimmed = (action.text ?? '').trim();
    if (trimmed.isEmpty) {
      if (priorCaption == null) return;
      await widget.services.setCaption(note.id, '');
    } else {
      final saved = await widget.services.replaceCaption(
        note.id,
        trimmed,
        expectedCaption: priorCaption,
      );
      if (!saved) throw _Refused(l10n.assistantActionFailed);
    }
    final expectedCaption = (await widget.services.getById(note.id))?.caption;
    if (priorCaption == expectedCaption) return;
    undoSteps.add(
      () => _undoCaption(
        note.id,
        priorCaption: priorCaption,
        expectedCaption: expectedCaption,
      ),
    );
  }

  Future<void> _merge(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    _UndoContext undoCtx,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final uniqueIds = action.noteIds.toSet().toList();
    if (uniqueIds.length < 2) throw _Refused(l10n.assistantEmptyNoteRefused);
    final notes = <Note>[];
    for (final id in uniqueIds) {
      final note = await widget.services.getById(id);
      if (note == null) throw StateError('note not found');
      if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
      notes.add(note);
    }
    final allText = notes.every((n) => n.type == NoteType.text);
    final allChecklist = notes.every((n) => n.type == NoteType.checklist);
    if (!allText && !allChecklist) {
      throw _Refused(l10n.assistantMergeIncompatibleType);
    }

    final activeReminders = [
      for (final note in notes)
        if (note.dueAt != null &&
            (note.dueRepeat != NoteRepeat.once || note.dueAt!.isAfter(now)))
          (
            dueAt: note.dueAt!.toUtc(),
            repeat: note.dueRepeat,
            clears: note.dueClears,
          ),
    ];
    final distinctReminders = activeReminders.toSet();
    if (distinctReminders.length > 1) {
      throw _Refused(l10n.assistantMergeConflictingReminders);
    }

    final Note? created;
    if (allChecklist) {
      final sourceItems = [
        for (final note in notes) ...parseChecklist(note.content),
      ];
      final mergedItems = action.text != null
          ? restoreTicks(parseChecklist(action.text), sourceItems)
          : sourceItems;
      if (mergedItems.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      created = await widget.services.captureChecklist(mergedItems);
    } else {
      final text =
          action.text?.trim() ??
          notes
              .map((note) => (note.content ?? '').trim())
              .where((part) => part.isNotEmpty)
              .join('\n\n');
      if (text.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
      created = await widget.services.captureText(text);
    }
    if (created == null) throw StateError('merge capture failed');

    final attachments = <NoteAttachment>[];
    final threadIds = <String>{};
    for (final note in notes) {
      attachments.addAll(await widget.services.attachmentsFor(note.id));
      for (final thread in await widget.services.threadsForNote(note.id)) {
        threadIds.add(thread.id);
      }
    }
    final index = await widget.services.worker.folderIndex();
    try {
      final titles = notes
          .map((n) => n.title?.trim() ?? '')
          .where((t) => t.isNotEmpty)
          .toSet();
      if (titles.isNotEmpty) {
        await widget.services.setTitle(created.id, titles.join(' · '));
      }
      final emoji = notes
          .map((n) => n.emoji?.trim() ?? '')
          .where((e) => e.isNotEmpty)
          .firstOrNull;
      if (emoji != null) {
        await widget.services.setNoteEmoji(created.id, emoji);
      }
      final cover = notes.map((n) => n.cardCover).nonNulls.firstOrNull;
      if (cover != null) {
        await widget.services.setNoteCardCover(created.id, cover);
      }
      final seenTags = <String>{};
      for (final note in notes) {
        for (final tag in note.tags) {
          if (seenTags.add(tag.name.toLowerCase())) {
            await widget.services.addTag(noteId: created.id, name: tag.name);
          }
        }
      }
      final nonNullFolders = notes
          .map((n) => index.owner[n.id])
          .nonNulls
          .toSet();
      final targetFolderId = nonNullFolders.isEmpty
          ? null
          : nonNullFolders.first;
      if (targetFolderId != null) {
        final folder = index.find(targetFolderId);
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
      for (final threadId in threadIds) {
        await widget.services.addToThread(threadId, created.id);
      }
      if (distinctReminders.length == 1) {
        final reminder = distinctReminders.single;
        await widget.services.setDueAt(
          created.id,
          reminder.dueAt,
          repeat: reminder.repeat,
          clears: reminder.clears,
        );
      }
      await _copyAttachments(created.id, attachments);
    } catch (_) {
      await widget.services.deleteNote(created.id);
      rethrow;
    }

    final createdId = created.id;
    final pinnedIds = [
      for (final note in notes)
        if (note.pinnedAt != null) note.id,
    ];
    for (final note in notes) {
      if (note.pinnedAt != null) await widget.services.unpinNote(note.id);
      await widget.services.deleteNote(note.id);
    }
    if (pinnedIds.isNotEmpty) await widget.services.pinNote(createdId);
    _threadsOf.clear();
    final createdSnapshot = await _captureNoteSnapshot(createdId);
    final sourceStamps = <String, _TrashStamp?>{
      for (final note in notes) note.id: await _captureTrashStamp(note.id),
    };
    undoSteps.add(() async {
      if (createdSnapshot == null ||
          !await _matchesNoteSnapshot(
            createdId,
            createdSnapshot,
            checkRev: true,
          )) {
        return false;
      }
      for (final note in notes) {
        final stamp = sourceStamps[note.id];
        if (stamp == null ||
            !await _matchesTrashStamp(note.id, stamp, undoCtx)) {
          return false;
        }
      }
      await widget.services.unpinNote(createdId);
      await widget.services.deleteNote(createdId);
      for (final note in notes) {
        await widget.services.undelete(note.id);
      }
      for (final id in pinnedIds) {
        await widget.services.pinNote(id);
      }
      _threadsOf.clear();
      return true;
    });
  }

  Future<void> _toChecklist(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    _UndoContext undoCtx,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
    if (note.type != NoteType.text) {
      throw _Refused(l10n.assistantToChecklistTextOnly);
    }
    final source = action.text ?? note.content ?? '';
    final normalized = [
      for (final line in source.split('\n'))
        if (line.trim().isNotEmpty)
          RegExp(r'^\s*[-*]?\s*\[[ xX]\]').hasMatch(line)
              ? line
              : line.trim().replaceFirst(RegExp(r'^[-*]\s*'), ''),
    ].join('\n');
    final items = parseChecklist(normalized);
    if (items.isEmpty) throw _Refused(l10n.assistantEmptyNoteRefused);
    final attachments = await widget.services.attachmentsFor(note.id);
    final threads = await widget.services.threadsForNote(note.id);
    final index = await widget.services.worker.folderIndex();
    final created = await widget.services.captureChecklist(items);
    if (created == null) throw StateError('checklist capture failed');

    try {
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
      for (final thread in threads) {
        await widget.services.addToThread(thread.id, created.id);
      }
      final due = note.dueAt;
      if (due != null &&
          (note.dueRepeat != NoteRepeat.once || due.isAfter(now))) {
        await widget.services.setDueAt(
          created.id,
          due,
          repeat: note.dueRepeat,
          clears: note.dueClears,
        );
      }
      await _copyAttachments(created.id, attachments);
    } catch (_) {
      await widget.services.deleteNote(created.id);
      rethrow;
    }

    final wasPinned = note.pinnedAt != null;
    if (wasPinned) await widget.services.unpinNote(note.id);
    await widget.services.deleteNote(note.id);
    if (wasPinned) await widget.services.pinNote(created.id);
    _threadsOf.clear();
    final createdSnapshot = await _captureNoteSnapshot(created.id);
    final sourceStamp = await _captureTrashStamp(note.id);
    undoSteps.add(() async {
      if (createdSnapshot == null ||
          sourceStamp == null ||
          !await _matchesNoteSnapshot(
            created.id,
            createdSnapshot,
            checkRev: true,
          ) ||
          !await _matchesTrashStamp(note.id, sourceStamp, undoCtx)) {
        return false;
      }
      if (wasPinned) await widget.services.unpinNote(created.id);
      await widget.services.deleteNote(created.id);
      await widget.services.undelete(note.id);
      if (wasPinned) await widget.services.pinNote(note.id);
      _threadsOf.clear();
      return true;
    });
  }

  Future<void> _check(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
    DateTime now,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    if (note.isSetAside(now)) throw _Refused(l10n.assistantArchivedReadOnly);
    final items = parseChecklist(note.content);
    final index = action.index!;
    if (index >= items.length) throw RangeError.index(index, items);
    final want = action.flag;
    if (want != null && items[index].done == want) return;
    final prior = note.content ?? '';
    await widget.services.toggleChecklistItem(action.noteId!, index);
    final expectedContent = (await widget.services.getById(action.noteId!))
        ?.content;
    undoSteps.add(() async {
      final current = await widget.services.getById(action.noteId!);
      if (current == null ||
          current.type != NoteType.checklist ||
          current.isSetAside() ||
          await _isScheduled(action.noteId!) ||
          current.content != expectedContent) {
        return false;
      }
      await widget.services.updateNote(action.noteId!, prior);
      return true;
    });
  }

  Future<void> _applyTags(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
  ) async {
    final note = await widget.services.getById(action.noteId!);
    if (note == null) throw StateError('note not found');
    final priorTags = {for (final t in note.tags) t.name.toLowerCase(): t};
    final existing = await widget.services.listTags();
    final removedNames = <String>[];
    final addedNames = <String>[];
    for (final name in action.removeTags) {
      final match = existing
          .where((tag) => tag.name.toLowerCase() == name.toLowerCase())
          .firstOrNull;
      if (match == null) continue;
      final hadTag = priorTags.containsKey(match.name.toLowerCase());
      await widget.services.removeTag(noteId: action.noteId!, tagId: match.id);
      if (hadTag) removedNames.add(match.name);
    }
    for (final name in action.addTags) {
      final hadTag = priorTags.containsKey(name.toLowerCase());
      await widget.services.addTag(noteId: action.noteId!, name: name);
      if (!hadTag) addedNames.add(name);
    }
    if (removedNames.isEmpty && addedNames.isEmpty) return;
    undoSteps.add(() async {
      final current = await widget.services.getById(action.noteId!);
      if (current == null) return false;
      final currentNames = {for (final t in current.tags) t.name.toLowerCase()};
      for (final name in addedNames) {
        if (!currentNames.contains(name.toLowerCase())) return false;
      }
      for (final name in removedNames) {
        if (currentNames.contains(name.toLowerCase())) return false;
      }
      if (current.tags.length - addedNames.length + removedNames.length >
          nexMaxTagsPerNote) {
        return false;
      }
      final all = await widget.services.listTags();
      for (final name in addedNames) {
        final tag = all
            .where((t) => t.name.toLowerCase() == name.toLowerCase())
            .firstOrNull;
        if (tag != null) {
          await widget.services.removeTag(
            noteId: action.noteId!,
            tagId: tag.id,
          );
        }
      }
      for (final name in removedNames) {
        await widget.services.addTag(noteId: action.noteId!, name: name);
      }
      return true;
    });
  }
}
