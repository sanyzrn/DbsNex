part of '../nex_services.dart';

/// Writing notes: capture, edits, deletion, reminders on notes. Split out of
/// NexServices (REL-10).
extension NexNoteServices on NexServices {
  bool get onlineLinkPreviews => _preferences.onlineLinkPreviews;

  // The intelligence consent and capability switch authorise the AI request.
  // Preview settings only decide whether there is website text to work with.
  bool get canSummarizeCapturedLinks =>
      !_closed &&
      _preferences.effectiveAiCapabilities.summarization &&
      aiTextAvailableWith(_preferences.aiProvider);

  Future<void> summarizeCapturedLink(
    Note captured,
    String publicMetadata,
  ) async {
    if (!canSummarizeCapturedLinks || publicMetadata.trim().isEmpty) return;
    final config = _preferences.aiProvider;
    final language = _preferences.aiOutputLanguage;
    bool stillAuthorized() {
      final current = _preferences.aiProvider;
      return canSummarizeCapturedLinks &&
          current.provider == config.provider &&
          current.apiKey == config.apiKey &&
          current.baseUrl == config.baseUrl &&
          current.model == config.model &&
          _preferences.aiOutputLanguage == language;
    }

    bool sameLink(Note? note) =>
        note != null &&
        note.linkUrl != null &&
        note.linkUrl == captured.linkUrl &&
        !note.isSetAside() &&
        note.summaryText?.trim().isNotEmpty != true;

    final before = await getById(captured.id);
    if (!sameLink(before) || !stillAuthorized()) return;
    final adapter = CloudAIAdapter(
      config: config,
      outputLanguage: language,
      client: NexServices.debugCapturedLinkAiClient,
    );
    try {
      final summary = await NexDisclosureLog.about(
        () => adapter.summarizeText(publicMetadata),
        notes: [captured.id],
      );
      if (summary == null || summary.trim().isEmpty || !stillAuthorized()) {
        return;
      }
      final current = await getById(captured.id);
      if (!sameLink(current) || !stillAuthorized()) return;
      if (await worker.saveSummaryIfCurrent(
        captured.id,
        current!.aiSourceText,
        summary,
        ifEmpty: true,
      )) {
        await refreshTimeline();
      }
    } catch (_) {
      // Website metadata already belongs to the note if the provider fails.
    } finally {
      adapter.close();
    }
  }

  Future<Note?> captureText(String content) =>
      _afterNudgeWrite(worker.captureText(content));

  Future<Note?> captureDraft(String id, String text) => _afterNudgeWrite(
    worker.captureShared({
      'requestId': 'draft-$id',
      'type': 'shared_text',
      'text': text,
    }),
  );

  Future<void> recoverCaptureDrafts() async {
    for (final draft in captureJournal.pending().toList()) {
      try {
        // Whitespace is emptiness with a card attached: inside the sheet it
        // retires the note rather than keeping one, and recovery must not
        // make it one either. A journal left at whitespace used to come back
        // as a note of blank lines on the next launch.
        if (draft.text.trim().isEmpty) {
          final existing = await worker.capturedFor('draft-${draft.id}');
          if (existing != null && !existing.updatedAt.isAfter(draft.at)) {
            await worker.deleteNote(existing.id);
          }
          captureJournal.complete(draft.id);
          continue;
        }
        final note = await captureDraft(draft.id, draft.text);
        // A journal write can fail while the database write of the same
        // text succeeds; a journal older than the note would then wind the
        // note back to a stale snapshot (DATA-05). The newer one wins.
        final behind = note != null && note.updatedAt.isAfter(draft.at);
        if (note != null && !behind && note.content != draft.text) {
          await worker.updateNote(note.id, draft.text);
        }
        captureJournal.complete(draft.id);
      } catch (_) {
        // Retry next launch without blocking the already-saved library.
      }
    }
    // The journal's file operations are serialized and off this isolate's
    // frame budget (PERF-03's settle write, made asynchronous): recovery is
    // their one caller that must see them finished — a draft it completed
    // has to be gone from the journal before this returns, or the next
    // launch would recover it again.
    await captureJournal.flush();
  }

  Future<Note?> captureChecklist(List<ChecklistItem> items) =>
      _afterNudgeWrite(worker.captureChecklist(items));

  /// What was written in the capture sheet's checklist box, as a checklist
  /// note. Keyed by [draftId], so a close that was interrupted after the
  /// commit — the sheet's settle retried — still makes one list, the same
  /// guarantee [captureWrittenLink] gives a link.
  Future<Note?> captureWrittenChecklist(
    String draftId,
    List<ChecklistItem> items,
  ) => _afterNudgeWrite(
    worker.captureShared({
      'requestId': 'checklist-$draftId',
      'type': 'checklist',
      'body': formatChecklist(items),
    }),
  );

  Future<Note?> captureLink(String url) =>
      _afterNudgeWrite(worker.captureLink(url));

  /// Saves a link in the same receipted transaction for capture and Share.
  Future<LinkCaptureResult> captureLinkRequest(
    String requestId,
    String url, {
    String? caption,
    bool allowDuplicate = false,
    bool includeSetAside = false,
    String? initialTitle,
    String? initialExcerpt,
  }) async {
    final result = await worker.captureLinkRequest(
      requestId,
      url,
      caption: caption,
      allowDuplicate: allowDuplicate,
      includeSetAside: includeSetAside,
      initialTitle: initialTitle,
      initialExcerpt: initialExcerpt,
    );
    if (result.created) _queueDailyNudge();
    return result;
  }

  /// Imports another app's export, and answers how many notes landed.
  ///
  /// The same two halves [importArchive] has always paid: the timeline told
  /// (a shared import used to leave the screen to its caller), and the
  /// reminders rebuilt — an imported note with a due date carried an alarm
  /// nowhere until the next launch's sweep noticed it.
  Future<int> importNotes(String path) async {
    final count = await _afterLibraryWrite(
      worker.importNotes(path, mediaDir: mediaDir),
    );
    try {
      await restoreReminders();
    } catch (_) {
      // The import itself is committed; alarms rebuild at the next launch.
    }
    return count;
  }

  /// Keeps the recordings the app died in the middle of (DATA-04).
  ///
  /// A `.recording` file is a memo that never reached Keep — the process
  /// was killed, or crashed, with the person still talking. Its frames are
  /// whole up to the last second written, so it is kept as a voice note
  /// like any other, with the length it actually has. One still being
  /// written (touched in the last two minutes — another window of the app
  /// may be recording) is left alone.
  Future<int> recoverVoiceRecordings({DateTime? now}) async {
    final dir = Directory(mediaDir);
    if (!dir.existsSync()) return 0;
    final idle = (now ?? DateTime.now()).subtract(const Duration(minutes: 2));
    var kept = 0;
    // Walked with the async listing: this runs during bootstrap, awaited
    // before the first frame, and the synchronous walk — a stat call per
    // entry, on a folder whose size is the whole media library — was frame
    // time spent before anything had been drawn.
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is! File ||
          !p.basename(entity.path).startsWith('voice-') ||
          !entity.path.endsWith(NexVoiceSpool.extension)) {
        continue;
      }
      try {
        if ((await entity.lastModified()).isAfter(idle)) continue;
        final durationMs = NexVoiceSpool.adtsDurationMs(
          await entity.readAsBytes(),
        );
        final saved = await NexVoiceSpool.finish(entity.path);
        if (saved == null) continue;
        final note = await captureVoice(
          mediaUri: saved,
          mediaHash: (await sha256OfFile(saved))!,
          durationMs: durationMs,
        );
        scheduleEnrichment(note.id);
        kept++;
      } catch (error) {
        unawaited(
          NexServices.noteDiagnostic('voice recovery: ${error.runtimeType}'),
        );
      }
    }
    if (kept > 0) {
      unawaited(NexServices.noteDiagnostic('voice recovered: $kept'));
    }
    return kept;
  }

  Future<Note> captureVoice({
    required String mediaUri,
    required String mediaHash,
    required int durationMs,
  }) => _afterNudgeWrite(
    worker.captureVoice(
      mediaUri: mediaUri,
      mediaHash: mediaHash,
      durationMs: durationMs,
    ),
  );

  Future<Note> capturePhoto({
    required String mediaUri,
    required String mediaHash,
  }) => _afterNudgeWrite(
    worker.capturePhoto(mediaUri: mediaUri, mediaHash: mediaHash),
  );

  Future<Note> captureFile({
    required String mediaUri,
    required String mediaHash,
    String? originalFilename,
    String? mimeType,
  }) => _afterNudgeWrite(
    worker.captureFile(
      mediaUri: mediaUri,
      mediaHash: mediaHash,
      originalFilename: originalFilename,
      mimeType: mimeType,
    ),
  );

  /// The capture sheet's own flush while the person is still typing.
  ///
  /// [updateNote] is an editor's save: it reads the note back to re-bake its
  /// reminder's notification and reloads the whole timeline window. While the
  /// sheet is open, every debounced keystroke burst used to pay for both — a
  /// note read and a 200-note timeline read per pause in the typing, none of
  /// it visible under the sheet. This writes the words, refreshes the
  /// notification only when the sheet knows a reminder is on the note
  /// ([hasReminder]), and leaves the timeline to the one refresh the sheet
  /// already does when it closes.
  Future<void> updateNoteContent(
    String id,
    String content, {
    bool hasReminder = false,
  }) async {
    await worker.updateNote(id, content);
    if (!hasReminder) return;
    try {
      final note = await worker.getById(id);
      if (note != null && note.dueAt != null) {
        await reminders.schedule(note);
      }
    } catch (_) {}
  }

  Future<void> updateNote(String id, String content) async {
    await worker.updateNote(id, content);
    // The pending notification carries the note's text, baked in when it was
    // scheduled. An edit that did not re-schedule left a reminder whose
    // notification said something the note had already stopped saying until
    // the next launch happened to rebuild it. The alarm instant is unchanged;
    // only its payload is refreshed.
    try {
      final note = await worker.getById(id);
      if (note != null && note.dueAt != null) {
        await reminders.schedule(note);
      }
    } catch (_) {}
    await refreshTimeline();
  }

  Future<void> convertMarkdown(Note note) async {
    if (note.type == NoteType.text) {
      final text = note.content ?? '';
      final bytes = utf8.encode(text);
      final target = File(p.join(mediaDir, '${newUuidV7()}.md'));
      final staging = File('${target.path}.partial');
      await staging.writeAsBytes(bytes, flush: true);
      await staging.rename(target.path);
      // Retain the file if the worker's response is lost after COMMIT.
      // Library maintenance later removes genuinely unreferenced media.
      await worker.convertMarkdown(
        note.id,
        text,
        target.path,
        sha256.convert(bytes).toString(),
      );
    } else {
      // Any file the app can read words out of — Markdown, plain text, a
      // Word or OpenDocument file, RTF, HTML — becomes a text note. Never the
      // other way round: a note only ever becomes Markdown (above).
      final source = File(note.mediaUri!);
      if (await source.length() > NexTextImport.maxBytes) {
        throw StateError('File exceeds ${NexTextImport.maxBytes} bytes');
      }
      final text = await NexTextImport.extract(
        await source.readAsBytes(),
        note.originalFilename ?? note.mediaUri!,
        mimeType: note.mimeType,
      );
      if (text == null) throw StateError('No readable text');
      await worker.convertMarkdown(note.id, text, null, null);
    }
    try {
      final fresh = await worker.getById(note.id);
      if (fresh != null && fresh.dueAt != null) await reminders.schedule(fresh);
      await refreshTimeline();
    } catch (_) {
      /* Conversion is already durable. */
    }
  }

  Future<void> updateImageMedia(
    String id,
    String mediaUri,
    String mediaHash, {
    bool refresh = true,
  }) async {
    await worker.updateImageMedia(id, mediaUri, mediaHash);
    scheduleEnrichment(id);
    if (!refresh) return;
    // The media change is already committed. A failed list refresh must never
    // be reported as a failed save: the caller would then delete the new file.
    try {
      await refreshTimeline();
    } catch (_) {}
  }

  /// Soft-deletes a note and cancels whatever alarm it still had pending.
  ///
  /// The alarm used to survive the note: the OS keeps its own schedule, the
  /// library is only consulted to rebuild, and nothing in the delete path
  /// told the scheduler anything — so a deleted note's reminder still fired,
  /// tapped through to nothing, and the plugin's boot receiver re-armed it
  /// again at every reboot. Cancelling here is what makes the library the
  /// record it claims to be: if the note is not in it, no alarm exists.
  ///
  /// [refresh] is false only on the capture sheet's way out, where several
  /// notes are settled one after another and the single `refreshTimeline`
  /// the closing sheet already does covers them all: three full timeline
  /// reads in the space of one close bought nothing the last one did not
  /// have.
  Future<void> deleteNote(String id, {bool refresh = true}) async {
    await worker.deleteNote(id);
    // Best-effort: the row is already soft-deleted, so a failure here must
    // not roll the visible state back; the next reconcile would catch it.
    try {
      await reminders.cancel(id);
    } catch (_) {}
    if (refresh) await refreshTimeline();
  }

  /// Undoes a soft delete, and re-arms the note's alarm if it has one.
  Future<void> undelete(String id, {bool refresh = true}) async {
    await worker.undelete(id);
    // The delete path cancelled the alarm (as it must). Restoring the note
    // without restoring its reminder would make delete lose data — the one
    // thing an undo is not allowed to do. A past-due one-off stays quiet,
    // matching [NexReminders.schedule]'s own rule for missed reminders.
    try {
      final note = await worker.getById(id);
      if (note != null && note.dueAt != null) {
        await reminders.schedule(note);
      }
    } catch (_) {}
    if (refresh) await refreshTimeline();
  }

  /// Restores all the notes in one Undo and refreshes after the batch.
  Future<void> undeleteNotes(Iterable<String> ids) async {
    try {
      for (final id in ids) {
        await undelete(id, refresh: false);
      }
    } finally {
      await refreshTimeline();
    }
  }

  /// Sets or clears when a note should come back up, and moves the alarm to
  /// match. Both halves or neither: a due date with no alarm behind it is a
  /// reminder that never arrives, and an alarm with no due date is one that
  /// cannot be seen or cancelled.
  ///
  /// [refresh] is false only where the caller refreshes the timeline itself
  /// immediately afterwards (the capture sheet's settlement).
  Future<void> setDueAt(
    String id,
    DateTime? when, {
    NoteRepeat repeat = NoteRepeat.once,
    bool clears = false,
    bool refresh = true,
  }) async {
    await worker.setDueAt(id, when, repeat: repeat, clears: clears);
    final note = await worker.getById(id);
    if (note == null) return;
    if (when == null) {
      await reminders.cancel(id);
    } else {
      await reminders.schedule(note);
    }
    if (refresh) await refreshTimeline();
  }

  /// Clears a one-off reminder whose time has passed, without touching the
  /// notification it left in the shade: that one stays until it is tapped,
  /// dismissed, answered with **Done**, or its note is opened (2.3.0). The
  /// old path went through [setDueAt], whose cancel also took the
  /// notification away — on every trip out of the app.
  Future<void> retireDue(String id) async {
    await _afterNudgeWrite(worker.setDueAt(id, null));
    await reminders.withdraw(id);
  }
}
