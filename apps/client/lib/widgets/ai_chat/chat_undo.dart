part of '../ai_chat_sheet.dart';

/// Instant equality in UTC (null equals null).
bool _sameInstant(DateTime? a, DateTime? b) {
  if (a == null || b == null) return a == b;
  return a.toUtc().isAtSameMomentAs(b.toUtc());
}

/// Shared state for a single confirmed batch's LIFO Undo closures so chained
/// actions within the same batch still unwind cleanly in reverse order while
/// external changes are rejected.
class _UndoContext {
  final Map<String, ({int actualRev, int logicalRev})> commitmentRevs = {};
  final Set<String> folderReleasedNotes = {};
  final Set<String> folderUpdatedIds = {};
  final Map<String, _TrashStamp> redeletedByUndo = {};
  final Map<String, DateTime?> rearchivedByUndo = {};
}

@immutable
class _TrashStamp {
  const _TrashStamp({required this.rev, required this.deletedAt});

  final int rev;
  final DateTime? deletedAt;

  bool matches(_TrashStamp other) =>
      rev == other.rev && _sameInstant(deletedAt, other.deletedAt);
}

@immutable
class _AttachmentStamp {
  const _AttachmentStamp({
    required this.id,
    required this.mediaHash,
    required this.name,
    required this.caption,
    required this.ocrText,
    required this.transcriptText,
  });

  factory _AttachmentStamp.from(NoteAttachment att) => _AttachmentStamp(
    id: att.id,
    mediaHash: att.mediaHash,
    name: att.name,
    caption: att.caption,
    ocrText: att.ocrText,
    transcriptText: att.transcriptText,
  );

  final String id;
  final String mediaHash;
  final String? name;
  final String? caption;
  final String? ocrText;
  final String? transcriptText;

  @override
  bool operator ==(Object other) =>
      other is _AttachmentStamp &&
      id == other.id &&
      mediaHash == other.mediaHash &&
      name == other.name &&
      caption == other.caption &&
      ocrText == other.ocrText &&
      transcriptText == other.transcriptText;

  @override
  int get hashCode =>
      Object.hash(id, mediaHash, name, caption, ocrText, transcriptText);
}

@immutable
class _NoteSnapshot {
  const _NoteSnapshot({
    required this.type,
    required this.content,
    required this.mediaUri,
    required this.mediaHash,
    required this.title,
    required this.caption,
    required this.emoji,
    required this.cardCover,
    required this.dueAt,
    required this.dueRepeat,
    required this.dueClears,
    required this.pinned,
    required this.setAside,
    required this.setAsideUntil,
    required this.tagIds,
    required this.folderId,
    required this.threadIds,
    required this.attachments,
    required this.rev,
  });

  final NoteType type;
  final String? content;
  final String? mediaUri;
  final String? mediaHash;
  final String? title;
  final String? caption;
  final String? emoji;
  final NoteCardCover? cardCover;
  final DateTime? dueAt;
  final NoteRepeat dueRepeat;
  final bool dueClears;
  final bool pinned;
  final bool setAside;
  final DateTime? setAsideUntil;
  final Set<String> tagIds;
  final String? folderId;
  final Set<String> threadIds;
  final List<_AttachmentStamp> attachments;
  final int rev;

  bool matches(_NoteSnapshot other, {bool checkRev = false}) =>
      (!checkRev || rev == other.rev) &&
      type == other.type &&
      content == other.content &&
      mediaUri == other.mediaUri &&
      mediaHash == other.mediaHash &&
      title == other.title &&
      caption == other.caption &&
      emoji == other.emoji &&
      cardCover == other.cardCover &&
      _sameInstant(dueAt, other.dueAt) &&
      dueRepeat == other.dueRepeat &&
      dueClears == other.dueClears &&
      pinned == other.pinned &&
      setAside == other.setAside &&
      _sameInstant(setAsideUntil, other.setAsideUntil) &&
      setEquals(tagIds, other.tagIds) &&
      folderId == other.folderId &&
      setEquals(threadIds, other.threadIds) &&
      listEquals(attachments, other.attachments);
}

extension _ChatUndo on _AiChatSheetState {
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

  Future<bool> _isScheduled(String noteId) async =>
      (await widget.services.scheduledNotes()).any((s) => s.id == noteId);

  Future<_NoteSnapshot?> _captureNoteSnapshot(String noteId) async {
    final note = await widget.services.getById(noteId);
    if (note == null) return null;
    final (attachments, threads, index) = await (
      widget.services.attachmentsFor(noteId),
      widget.services.threadsForNote(noteId),
      widget.services.worker.folderIndex(),
    ).wait;
    return _NoteSnapshot(
      type: note.type,
      content: note.content,
      mediaUri: note.mediaUri,
      mediaHash: note.mediaHash,
      title: note.title,
      caption: note.caption,
      emoji: note.emoji,
      cardCover: note.cardCover,
      dueAt: note.dueAt,
      dueRepeat: note.dueRepeat,
      dueClears: note.dueClears,
      pinned: note.pinnedAt != null,
      setAside: note.isSetAside(),
      setAsideUntil: note.setAsideUntil,
      tagIds: {for (final tag in note.tags) tag.id},
      folderId: index.owner[noteId],
      threadIds: {for (final thread in threads) thread.id},
      attachments: [for (final att in attachments) _AttachmentStamp.from(att)],
      rev: note.rev,
    );
  }

  Future<bool> _matchesNoteSnapshot(
    String noteId,
    _NoteSnapshot expected, {
    bool checkRev = false,
  }) async {
    if (await _isScheduled(noteId)) return false;
    final current = await _captureNoteSnapshot(noteId);
    return current != null && current.matches(expected, checkRev: checkRev);
  }

  Future<_TrashStamp?> _captureTrashStamp(String noteId) async {
    final deleted = await widget.services.deletedNotes(limit: 500);
    final match = deleted.where((n) => n.id == noteId).firstOrNull;
    if (match == null) return null;
    return _TrashStamp(rev: match.rev, deletedAt: match.deletedAt);
  }

  Future<bool> _matchesTrashStamp(
    String noteId,
    _TrashStamp expected,
    _UndoContext undoCtx,
  ) async {
    if (await widget.services.getById(noteId) != null) return false;
    final current = await _captureTrashStamp(noteId);
    if (current == null) return false;
    if (current.matches(expected)) return true;
    final redeleted = undoCtx.redeletedByUndo[noteId];
    return redeleted != null && current.matches(redeleted);
  }

  Future<bool> _undoCaption(
    String noteId, {
    required String? priorCaption,
    required String? expectedCaption,
  }) async {
    final current = await widget.services.getById(noteId);
    if (current == null ||
        current.isSetAside() ||
        await _isScheduled(noteId) ||
        current.caption != expectedCaption) {
      return false;
    }
    if (priorCaption == null || priorCaption.trim().isEmpty) {
      await widget.services.setCaption(noteId, '');
      return true;
    }
    return widget.services.replaceCaption(
      noteId,
      priorCaption,
      expectedCaption: expectedCaption,
    );
  }

  Future<void> _dissolveCreatedFolderIfUntouched(FolderChange receipt) async {
    if (!receipt.created) return;
    final index = await widget.services.worker.folderIndex();
    final folder = index.find(receipt.folder.id);
    if (folder != null &&
        folder.members.isEmpty &&
        folder.archived == 0 &&
        folder.scheduled == 0 &&
        folder.name == receipt.folder.name &&
        folder.pinned == receipt.folder.pinned &&
        folder.cover == receipt.folder.cover) {
      await widget.services.changeFolder(
        FolderChange(FolderAction.dissolve, folder),
      );
    }
  }

  Future<bool> _undoFolderMove(
    FolderChange receipt,
    _UndoContext undoCtx,
  ) async {
    final undone = await widget.services.changeFolder(receipt);
    if (undone != null && undone.skipped == 0) {
      undoCtx.folderReleasedNotes.addAll(receipt.selection.keys);
      if (receipt.created &&
          undoCtx.folderUpdatedIds.contains(receipt.folder.id)) {
        await _dissolveCreatedFolderIfUntouched(receipt);
      }
      return true;
    }
    if (receipt.action != FolderAction.revert ||
        receipt.selection.isEmpty ||
        !receipt.selection.keys.every(undoCtx.folderReleasedNotes.contains)) {
      return false;
    }
    final index = await widget.services.worker.folderIndex();
    final isRemove = receipt.loose.isNotEmpty;
    final expectedOwner = isRemove ? null : receipt.folder.id;
    for (final entry in receipt.selection.entries) {
      final noteId = entry.key;
      final priorOwner = entry.value;
      if (await widget.services.getById(noteId) == null ||
          await _isScheduled(noteId) ||
          index.owner[noteId] != expectedOwner) {
        return false;
      }
      if (priorOwner != null && index.find(priorOwner) == null) return false;
      if (priorOwner == null &&
          !isRemove &&
          index.find(receipt.folder.id) == null) {
        return false;
      }
    }
    for (final entry in receipt.selection.entries) {
      final fresh = await widget.services.worker.folderIndex();
      final noteId = entry.key;
      final priorOwner = entry.value;
      final FolderChange? step;
      if (priorOwner == null) {
        final folder = fresh.find(receipt.folder.id);
        if (folder == null) return false;
        step = await widget.services.changeFolder(
          FolderChange(
            FolderAction.remove,
            folder,
            selection: {noteId: expectedOwner},
          ),
        );
      } else {
        final folder = fresh.find(priorOwner);
        if (folder == null) return false;
        step = await widget.services.changeFolder(
          FolderChange(
            FolderAction.assign,
            folder,
            selection: {noteId: expectedOwner},
          ),
        );
      }
      if (step == null) return false;
    }
    undoCtx.folderReleasedNotes.addAll(receipt.selection.keys);
    if (receipt.created) {
      await _dissolveCreatedFolderIfUntouched(receipt);
    }
    return true;
  }

  Future<bool> _undoFolderDelete(
    FolderChange receipt,
    _UndoContext undoCtx,
  ) async {
    final undone = await widget.services.changeFolder(receipt);
    if (undone != null && undone.skipped == 0) {
      undoCtx.folderReleasedNotes.addAll(receipt.selection.keys);
      return true;
    }
    return false;
  }

  Future<bool> _undoDeleteNote(
    String noteId, {
    required _TrashStamp stamp,
    required bool wasPinned,
    required _UndoContext undoCtx,
  }) async {
    if (!await _matchesTrashStamp(noteId, stamp, undoCtx)) return false;
    await widget.services.undelete(noteId);
    if (wasPinned) await widget.services.pinNote(noteId);
    return true;
  }

  Future<bool> _undoArchiveNote(
    String noteId, {
    required bool priorSetAside,
    required DateTime? priorUntil,
    required bool wasPinned,
    required DateTime? expectedAt,
    required DateTime? expectedUntil,
    required _UndoContext undoCtx,
  }) async {
    final current = await widget.services.getById(noteId);
    final matchesAt =
        _sameInstant(current?.setAsideAt, expectedAt) ||
        (undoCtx.rearchivedByUndo.containsKey(noteId) &&
            _sameInstant(
              current?.setAsideAt,
              undoCtx.rearchivedByUndo[noteId],
            ));
    if (current == null ||
        !current.isSetAside() ||
        !_sameInstant(current.setAsideUntil, expectedUntil) ||
        !matchesAt) {
      return false;
    }
    if (!priorSetAside) {
      await widget.services.bringBack(noteId);
      if (wasPinned) await widget.services.pinNote(noteId);
      return true;
    }
    if (priorUntil != null && !priorUntil.isAfter(DateTime.now())) return false;
    final saved = await widget.services.setAside(noteId, until: priorUntil);
    if (!saved) return false;
    undoCtx.rearchivedByUndo[noteId] = (await widget.services.getById(noteId))
        ?.setAsideAt;
    return true;
  }

  Future<bool> _undoUnarchiveNote(
    String noteId, {
    required DateTime? priorUntil,
    required _NoteSnapshot postSnapshot,
    required _UndoContext undoCtx,
  }) async {
    if (!await _matchesNoteSnapshot(noteId, postSnapshot)) return false;
    if (priorUntil != null && !priorUntil.isAfter(DateTime.now())) return false;
    final saved = await widget.services.setAside(noteId, until: priorUntil);
    if (!saved) return false;
    undoCtx.rearchivedByUndo[noteId] = (await widget.services.getById(noteId))
        ?.setAsideAt;
    return true;
  }

  Future<bool> _undoRestoreNote(
    String noteId, {
    required _NoteSnapshot restoredSnapshot,
    required _UndoContext undoCtx,
  }) async {
    if (!await _matchesNoteSnapshot(noteId, restoredSnapshot)) return false;
    await widget.services.deleteNote(noteId);
    final newStamp = await _captureTrashStamp(noteId);
    if (newStamp != null) undoCtx.redeletedByUndo[noteId] = newStamp;
    return true;
  }

  Future<bool> _undoEmoji(
    String noteId, {
    required String? prior,
    required String? expected,
  }) async {
    final current = await widget.services.getById(noteId);
    if (current == null ||
        await _isScheduled(noteId) ||
        current.emoji != expected) {
      return false;
    }
    await widget.services.setNoteEmoji(noteId, prior);
    return true;
  }

  Future<bool> _undoDiscardScheduled(
    String noteId, {
    required _TrashStamp stamp,
    required DateTime? priorReleaseAt,
    required _UndoContext undoCtx,
  }) async {
    if (!await _matchesTrashStamp(noteId, stamp, undoCtx)) return false;
    await widget.services.undelete(noteId);
    if (priorReleaseAt != null &&
        priorReleaseAt.isAfter(DateTime.now().toUtc())) {
      await widget.services.scheduleNote(noteId, priorReleaseAt);
    }
    return true;
  }

  Future<bool> _undoRemind(
    String noteId, {
    required DateTime? priorDue,
    required NoteRepeat priorRepeat,
    required bool priorClears,
    required DateTime? expectedDue,
    required NoteRepeat expectedRepeat,
    required bool expectedClears,
  }) async {
    final current = await widget.services.getById(noteId);
    if (current == null ||
        await _isScheduled(noteId) ||
        !_sameInstant(current.dueAt, expectedDue) ||
        current.dueRepeat != expectedRepeat ||
        current.dueClears != expectedClears) {
      return false;
    }
    final canRestore =
        priorDue == null ||
        priorRepeat != NoteRepeat.once ||
        priorDue.isAfter(DateTime.now());
    if (!canRestore) return false;
    await widget.services.setDueAt(
      noteId,
      priorDue,
      repeat: priorRepeat,
      clears: priorClears,
    );
    return true;
  }

  Future<bool> _undoPin(String noteId, {required bool pinned}) async {
    final current = await widget.services.getById(noteId);
    if (pinned) {
      if (current == null || current.pinnedAt == null) return false;
      await widget.services.unpinNote(noteId);
      return true;
    }
    if (current == null ||
        current.pinnedAt != null ||
        current.isSetAside() ||
        await _isScheduled(noteId)) {
      return false;
    }
    return widget.services.pinNote(noteId);
  }

  Future<bool> _undoTitle(
    String noteId, {
    required String? prior,
    required String? expected,
  }) async {
    final current = await widget.services.getById(noteId);
    if (current == null ||
        await _isScheduled(noteId) ||
        current.title != expected) {
      return false;
    }
    await widget.services.setTitle(noteId, prior);
    return true;
  }
}
