part of '../timeline_screen.dart';

/// Capturing from the timeline: what the capture sheet hands over — a
/// recording to keep, a link to read, a photo or a file to fetch.
extension _TimelineCapture on TimelineScreenState {
  /// Says why a shared file was not kept.
  ///
  /// Names the file and its size next to the limit. "Too large" on its own
  /// invites the reader to think the app is broken; the numbers make it a
  /// rule they can work with, and the first sentence says plainly what kind
  /// of app is refusing.
  void _sayTooLarge(RejectedShare rejection) {
    if (!mounted) return;
    nexShowAttachmentTooLarge(context, rejection);
  }

  /// Offers the thread a just-captured note clearly continues (W5.3).
  ///
  /// After the save, never before it; one quiet capsule that goes away on its
  /// own; nothing happens without a tap on it. Most captures continue
  /// nothing, and for them this says nothing at all.
  Future<void> _offerThread(String noteId) async {
    if (!widget.preferences.threadSuggestions) return;
    if (!_threadOffered.add(noteId)) return;
    final suggestion = await widget.services.suggestThread(noteId);
    if (suggestion == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final banner = NexBannerHost.of(context);
    if (banner == null) return;
    final thread = suggestion.thread;
    final name = thread?.name ?? suggestion.name!;
    banner.show(
      message: thread != null
          ? l10n.threadSuggestJoin(name)
          : l10n.threadSuggestStart(name),
      actionLabel: thread != null
          ? l10n.threadSuggestAdd
          : l10n.threadSuggestStartAction,
      haptics: false,
      onAction: () => unawaited(() async {
        if (thread != null) {
          await widget.services.addToThread(thread.id, noteId);
        } else {
          await widget.services.createThread(
            name,
            noteIds: [suggestion.withNoteId!, noteId],
          );
        }
        banner.show(message: l10n.threadAdded(name));
      }()),
    );
  }

  /// Media from the system picker, or a photo from Nex's own camera panel. The
  /// phone's camera app is the fallback when the panel cannot open a camera.
  ///
  /// The picker shows photos and videos together, several at once, the way a
  /// chat app does. Only what the files themselves say they are is kept: a PDF
  /// or a ZIP that an older Android document picker offered for a media request
  /// is refused with a message, never recorded as a photo. The separate File
  /// action remains the way in for everything else.
  ///
  /// From the library, the first kept item becomes the note, through the same
  /// preview as ever, and the rest go on it as attachments — one note for
  /// "these belong together", not one each.
  Future<List<CapturedMedia>> _pickMedia(ImageSource source) async {
    if (source == ImageSource.camera) {
      // The camera takes either: a tap is a photo, a hold is a video. What
      // comes back says which, and the kind travels with it — guessing from
      // the file's name is what once put a recording on the timeline as a
      // picture with no player.
      final shot = await nexTakeShot(context, video: true);
      if (shot == null) return const [];
      return [
        CapturedMedia(
          path: shot.file.path,
          name: p.basename(shot.file.path),
          mimeType: shot.file.mimeType,
          kind: shot.isVideo
              ? CapturedMediaKind.video
              : CapturedMediaKind.image,
        ),
      ];
    }
    final chosen = await nexPickMedia(
      context,
      picker: widget.services.mediaPicker,
    );
    return chosen.media;
  }

  /// The draft keys an interrupted photo editing session leaves behind,
  /// cleared as one set wherever the session ends.
  static const _photoDraftKeys = [
    'photo-new',
    'photo-new-crop',
    'photo-new-annotation',
  ];

  Future<void> capturePhoto(ImageSource source) async {
    try {
      // Inside the try: this is the call that throws when the OS refuses the
      // camera or the photo library, which is the single most likely failure
      // and the one the old handler could not have caught.
      final recovered = await widget.preferences.editorDrafts?.readImageAsync(
        'photo-new',
      );
      final all = recovered == null
          ? await _pickMedia(source)
          : <CapturedMedia>[];
      final picked = all.firstOrNull;
      final more = all.skip(1).toList();
      if (recovered == null && picked == null) return;
      final video = picked?.isVideo ?? false;
      // A file about to be kept whole is measured before it is copied: a big
      // video from the gallery or from the camera is refused for the cost of
      // a stat, not after a 500 MiB write.
      for (final item in all) {
        final bytes = await File(item.path).length();
        final limit =
            widget.osCapture?.maxAttachmentBytes ??
            OsCaptureBridge.defaultMaxAttachmentBytes;
        if (bytes > limit) {
          if (mounted) {
            nexShowAttachmentTooLarge(
              context,
              RejectedShare(filename: item.name, bytes: bytes, limit: limit),
            );
          }
          return;
        }
      }
      final editing =
          !video &&
          (widget.preferences.editPhotoBeforeCapture || recovered != null);
      // The original bytes are read only when they are about to be edited:
      // the straight path below copies the picker's own file and hashes it
      // from the disk, so an unedited photo never crosses the heap at all.
      final Uint8List? original = editing
          ? recovered ?? await File(picked!.path).readAsBytes()
          : null;
      final Note note;
      if (editing && original != null) {
        if (widget.preferences.editorDrafts != null) {
          unawaited(
            widget.preferences.editorDrafts!.writeImage('photo-new', original),
          );
        }
        if (!mounted) return;
        // An interrupted editing session still gets its recovery screen.
        final cropped = await Navigator.of(context).push<Uint8List>(
          NexPageRoute(
            builder: (_) => PhotoPreviewScreen(
              image: original,
              drafts: widget.preferences.editorDrafts,
            ),
          ),
        );
        if (cropped == null) {
          for (final key in _photoDraftKeys) {
            widget.preferences.editorDrafts?.clear(key);
          }
          return;
        }
        final isPng =
            cropped.length >= 8 &&
            cropped[0] == 0x89 &&
            cropped[1] == 0x50 &&
            cropped[2] == 0x4E &&
            cropped[3] == 0x47;
        final dest = p.join(
          widget.services.mediaDir,
          'photo-${DateTime.now().microsecondsSinceEpoch}'
          '${identical(cropped, original) ? (isPng ? '.png' : (picked == null ? '.jpg' : p.extension(picked.path))) : photoExtension(cropped)}',
        );
        final (_, hash) = await (
          File(dest).writeAsBytes(cropped, flush: true),
          compute(sha256OfBytes, cropped),
        ).wait;
        note = await widget.services.capturePhoto(
          mediaUri: dest,
          mediaHash: hash,
        );
      } else {
        // Straight from the picker to the library: the bytes need no
        // transformation, so they are copied file-to-file and hashed from
        // the file (PERF-07) — a photo used to make three full passes over
        // the heap on this path (read, write, isolate copy to hash) for
        // every picture the library simply keeps as it came.
        final pickedPath = picked!.path;
        final pickedExtension = p.extension(pickedPath);
        final dest = p.join(
          widget.services.mediaDir,
          '${video ? 'video' : 'photo'}-${newUuidV7()}'
          '${pickedExtension.isNotEmpty
              ? pickedExtension
              : video
              ? ''
              : '.jpg'}',
        );
        await File(pickedPath).copy(dest);
        final hash = await compute(sha256OfFile, dest);
        if (hash == null) {
          throw StateError('the media copy could not be read back');
        }
        note = video
            ? await widget.services.captureFile(
                mediaUri: dest,
                mediaHash: hash,
                originalFilename: picked.name,
                mimeType: picked.mimeType ?? 'video/mp4',
              )
            : await widget.services.capturePhoto(
                mediaUri: dest,
                mediaHash: hash,
              );
      }
      for (final key in _photoDraftKeys) {
        widget.preferences.editorDrafts?.clear(key);
      }
      for (final extra in more) {
        final extraVideo = extra.isVideo;
        // Copied and hashed from the file, never read whole into memory: a
        // multi-photo pick can be a dozen pictures, and each used to make
        // two full copies of itself on this loop (read into the heap, then
        // an isolate copy to hash).
        await widget.services.attachFile(
          note.id,
          extra.path,
          kind: extraVideo ? AttachmentKind.file : AttachmentKind.photo,
          name: extraVideo ? extra.name : null,
          mimeType: extra.mimeType,
          // The one refresh below the loop covers the whole batch.
          refresh: false,
        );
      }
      landedId = note.id;
      NexMetrics.shared.markCapture();
      widget.services.scheduleEnrichment(note.id);
      if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
      await _afterCaptureLanded(note.id);
    } catch (error) {
      // Not `catch (_)` with one sentence. Photo capture fails for at least
      // four unrelated reasons and three of them are things the user can do
      // something about — but only if the app says which one happened.
      unawaited(NexCrashLog.handled('capture.photo', error));
      if (mounted) _reportCaptureFailure(CaptureFailure.of(error), source);
    }
  }

  void _reportCaptureFailure(CaptureFailure failure, ImageSource source) {
    final l10n = AppLocalizations.of(context);
    nexShowBanner(
      context,
      kind: NexBannerKind.failed,
      haptics: widget.preferences.haptics,
      message: switch (failure) {
        CaptureFailure.permission => l10n.captureFailedPermission,
        CaptureFailure.storage => l10n.captureFailedStorage,
        CaptureFailure.unreadable => l10n.captureFailedUnreadable,
        CaptureFailure.unknown => l10n.captureFailed,
      },
      actionLabel: failure == CaptureFailure.permission
          ? l10n.openSettings
          : l10n.retry,
      onAction: () => unawaited(
        failure == CaptureFailure.permission
            ? openCaptureSettings()
            : capturePhoto(source),
      ),
    );
  }

  /// Saves a finished recording as a note.
  ///
  /// The person has already tapped Keep and the sheet is gone, so a failure
  /// here has to be said out loud (DATA-05): it used to escape as an
  /// unhandled error, nothing appeared on the timeline, and the recording was
  /// swept away an hour later as an orphan. The file stays where it is, and
  /// Retry saves the same recording again.
  Future<void> _keepVoice(String recorded, int durationMs) async {
    try {
      // Hashed from the file, off the UI isolate (PERF-07): the memo used
      // to be read whole into the heap and then copied into a second isolate
      // to hash — twice the recording's size at the moment of saving, for a
      // file that was already safely on disk.
      final mediaHash = await compute(sha256OfFile, recorded);
      if (mediaHash == null) {
        throw StateError('the recording could not be read back');
      }
      final note = await widget.services.captureVoice(
        mediaUri: recorded,
        mediaHash: mediaHash,
        durationMs: durationMs,
      );
      landedId = note.id;
      NexMetrics.shared.markCapture();
      widget.services.scheduleEnrichment(note.id);
      if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
      await _afterCaptureLanded(note.id);
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.recording', error));
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      nexShowBanner(
        context,
        kind: NexBannerKind.failed,
        haptics: widget.preferences.haptics,
        // The permission message is about the camera and photos; the
        // microphone was already granted by the time a recording exists.
        message: switch (CaptureFailure.of(error)) {
          CaptureFailure.storage => l10n.captureFailedStorage,
          CaptureFailure.unreadable => l10n.captureFailedUnreadable,
          CaptureFailure.permission ||
          CaptureFailure.unknown => l10n.captureFailed,
        },
        actionLabel: l10n.retry,
        onAction: () => unawaited(_keepVoice(recorded, durationMs)),
      );
    }
  }

  /// A file from the picker, saved through the same path a shared file
  /// takes. The picker's own failures are said by [nexPickAttachment]; a
  /// failure *storing* what was picked — a missing copy, a full disk, a
  /// hash that cannot be read back — used to escape as an unhandled error:
  /// nothing on screen, no retry, and the metrics counting a capture that
  /// never happened.
  Future<void> captureFile() async {
    try {
      final picked = await nexPickAttachment(context);
      if (picked == null) return;
      final saved = await widget.osCapture?.handle({
        'type': 'shared_file',
        'path': picked.path,
        'filename': picked.filename,
        'mimeType': picked.mimeType,
      });
      // Refused (too large) or nothing behind the bridge: not a capture.
      if (saved != true) return;
      final capturedId = widget.osCapture?.lastCapturedNoteId;
      if (capturedId != null) landedId = capturedId;
      NexMetrics.shared.markCapture();
      if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
      if (capturedId != null) {
        await _afterCaptureLanded(capturedId, refreshed: true);
      }
    } catch (error) {
      unawaited(NexCrashLog.handled('capture.file', error));
      if (!mounted) return;
      _reportFileCaptureFailure(error);
    }
  }

  /// Says why a picked file was not kept, with the picker's own words for
  /// the causes a person can act on — the same shape photo capture has.
  void _reportFileCaptureFailure(Object error) {
    final l10n = AppLocalizations.of(context);
    final failure = CaptureFailure.of(error);
    nexShowBanner(
      context,
      kind: NexBannerKind.failed,
      haptics: widget.preferences.haptics,
      message: switch (failure) {
        CaptureFailure.permission => l10n.captureFailedPermission,
        CaptureFailure.storage => l10n.captureFailedStorage,
        CaptureFailure.unreadable => l10n.captureFailedUnreadable,
        CaptureFailure.unknown => l10n.captureFailed,
      },
      actionLabel: failure == CaptureFailure.permission
          ? l10n.openSettings
          : l10n.retry,
      onAction: () => unawaited(
        failure == CaptureFailure.permission
            ? openCaptureSettings()
            : captureFile(),
      ),
    );
  }

  /// Ensures a freshly captured note lands visibly on Home: unfolds a
  /// collapsed group that holds it, or offers to clear filters if an active
  /// filter hides it from the timeline.
  Future<void> _afterCaptureLanded(
    String noteId, {
    bool refreshed = false,
  }) async {
    if (!refreshed) await widget.services.refreshTimeline();
    // Allow the broadcast timeline stream microtask to reach TimelineModel
    // before checking _model.byId / _model.notes.
    await Future<void>.microtask(() {});
    if (!mounted) return;
    final note = _model.byId(noteId) ?? await widget.services.getById(noteId);
    if (!mounted ||
        note == null ||
        note.deletedAt != null ||
        note.isSetAside()) {
      return;
    }
    if (_model.filtering && !_model.notes.any((n) => n.id == noteId)) {
      final l10n = AppLocalizations.of(context);
      nexShowBanner(
        context,
        message: l10n.captureSavedHiddenByFilter,
        actionLabel: l10n.captureShowInTimeline,
        kind: NexBannerKind.done,
        haptics: false,
        onAction: () => unawaited(_revealCapturedNote(noteId)),
      );
      return;
    }
    await _unfoldGroupFor(note);
  }

  Future<void> _unfoldGroupFor(Note note) async {
    if (!mounted ||
        widget.preferences.timelineArrangement != NexTimelineArrangement.time) {
      return;
    }
    final key = NexTimelineDateGroups(
      widget.clock(),
      AppLocalizations.of(context),
      solar: widget.preferences.solarCalendar,
    ).bucketFor(note).$1;
    if (!_model.collapsedGroups.contains(key)) return;
    final folded = {..._model.collapsedGroups}..remove(key);
    await _foldAll(folded);
  }

  Future<void> _revealCapturedNote(String noteId) async {
    // The captured note is the destination: clear the filter to the top,
    // not back to wherever the reader happened to be before filtering.
    if (_model.filtering) _homeOffsetBeforeFilter = 0;
    await _model.clearFilters();
    if (!mounted) return;
    final note = _model.byId(noteId);
    if (note != null) await _unfoldGroupFor(note);
    if (!mounted) return;
    _rebuild(() => landedId = noteId);
  }
}
