part of 'capture_sheet.dart';

extension _CaptureSheetWrites on _CaptureSheetState {
  /// Adds a reminder after the first draft is saved, without blocking capture.
  /// A converted checklist or link inherits that reminder on settlement.
  Future<void> _remind() async {
    if (_reminding || _closing || controller.text.trim().isEmpty) return;
    _reminding = true;
    try {
      await draft;
      // What has been typed since the first keystroke, so a reminder set here
      // is on the note as it now reads. `updateContent` never touches `due_at`
      // and `setDueAt` never touches the content, so the order of these two
      // writes does not matter.
      await flush();
      final id = noteId;
      if (id == null) return;
      final note = await widget.services.getById(id);
      if (note == null) return;
      if (!mounted) return;
      await nexPickReminder(
        context: context,
        services: widget.services,
        note: note,
      );
      final saved = await widget.services.getById(id);
      if (!mounted) return;
      _set(() => hasReminder = saved?.dueAt != null);
    } finally {
      _reminding = false;
    }
  }

  /// The held Send: the note being written arrives later instead of now.
  ///
  /// It is already a note by now (no Save button, ADR-002), so this hands
  /// that note to [NexServices.scheduleNote], which takes it back out of the
  /// library until its time — and then the sheet closes with nothing left
  /// behind to write: the draft is forgotten, not flushed, or the close
  /// would put the words straight back on the timeline. A note only: what
  /// waits is words, and it comes back as the note they were.

  Future<void> _schedule() async {
    if (_scheduling || _closing || controller.text.trim().isEmpty) return;
    if (_shown != CaptureKind.note) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.mediumImpact());
    _scheduling = true;
    var closingForSchedule = false;
    try {
      await flush();
      final id = noteId;
      if (!mounted ||
          _closing ||
          _shown != CaptureKind.note ||
          id == null ||
          !_matchesStored) {
        return;
      }
      final when = await nexPickScheduleTime(
        context: context,
        services: widget.services,
      );
      if (when == null ||
          !mounted ||
          _closing ||
          _shown != CaptureKind.note ||
          noteId != id) {
        return;
      }
      // Lock the field and tools before the final write and through the exit.
      // This keeps another capture action from racing the scheduled move.
      closingForSchedule = true;
      _set(() {
        _closing = true;
        _savedOnClose = true;
      });
      await flush();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      if (noteId != id || !_matchesStored) {
        _fail(l10n.scheduleFailed);
        return;
      }
      final scheduled = await widget.services.scheduleNote(id, when.toUtc());
      if (!mounted) return;
      if (scheduled == null) {
        _fail(l10n.scheduleFailed);
        return;
      }
      unawaited(widget.preferences.markScheduleUsed());
      // Forgotten rather than flushed: see above.
      debounce?.cancel();
      noteId = null;
      _latestText = '';
      persisted = '';
      _persistedWire = '';
      draft = null;
      widget.services.captureJournal.complete(_draftId);
      nexShowBanner(
        context,
        message: l10n.scheduleSet(nexUntilLabel(l10n, when)),
        kind: NexBannerKind.done,
      );
      _set(() => _allowClose = true);
      nexDismissKeyboard(context);
      if (mounted) Navigator.pop(context);
    } finally {
      _scheduling = false;
      if (mounted && closingForSchedule && !_allowClose) {
        _set(() {
          _closing = false;
          _savedOnClose = false;
        });
      }
    }
  }

  /// Leaves for the camera, the gallery or a file, with what was written
  /// kept first, in its kind.
  Future<void> _leaveFor(VoidCallback launch) async {
    if (_closing) return;
    _promoteComposingLinkBeforeClose();
    _set(() => _closing = true);
    if (_voiceOn) await _stopVoice(keep: true);
    final settled = await _settle();
    if (!mounted) return;
    if (!settled || !_matchesStored) {
      _settling = null;
      _set(() => _closing = false);
      return;
    }
    _set(() => _allowClose = true);
    nexDismissKeyboard(context);
    if (!mounted) return;
    if (_openedExistingLink) {
      Navigator.pop(context);
      return;
    }
    launch();
  }
}
