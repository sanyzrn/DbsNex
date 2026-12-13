part of 'capture_sheet.dart';

/// The sheet's one settlement, for every way it can close: the last words
/// written, and a checklist or link box turned into its note, the draft the
/// words were on their way from removed.
extension _CaptureSettle on _CaptureSheetState {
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
    if (link != null) {
      // A forced route teardown has no screen on which to ask.
      if (_disposed) return false;
      return _settleLink(link, text);
    }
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
            if (mounted) {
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
    await _retireDraft(id);
    widget.onCommitted?.call(made.id);
    return true;
  }

  Future<bool> _settleLink(
    ({String url, String? words}) link,
    String text,
  ) async {
    try {
      if (_linkRequestText != text) {
        _linkRequestText = text;
        _conversionKey = newUuidV7();
        final drafts = widget.preferences.editorDrafts;
        drafts?.writeSoon(_CaptureSheetState._linkDraftKey, {
          'text': text,
          'request': _conversionKey,
        });
        drafts?.flushPending();
      }
      var result = await widget.services.captureLinkRequest(
        'link-$_conversionKey',
        link.url,
        caption: link.words,
      );
      if (result.duplicateId case final existing?) {
        if (!mounted) return false;
        final choice = await nexAskDuplicateLink(
          context,
          canDiscardDraft: true,
        );
        if (!mounted || choice == null) return false;
        if (choice != DuplicateLinkChoice.copy) {
          await draft;
          await _writes;
          await _retireDraft(noteId);
          if (choice == DuplicateLinkChoice.open) {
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
      await draft;
      await _writes;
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
      await _retireDraft(sourceId);
      widget.onCommitted?.call(made.id);
      if (result.created) widget.onLinkCaptured?.call(previewSource);
      return true;
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.link', error));
      _fail();
      return false;
    }
  }

  Future<void> _retireDraft(String? id) async {
    _conversion = null;
    debounce?.cancel();
    noteId = null;
    draft = null;
    persisted = '';
    _persistedWire = '';
    _latestText = '';
    if (_kind == CaptureKind.link) {
      widget.preferences.editorDrafts?.clear(_CaptureSheetState._linkDraftKey);
    }
    try {
      widget.services.captureJournal.complete(_draftId);
    } catch (_) {}
    if (id == null) return;
    // This was the provisional text for a converted capture, not part of the
    // library the person asked to keep.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await widget.services.deleteNote(id, refresh: false);
        await widget.services.purgeNote(id);
        break;
      } catch (error) {
        unawaited(NexCrashLog.handled('capture.conversionDelete', error));
      }
    }
    widget.onRetracted?.call(id);
  }
}
