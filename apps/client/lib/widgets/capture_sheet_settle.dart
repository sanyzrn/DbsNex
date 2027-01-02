part of 'capture_sheet.dart';

/// The sheet's one settlement, for every way it can close: the last words
/// written, and a checklist or link box turned into its note, the draft the
/// words were on their way from removed.
extension _CaptureSettle on _CaptureSheetState {
  void _checkpointLink(String text) {
    widget.preferences.editorDrafts?.writeSoon(
      _CaptureSheetState._linkDraftKey,
      {
        'text': text,
        'sourceDraft': _draftId,
        if (_linkRequestText == text) 'request': _conversionKey,
      },
    );
  }

  Future<void> _restoreLinkSource(String id) async {
    try {
      final source = await widget.services.worker.capturedFor('draft-$id');
      if (source == null) return;
      noteId = source.id;
      persisted = _persistedWire = source.content ?? '';
      if (source.dueAt != null && mounted && !_disposed) {
        _set(() => hasReminder = true);
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.linkSource', error));
      _linkSourceLookupFailed = true;
    } finally {
      // If no backing plain-text draft exists, clear `draft` so switching to
      // Note/Checklist/Code can still create one on the next keystroke.
      if (noteId == null) draft = null;
    }
  }

  Future<bool> _settleOnce() async {
    final link = _kind == CaptureKind.link ? writtenLink(_latestText) : null;
    if (link == null) await flush();
    final text = _latestText;
    final kind = _kind;
    try {
      final pending = _conversion;
      if (pending != null && (pending.text != text || pending.kind != kind)) {
        await widget.services.deleteNote(pending.note.id, refresh: false);
        await widget.services.purgeNote(pending.note.id);
        _conversion = null;
        _conversionKey = newUuidV7();
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.conversionCleanup', error));
      _fail();
      return false;
    }
    if (link != null) return _settleLink(link, text);
    if (_kind == CaptureKind.link && _matchesStored) {
      widget.preferences.editorDrafts?.clear(_CaptureSheetState._linkDraftKey);
    }
    final id = noteId;
    if (id == null || persisted != text) return true;
    if (text.trim().isEmpty || kind == CaptureKind.note) return true;
    Note? made;
    try {
      made = _conversion?.note;
      if (made == null) {
        switch (kind) {
          case CaptureKind.checklist:
            final items = parseChecklist(text);
            if (items.isEmpty) return true;
            // Receipted, like a link conversion: a settle that was
            // interrupted after the commit must find the list it already
            // made when it is tried again, not make a second one.
            made = await widget.services.captureWrittenChecklist(
              _conversionKey,
              items,
            );
          case CaptureKind.link:
            // A malformed address keeps the words as a regular note.
            if (!_disposed && mounted) {
              nexShowBanner(
                context,
                message: AppLocalizations.of(context).linkKeptAsNote,
                haptics: false,
              );
            }
            return true;
          case CaptureKind.note:
          case CaptureKind.code:
          case CaptureKind.voice:
            return true;
        }
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.convert', error));
      made = null;
    }
    if (made == null) {
      _fail();
      return false;
    }
    _conversion = (note: made, text: text, kind: kind);
    // Keep the source draft until both the reminder data and alarm transfer.
    // A draft that is already gone — removed from another window — has
    // nothing to transfer; the words still become their list or link rather
    // than stranding the sheet open over a note that no longer exists.
    try {
      final before = await widget.services.getById(id);
      if (before != null) {
        await widget.services.setDueAt(
          made.id,
          before.dueAt,
          repeat: before.dueRepeat,
          refresh: false,
        );
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.reminderTransfer', error));
      _fail();
      return false;
    }
    try {
      await _retireDraft(id);
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.conversionDelete', error));
      _fail();
      return false;
    }
    if (!_disposed && mounted) widget.onCommitted?.call(made.id);
    return true;
  }

  Future<bool> _settleLink(
    ({String url, String? words}) link,
    String text,
  ) async {
    try {
      await draft;
      await _writes;
      if (_linkSourceLookupFailed) {
        _linkSourceLookupFailed = false;
        await _restoreLinkSource(_draftId);
        if (_linkSourceLookupFailed) {
          _fail();
          return false;
        }
      }
      if (_linkRequestText != text) {
        _linkRequestText = text;
        _conversionKey = newUuidV7();
        _checkpointLink(text);
        widget.preferences.editorDrafts?.flushPending();
      }
      var result = await widget.services.captureLinkRequest(
        'link-$_conversionKey',
        link.url,
        caption: link.words,
      );
      if (result.duplicateId case final existing?) {
        if (_disposed || !mounted) return false;
        final choice = await nexAskDuplicateLink(
          context,
          discardLabel: AppLocalizations.of(context).duplicateLinkDiscardDraft,
          hasDraftDetails:
              link.words?.trim().isNotEmpty == true || hasReminder || hasPhotos,
        );
        if (_disposed || !mounted || choice == null) return false;
        if (choice != DuplicateLinkChoice.copy) {
          await _retireDraft(noteId);
          if (choice == DuplicateLinkChoice.open) {
            _openedExistingLink = true;
            widget.onOpenExistingLink?.call(existing);
          }
          return true;
        }
        result = await widget.services.captureLinkRequest(
          'link-$_conversionKey',
          link.url,
          caption: link.words,
          allowDuplicate: true,
        );
      }
      final made = result.note;
      if (made == null) {
        _fail();
        return false;
      }
      _conversion = (note: made, text: text, kind: CaptureKind.link);
      final sourceId = noteId;
      var previewSource = made;
      if (sourceId != null) {
        final source = await widget.services.getById(sourceId);
        if (source?.dueAt != null) {
          await widget.services.setDueAt(
            made.id,
            source!.dueAt,
            repeat: source.dueRepeat,
            refresh: false,
          );
          previewSource = await widget.services.getById(made.id) ?? made;
        }
      }
      // Only the receipted new link owns these files. Keep the source
      // and request key until all attachments have been acknowledged.
      if (hasPhotos &&
          (_disposed ||
              !mounted ||
              !await savePhotos(widget.services, made.id))) {
        return false;
      }
      await _retireDraft(sourceId);
      if (!_disposed && mounted) {
        widget.onCommitted?.call(made.id);
        widget.onLinkCaptured?.call(previewSource);
      } else {
        unawaited(nexEnrichCapturedLink(widget.services, previewSource));
      }
      return true;
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.link', error));
      _fail();
      return false;
    }
  }

  Future<void> _retireDraft(String? id, {bool discard = false}) async {
    final journal = widget.services.captureJournal;
    journal.complete(_draftId);
    // Do not let a pending plain-text journal replay after its receipt is
    // purged. Explicit deletion must also retire an uncertain first insert.
    // A native link with no provisional text receipt has its own checkpoint;
    // normal link settlement must not wait on the plain-text journal.
    if (discard || (id != null && _kind == CaptureKind.link)) {
      await journal.flush();
    }
    if (id != null) {
      // Keep the Link checkpoint until both removals succeed.
      for (var attempt = 0; ; attempt++) {
        try {
          await widget.services.deleteNote(id, refresh: false);
          final purged = await widget.services.purgeNote(id);
          // A false purge can legitimately retain a sync tombstone, or the
          // note may already be gone. A restored active note, however, is
          // not a successful discard and must leave the capture open.
          if (discard && !purged && await widget.services.noteExists(id)) {
            throw StateError('Discarded note is still active');
          }
          break;
        } catch (_) {
          if (attempt == 1) rethrow;
        }
      }
    }
    if (_kind == CaptureKind.link) {
      widget.preferences.editorDrafts?.clear(_CaptureSheetState._linkDraftKey);
    }
    _conversion = null;
    debounce?.cancel();
    noteId = null;
    draft = null;
    persisted = '';
    _persistedWire = '';
    _latestText = '';
    if (id != null && !_disposed && mounted) widget.onRetracted?.call(id);
  }
}
