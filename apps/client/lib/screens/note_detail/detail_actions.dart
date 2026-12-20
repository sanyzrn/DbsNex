part of '../note_detail_sheet.dart';

/// What can be done to the note from its sheet: copy, share, open, edit,
/// remind, tag, pin.
extension _DetailActions on _NoteDetailSheetState {
  Future<void> _pickThreads(String noteId) async {
    final changed = await showThreadPicker(
      context,
      services: widget.services,
      noteId: noteId,
    );
    // The picker answers whether anything moved; a dismissed picker used to
    // cost this sheet a full repaint mid sheet-close transition.
    if (changed) await _reload();
  }

  Future<void> _openThread(NoteThread thread) async {
    await Navigator.push(
      context,
      NexPageRoute<void>(
        builder: (_) => ThreadScreen(
          services: widget.services,
          preferences: widget.preferences,
          thread: thread,
        ),
      ),
    );
    await _reload();
  }

  /// The text the main copy action hands to the clipboard: [Note.copyText],
  /// the same as Copy in the hold menu — a caption once there is one, not
  /// the transcript/OCR text underneath it. That text keeps its own small
  /// copy icon in the AI panel (see [_copyDerivedText]).
  String? _copyableText(Note note) {
    final snippet = note.type == NoteType.text ? _snippetFor(note) : null;
    if (snippet != null) {
      return snippet.code.trim().isEmpty ? null : snippet.code;
    }
    return note.copyText;
  }

  /// The note's own words, wherever they live.
  ///
  /// [Note.displayText] prefers a caption the user wrote, which is the right
  /// answer for the card and the wrong one here: a photo captioned "receipt"
  /// with a page of Persian read out of it has a page worth translating and a
  /// one-word caption that is not.
  String _translatableText(Note note) => note.aiSourceText ?? '';

  void _toast(String message) {
    nexShowBanner(context, message: message);
  }

  Future<void> _copyText() async {
    final note = _note;
    if (note == null) return;
    final l10n = AppLocalizations.of(context);
    final text = await nexCopyTextOf(note);
    if (!mounted) return;
    if (text == null) {
      _toast(l10n.nothingToCopy);
      return;
    }
    await nexCopy(context, text);
  }

  /// Copies one of the AI panel's own texts — a transcript, an OCR read, a
  /// summary — rather than [_copyableText]'s fallback chain, which is the
  /// note's own content first and would copy the wrong thing here.
  Future<void> _copyDerivedText(String text) async {
    await nexCopy(context, text);
  }

  Future<void> _copyPath() async {
    final note = _note;
    final uri = note?.mediaUri;
    if (uri == null) return;
    await nexCopy(context, uri);
  }

  /// Hands the note's media to the OS, exactly as a file manager would: the
  /// default handler opens it, or the system asks which app should.
  Future<void> _openExternally() async {
    final note = _note;
    final uri = note?.mediaUri;
    if (uri == null) return;
    final l10n = AppLocalizations.of(context);
    // Off the UI isolate: a cold or scoped-storage file can take a moment.
    final exists = await File(uri).exists();
    if (!mounted) return;
    if (!exists) {
      _toast(l10n.mediaUnavailable);
      return;
    }
    final result = await nexOpenFile(uri, mimeType: note?.mimeType);
    if (!mounted) return;
    if (result != FileOpenOutcome.opened) _toast(l10n.cannotOpen);
  }

  Future<void> _editImage() async {
    final note = _note;
    final source = note?.mediaUri;
    if (note == null || source == null) return;
    try {
      final original = await File(source).readAsBytes();
      if (!mounted) return;
      final edited = await Navigator.of(context).push<Uint8List>(
        NexPageRoute(
          swipeBackEnabled: false,
          builder: (_) => PhotoCropScreen(
            image: original,
            drafts: widget.preferences?.editorDrafts,
            draftKey: 'photo-${note.id}',
          ),
        ),
      );
      if (edited == null || !mounted) return;
      // Never overwrite the original. A failed database write must not leave
      // the note pointing at bytes that changed underneath it.
      final dest = p.join(
        widget.services.mediaDir,
        'edited-${DateTime.now().microsecondsSinceEpoch}${photoExtension(edited)}',
      );
      final (_, hash) = await (
        File(dest).writeAsBytes(edited, flush: true),
        compute(sha256OfBytes, edited),
      ).wait;
      // An exception can follow a committed write (lost worker response or
      // failed refresh). Leave cleanup to reference-aware media maintenance.
      await widget.services.updateImageMedia(
        note.id,
        dest,
        hash,
        refresh: false,
      );
      await _refreshSavedPhoto('photo-${note.id}', _reload);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).editPhotoFailed,
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _refreshSavedPhoto(
    String key,
    Future<void> Function() reload,
  ) async {
    final services = widget.services;
    final drafts = widget.preferences?.editorDrafts;
    try {
      // Read the affected detail first so it can show the durable edit while
      // the timeline updates independently.
      if (mounted) await reload();
    } catch (error) {
      unawaited(NexCrashLog.handled('photo.refresh', error));
    }
    unawaited(
      services.refreshTimeline().catchError((Object error) {
        unawaited(NexCrashLog.handled('photo.refreshTimeline', error));
      }),
    );
    try {
      drafts?.clear('$key-crop');
      drafts?.clear('$key-annotation');
    } catch (error) {
      unawaited(NexCrashLog.handled('photo.clearDraft', error));
    }
  }

  /// Opens a link note in whatever handles the web on this device.
  ///
  /// `externalApplication` rather than an in-app view: a bookmark is a
  /// promise to hand you back to the page, and a stripped-down web view
  /// without your session, your extensions or your history is not that page.
  Future<void> _openLink() async {
    final url = _note?.linkUrl;
    if (url == null) return;
    final l10n = AppLocalizations.of(context);
    // A malformed address is a link that cannot be opened, not an exception
    // thrown before the launcher is even asked.
    final uri = Uri.tryParse(url);
    if (uri == null) {
      _toast(l10n.cannotOpen);
      return;
    }
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    ).catchError((Object _) => false);
    if (!mounted) return;
    if (!opened) _toast(l10n.cannotOpen);
  }

  /// Opens the in-app reading view for a saved link note. Only fetches the
  /// article on demand (or opens the saved offline copy without internet).
  Future<void> _readLink() async {
    final note = _note;
    final url = note?.linkUrl?.trim();
    if (note == null || url == null || url.isEmpty) return;
    await Navigator.of(context).push<void>(
      NexPageRoute<void>(
        builder: (_) => ArticleReaderScreen(
          noteId: note.id,
          url: url,
          initialTitle: note.title,
          store: widget.services.articles,
          preferences: widget.preferences,
          fetchArticle: widget.articleFetcher,
          openInBrowser: widget.articleBrowserOpener,
          related: (article) => NexRelatedArchive(
            services: widget.services,
            preferences: widget.preferences,
            title: article.title,
            excerpt: article.blocks
                .take(2)
                .map((block) => block.text)
                .join(' '),
            url: url,
            excludeId: note.id,
          ),
        ),
      ),
    );
  }

  /// Ticks one line of a checklist and re-reads the note.
  ///
  /// Straight through to the repository, which rewrites the note's content —
  /// there is no local list being edited here, so nothing can drift out of
  /// step with what is stored.
  Future<void> _toggleItem(int index) async {
    final note = _note;
    // An archived note is read until it is unarchived (2.3.3).
    if (note == null || note.isSetAside()) return;
    final items = note.checklistItems;
    // The last open line: the one touch that finishes the list.
    final finishing =
        index >= 0 &&
        index < items.length &&
        !items[index].done &&
        items.where((item) => !item.done).length == 1;
    await widget.services.toggleChecklistItem(note.id, index);
    if (!mounted) return;
    // The tier vocabulary (F-03): one line crossing off is a selection
    // moving — the cheap tick; finishing the whole list is the one
    // completion strong enough to keep the thud it already had.
    if (finishing) {
      if (widget.preferences?.haptics ?? true) nexThud();
    } else {
      nexTick();
    }
    await _reload();
  }

  /// The note's optional headline. Empty clears it, so the one control both
  /// names a note and un-names it.
  /// Shares the media itself for a file, photo or voice note, and the body for
  /// a text note — sharing a text note as a zero-byte attachment would be
  /// useless to whatever receives it.
  Future<void> _share() async {
    final note = _note;
    if (note == null) return;
    final l10n = AppLocalizations.of(context);
    if (!await nexShareNote(note, attachments: _attachments) && mounted) {
      _toast(l10n.nothingToCopy);
    }
  }

  Future<void> _shareCodeFile() async {
    final note = _note;
    if (note == null) return;
    final l10n = AppLocalizations.of(context);
    if (!await nexShareCodeFile(note) && mounted) {
      nexShowBanner(
        context,
        message: l10n.codeShareFailed,
        kind: NexBannerKind.failed,
      );
    }
  }

  /// Saves a copy where the person chooses: the system's own save dialog,
  /// so Downloads, Documents or a cloud drive, instead of the app's private
  /// folder that most phones keep out of reach.
  Future<void> _saveToDevice() async {
    final note = _note;
    if (note == null) return;
    final l10n = AppLocalizations.of(context);
    final outcome = await nexSaveNoteToDevice(note);
    if (!mounted) return;
    switch (outcome) {
      case null:
        _toast(l10n.nothingToCopy);
      case SaveOutcome.saved:
        nexShowBanner(context, message: l10n.savedToDevice);
      case SaveOutcome.failed:
        nexShowBanner(
          context,
          message: l10n.saveToDeviceFailed,
          kind: NexBannerKind.failed,
        );
      case SaveOutcome.cancelled:
        break;
    }
  }

  /// Renames a file note. Only the name it is shown, searched, shared and
  /// saved under changes: the file on disk is stored by its content and
  /// does not move.
  Future<void> _renameFile() async {
    final note = _note;
    if (note == null || !note.hasNamedFile) return;
    final name = await nexAskFileName(
      context,
      current: note.originalFilename ?? '',
    );
    if (name == null || !mounted || name == note.originalFilename) return;
    try {
      await widget.services.updateNote(note.id, name);
      await _reload();
    } catch (error) {
      unawaited(NexCrashLog.handled('detail.rename', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _convertMarkdown() async {
    final note = _note;
    if (note == null || _convertingMarkdown) return;
    _rebuild(() => _convertingMarkdown = true);
    try {
      await widget.services.convertMarkdown(note);
      await _reload();
    } catch (error) {
      unawaited(NexCrashLog.handled('note.convertMarkdown', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).markdownConvertFailed,
        );
      }
    } finally {
      if (mounted) _rebuild(() => _convertingMarkdown = false);
    }
  }

  Future<void> _editContent() async {
    final note = _note;
    final preferences = widget.preferences;
    if (note == null || note.type != NoteType.text) return;
    if (preferences == null) return;
    final snippet = _snippetFor(note);
    if (snippet != null) {
      final draftKey = 'code-${note.id}';
      final edited = await NexSnippetEditorSheet.show(
        context,
        initial: snippet,
        preferences: preferences,
        draftKey: draftKey,
      );
      if (edited == null || edited.code.trim().isEmpty) return;
      // The code is stored in its fence exactly as it came back: the fence
      // is the note's, and the code is the person's, trailing spaces and
      // all. Nothing here trims.
      if (edited.code == snippet.code &&
          edited.language == snippet.language &&
          edited.rawLanguage == snippet.rawLanguage) {
        preferences.editorDrafts?.clear(draftKey);
        return;
      }
      try {
        await widget.services.updateNote(note.id, edited.markdown);
      } catch (error) {
        unawaited(NexCrashLog.handled('note.saveSnippet', error));
        if (mounted) {
          nexShowBanner(
            context,
            message: AppLocalizations.of(context).captureFailed,
            kind: NexBannerKind.failed,
          );
        }
        return;
      }
      preferences.editorDrafts?.clear(draftKey);
      await _reload();
      return;
    }
    final value = await NoteEditorSheet.show(
      context,
      initial: note.content ?? '',
      draftKey: 'note-${note.id}',
      preferences: preferences,
      noteId: note.id,
    );
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return;
    if (trimmed == note.content ||
        value == nexNormalizedEditorText(note.content ?? '')) {
      preferences.editorDrafts?.clear('note-${note.id}');
      return;
    }
    try {
      await widget.services.updateNote(note.id, trimmed);
    } catch (error) {
      unawaited(NexCrashLog.handled('note.saveText', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    preferences.editorDrafts?.clear('note-${note.id}');
    await widget.services.refreshTimeline();
    await _reload();
  }

  /// Editing a checklist: the same sheet it was written in, seeded.
  ///
  /// There was no way to fix a typo, add the thing you forgot, or drop a line
  /// — a checklist could be ticked and nothing else. Reusing the capture
  /// sheet rather than building a row-per-item editor is what makes all three
  /// of those the same gesture: it is a field of lines, so adding is Enter
  /// and removing is deleting the line.
  ///
  /// The ticks come back across by [restoreTicks]: the editor carries text
  /// and nothing else, and saving what it returns as-is would untick the
  /// whole list.
  Future<void> _editChecklist() async {
    final note = _note;
    final preferences = widget.preferences;
    if (note == null || note.type != NoteType.checklist) return;
    if (preferences == null) return;
    final before = note.checklistItems;
    final edited = await nexShowSheet<List<ChecklistItem>>(
      context: context,
      dismissible: false,
      // A draft-guarded sheet must not also be swipe-to-close: the swipe
      // walks past the guard's PopScope, so an edit in progress is dropped
      // without the discard question — and the discarded text lingers in
      // the drafts to reappear on the next edit. The guard's own paths
      // (back, ×) already ask.
      swipeToClose: false,
      builder: (_) => ChecklistCaptureSheet(
        preferences: preferences,
        initial: before,
        draftKey: 'checklist-${note.id}',
      ),
    );
    if (edited == null) return;
    final content = formatChecklist(restoreTicks(edited, before));
    if (content == note.content) {
      preferences.editorDrafts?.clear('checklist-${note.id}');
      return;
    }
    try {
      await widget.services.updateNote(note.id, content);
      preferences.editorDrafts?.clear('checklist-${note.id}');
      await widget.services.refreshTimeline();
      await _reload();
    } catch (error) {
      unawaited(NexCrashLog.handled('detail.editChecklist', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  /// The reminder menu: four times someone actually means, and a picker.
  ///
  /// Quick choices rather than a date picker first. "Tomorrow morning" is
  /// what people say, and making them assemble it out of a calendar and a
  /// clock to say it is the reason reminder features go unused.
  Future<void> _pickReminder() async {
    final note = _note;
    if (note == null) return;
    // The picker itself lives in `reminder_picker.dart`: a swipe on the
    // timeline opens the same sheet, and two copies of a date-and-permission
    // flow is two places for it to drift.
    if (await nexPickReminder(
      context: context,
      services: widget.services,
      note: note,
    )) {
      await _reload();
    }
  }

  /// Tagging a note.
  ///
  /// The dialog used to offer five hardcoded starter names and a colour grid,
  /// and no way to reach the tags the user had actually made — so the one list
  /// it needed to show was the one list it did not have.
  Future<void> _addTag() async {
    final note = _note;
    if (note == null || note.isSetAside()) return;
    final all = await widget.services.listTags();
    if (!mounted) return;
    final choices = await TagPickerSheet.show(
      context,
      tags: all,
      alreadyOn: note.tags.map((t) => t.id).toSet(),
    );
    if (choices == null || choices.isEmpty || !mounted) return;
    var failed = false;
    for (final choice in choices) {
      try {
        await widget.services.addTag(
          noteId: widget.noteId,
          name: choice.tag?.name ?? choice.name!,
          color: choice.color,
        );
      } on StateError {
        break;
      } catch (error) {
        unawaited(NexCrashLog.handled('detail.addTag', error));
        failed = true;
      }
    }
    await widget.services.refreshTimeline();
    await _reload();
    if (failed && mounted) {
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).captureFailed,
        kind: NexBannerKind.failed,
      );
    }
  }

  /// The ✕ on a tag chip. It used to be a one-way door: the tag left with
  /// no sound and no way back, and putting it on again meant opening the
  /// picker and finding it. The banner hands it straight back — [addTag] is
  /// idempotent per note, so undo is the same write the chip's ✕ reversed.
  Future<void> _removeTag(Note note, Tag tag) async {
    await widget.services.removeTag(noteId: note.id, tagId: tag.id);
    // Unlike _addTag, this can take a tag's usage count to zero — without a
    // refresh here, the filter row on the timeline never hears about it and
    // keeps showing a tag nothing wears anymore until some unrelated capture
    // or delete happens to trigger one.
    await widget.services.refreshTimeline();
    await _reload();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    // A direct result of the ✕ the finger just pressed: no second buzz.
    nexShowBanner(
      context,
      message: l10n.tagRemoved(nexTagLabel(tag, l10n)),
      actionLabel: l10n.undo,
      onAction: () async {
        try {
          await widget.services.addTag(
            noteId: note.id,
            name: tag.name,
            color: tag.color,
          );
          await widget.services.refreshTimeline();
          await _reload();
        } on StateError {
          // A note that predates the three-tag cap can still carry more than
          // three. Its ✕ brought it back to the cap, and putting the tag on
          // again is the one add that can be refused. The reader gets the
          // limit said to them rather than an Undo that dies in the crash
          // log with the tag still off.
          if (!mounted) return;
          nexShowBanner(context, message: TagPickerSheet.limitMessage(context));
        }
      },
      haptics: false,
    );
  }

  /// Shows this note's card in full on the timeline, or puts it back to two
  /// lines.
  ///
  /// Stored per device rather than on the note — see
  /// [NexPreferences.expandedNoteIds] for why.
  Future<void> _toggleExpanded(String noteId) async {
    final preferences = widget.preferences;
    if (preferences == null) return;
    await preferences.setNoteExpanded(
      noteId,
      !preferences.isNoteExpanded(noteId),
    );
    if (mounted) _rebuild(() {});
  }

  Future<void> _pickEmoji() async {
    final note = _note;
    if (note == null) return;
    final picked = await showNoteEmojiPicker(context, note.emoji);
    if (!mounted || picked == null || _note?.id != note.id) return;
    await widget.services.setNoteEmoji(
      note.id,
      picked == note.emoji ? null : picked,
    );
    if (mounted) await _reload();
  }

  Future<void> _togglePin() async {
    final note = _note;
    if (note == null) return;
    if (note.pinnedAt != null) {
      await widget.services.unpinNote(note.id);
    } else {
      final pinned = await widget.services.pinNote(note.id);
      if (!pinned) {
        // The five slots are full. Said here, where the press happened,
        // with the button's own word still on it — the timeline's banner
        // for the same wall offers the trip to the pins; from inside the
        // sheet there is nothing to scroll to, so the word is all there is.
        if (mounted) {
          nexShowBanner(
            context,
            message: AppLocalizations.of(context).pinLimitReached,
            haptics: false,
          );
        }
        return;
      }
    }
    await widget.services.refreshTimeline();
    await _reload();
  }

  /// Puts the note to one side and closes the sheet — it has just left the
  /// screen this sheet was opened from — or, for a note already there, brings
  /// it back and stays.
  Future<void> _toggleSetAside() async {
    final note = _note;
    if (note == null) return;
    if (note.isSetAside()) {
      await widget.services.bringBack(note.id);
      await widget.services.refreshTimeline();
      await _reload();
      return;
    }
    final count = await nexSetAsideNotes(
      context: context,
      services: widget.services,
      notes: [note],
      haptics: widget.preferences?.haptics ?? true,
    );
    if (count > 0 && mounted) Navigator.pop(context);
  }

  Future<void> _editCaption() async {
    final note = _note;
    if (note == null || note.isSetAside()) {
      return;
    }
    final preferences = widget.preferences;
    if (preferences == null) return;
    final value = await NoteEditorSheet.show(
      context,
      initial: note.caption ?? '',
      preferences: preferences,
      draftKey: 'caption-${note.id}',
      allowEmpty: true,
      noteId: note.id,
    );
    if (value == null) return;
    if (value == (note.caption ?? '')) {
      preferences.editorDrafts?.clear('caption-${note.id}');
      return;
    }
    try {
      await widget.services.setCaption(widget.noteId, value);
    } catch (error) {
      unawaited(NexCrashLog.handled('detail.editCaption', error));
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    preferences.editorDrafts?.clear('caption-${note.id}');
    await widget.services.refreshTimeline();
    await _reload();
  }
}
