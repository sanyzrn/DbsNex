part of '../timeline_screen.dart';

/// What can be done to notes and groups on the timeline, and the sponsor card.
extension _TimelineNoteActions on TimelineScreenState {
  /// The non-destructive half of ADR-022's fixed action pair.
  /// Swipe-to-tag (FR-2.6).
  ///
  /// Offers the tags that exist rather than a bare text field, so tagging is
  /// picking from what you already use — the common case by a wide margin.
  ///
  /// Every tag, not [_model.filterTags]: that list only holds tags with at least one
  /// note left on them, so tagging the first note after clearing a library
  /// (or after every tagged note happened to be deleted) offered nothing.
  Future<void> _addTagTo(Note note) async {
    final all = await widget.services.listTags();
    if (!mounted) return;
    final choices = await TagPickerSheet.show(
      context,
      tags: all,
      alreadyOn: note.tags.map((t) => t.id).toSet(),
    );
    if (choices == null || choices.isEmpty || !mounted) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
    // As many tags as were ticked, in one stay in the sheet: three tags used
    // to cost three rounds of open, pick, wait for the close animation.
    for (final choice in choices) {
      await widget.services.addTag(
        noteId: note.id,
        name: choice.tag?.name ?? choice.name!,
        color: choice.color,
      );
    }
    await widget.services.refreshTimeline();
    // A tag created here is new to the filter row too; without this it only
    // appeared after a restart.
    await _model.loadFilterTags();
  }

  /// The sponsor card, when there is one to show.
  ///
  /// Null on every path that means "nothing to show" — no file, an
  /// unparseable one, dates that have passed, or one this
  /// person has already dismissed. Absence is silent by design: there is no
  /// placeholder and no error, because a card that failed to arrive and a
  /// day with no campaign are the same thing to the reader.
  ///
  /// Held back while searching or filtering: those are moments when somebody
  /// is looking for one specific note, and a card in the way of the answer is
  /// the worst possible time to ask for attention.
  Widget? _sponsorCard() {
    if (_searching || _model.filtering) return null;
    final sponsor = _sponsor.visible(notes: _model.all?.length ?? 0);
    if (sponsor == null) return null;
    return SponsorCard(
      sponsor: sponsor,
      image: _sponsor.image,
      onOpen: () => unawaited(_openSponsor(sponsor)),
      onDismiss: _sponsor.dismissible
          ? () => unawaited(_dismissSponsor(sponsor))
          : null,
    );
  }

  Future<void> _openSponsor(NexSponsor sponsor) async {
    final url = sponsor.url;
    if (url == null) return;
    final uri = Uri.tryParse(url);
    // Only the two schemes a card has any business using. A file:// or
    // intent:// url in a document fetched from a server is not a link, it is
    // an attempt at something else.
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No browser, or one that refused. Nothing to say about it.
    }
  }

  void _restoreSponsorOnLaunch() {
    // Fire and forget, and deliberately not awaited anywhere: the card that
    // is already cached draws on this frame, and a fetch that never comes
    // back changes nothing on screen.
    // The picture from last time first, so a card fetched yesterday draws on
    // this frame instead of a second later; then the network, at most hourly.
    unawaited(
      _sponsor
          .restoreCachedImage()
          .then((_) {
            if (mounted) _rebuild(() {});
            return _sponsor.refresh();
          })
          .then((_) {
            if (mounted) {
              _armSponsorReturn();
              _rebuild(() {});
            }
          }),
    );
  }

  void _armSponsorReturn() {
    _sponsorReturn?.cancel();
    final until = _sponsor.dismissedUntil;
    if (until == null || !mounted) return;
    _sponsorReturn = Timer(until.difference(DateTime.now()), () {
      if (mounted) _rebuild(() {});
    });
  }

  Future<void> _dismissSponsor(NexSponsor sponsor) async {
    if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
    await _sponsor.dismiss(sponsor.id);
    _armSponsorReturn();
    if (mounted) _rebuild(() {});
  }

  /// Opens the assistant with one date run as its whole context.
  ///
  /// Same shape as asking about a single note, and for the same reason: the
  /// context is exactly what the question is about, so the answer is specific
  /// and the request is not carrying the rest of the library to get there.
  Future<void> _askAboutGroup(_NoteGroup group) async {
    await AiChatSheet.show(
      context,
      preferences: widget.preferences,
      services: widget.services,
      history: widget.preferences.chatHistory,
      scope: List.of(group.notes),
      scopeLabel: group.label,
    );
  }

  /// Deletes a whole date run, once, after asking.
  ///
  /// Confirmed rather than undone: a swipe deletes one note and an undo
  /// banner is the right weight for that, but a heading's menu can take a
  /// day's work away in one tap, and an undo that scrolls off screen is not
  /// a safety net for that much. The notes go to Trash either way, which the
  /// dialog says so nobody has to hope.
  Future<void> _deleteGroup(_NoteGroup group, AppLocalizations l10n) async {
    if (!group.complete || group.count == 0) return;
    final notes = List.of(group.notes);
    if (group.folders.isNotEmpty) {
      // One snapshot, confirmation and undo for the visible cards. Never
      // expand a folder into loose notes behind the user's back.
      final receipt = await _deleteFolders(
        context,
        widget.services,
        group.folders.values.toList(),
        loose: [for (final note in notes) note.id],
      );
      if (mounted && receipt != null) _folderUndo(receipt);
      return;
    }
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(group.label),
        content: NexDialogBody(child: Text(l10n.groupDeleteBody(notes.length))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.mediumImpact());
    // One write per note and one local patch, rather than one full timeline
    // read per note: deleting a day's run used to read and rebuild the same
    // window once for each note in it.
    for (final note in notes) {
      await widget.services.deleteNote(note.id, refresh: false);
    }
    if (!mounted) return;
    _deleteDust.play({for (final note in notes) note.id});
    _gridMotion.arm(notes.map((note) => note.id), restoring: false);
    _model.removeNotes([for (final note in notes) note.id]);
    unawaited(_model.loadFilterTags());
    nexShowBanner(
      context,
      message: l10n.groupDeleted(notes.length),
      // The confirming tap above is this delete's one buzz; the banner it
      // produced used to add a second.
      haptics: false,
    );
    unawaited(widget.services.refreshTimeline());
  }

  /// Runs whichever action an edge was bound to.
  ///
  /// Every one of these already existed behind the note detail sheet; a swipe
  /// is a second way to reach it, not a second implementation of it — which is
  /// why the reminder picker and the share path are shared functions rather
  /// than copies.
  /// The hold menu for [note]: the actions chosen in Settings, less any
  /// this particular note cannot do — no Open file on a text note, no
  /// Translate with nothing to translate or no provider to ask.
  /// Copy from the hold menu: [nexCopyTextOf], so a text or Markdown file
  /// copies its words rather than its name — and [nexCopy], so the receipt
  /// is the same one every copy in the app gives.
  Future<void> _copyNote(Note note) async {
    final text = await nexCopyTextOf(note);
    if (text != null && mounted) await nexCopy(context, text);
  }

  List<NoteMenuEntry> _holdEntries(
    Note note,
    BuildContext menuContext,
    double width, {
    String? folderId,
    VoidCallback? select,
  }) {
    final prefs = widget.preferences;
    final l10n = AppLocalizations.of(context);
    final words = note.copyText ?? '';
    final expanded = prefs.isNoteExpanded(note.id);
    bool canExpand() {
      final desktop = NexDesktopScope.isDesktop(context);
      if (prefs.timelineGrid) return false;
      if (!desktop && NexCardDensity.of(context) == NexCardDensity.readable) {
        if (_wideTileOnly(note)) return false;
        if (!expanded && note.type == NoteType.checklist) {
          return note.checklistItems
              .where((item) => item.text.trim().isNotEmpty)
              .skip(NexNoteGridCard.listChecklistRows)
              .isNotEmpty;
        }
      }
      return expanded ||
          nexNoteCanExpand(
            menuContext,
            note,
            cardWidth: width,
            strings: nexCardStrings(
              menuContext,
              solarCalendar: widget.preferences.solarCalendar,
            ),
            timelinePreview: !desktop,
          );
    }

    NoteMenuEntry? entry(NexHoldAction action) => switch (action) {
      NexHoldAction.select => NoteMenuEntry(
        action,
        select ?? () => _toggleSelected(note),
      ),
      NexHoldAction.pin
          when folderId != null ||
              widget.services.homeFolders.owner.containsKey(note.id) =>
        null,
      NexHoldAction.pin => NoteMenuEntry(
        action,
        () => unawaited(_runSwipe(NexSwipeAction.pin, note)),
        label: note.pinnedAt != null ? l10n.unpin : null,
        icon: note.pinnedAt != null ? Icons.push_pin : null,
      ),
      NexHoldAction.copy =>
        words.isEmpty
            ? null
            : NoteMenuEntry(action, () => unawaited(_copyNote(note))),
      NexHoldAction.edit => NoteMenuEntry(
        action,
        () => unawaited(_openNote(note, folderId: folderId, edit: true)),
      ),
      NexHoldAction.remind => NoteMenuEntry(
        action,
        () => unawaited(_runSwipe(NexSwipeAction.remind, note)),
        subtitle: note.dueAt == null
            ? null
            : nexDueCardDescription(menuContext, note.dueAt!, note.dueRepeat),
        icon: note.dueAt == null ? null : Icons.notifications_active,
      ),
      NexHoldAction.share =>
        !nexCanShare
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(_runSwipe(NexSwipeAction.share, note)),
              ),
      NexHoldAction.addTag => NoteMenuEntry(
        action,
        () => unawaited(_addTagTo(note)),
      ),
      NexHoldAction.expand =>
        !canExpand()
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(prefs.setNoteExpanded(note.id, !expanded)),
                label: expanded ? l10n.collapseCard : null,
                icon: expanded ? Icons.unfold_less : null,
              ),
      NexHoldAction.open => NoteMenuEntry(
        action,
        () => unawaited(_openNote(note, folderId: folderId)),
      ),
      NexHoldAction.openFile =>
        note.mediaUri == null
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(
                  nexOpenFile(note.mediaUri!, mimeType: note.mimeType),
                ),
              ),
      NexHoldAction.openLink =>
        note.linkUrl == null
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(
                  launchUrl(
                    Uri.parse(note.linkUrl!),
                    mode: LaunchMode.externalApplication,
                  ).catchError((_) => false),
                ),
              ),
      NexHoldAction.convert =>
        note.type == NoteType.text ||
                (note.type == NoteType.file &&
                    NexTextImport.canConvert(
                      note.originalFilename ?? note.mediaUri,
                      mimeType: note.mimeType,
                    ))
            ? NoteMenuEntry(
                action,
                () =>
                    unawaited(_openNote(note, folderId: folderId, run: action)),
              )
            : null,
      NexHoldAction.describeImage =>
        note.isImageMedia && widget.services.imageReadingAvailable
            ? NoteMenuEntry(
                action,
                () =>
                    unawaited(_openNote(note, folderId: folderId, run: action)),
              )
            : null,
      NexHoldAction.transcribeAudio =>
        note.isAudioMedia && widget.services.audioTranscriptionAvailable
            ? NoteMenuEntry(
                action,
                () =>
                    unawaited(_openNote(note, folderId: folderId, run: action)),
              )
            : null,
      NexHoldAction.ask =>
        !AiChatSheet.availableFor(prefs)
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(_runSwipe(NexSwipeAction.ask, note)),
              ),
      NexHoldAction.translate =>
        note.isImageMedia ||
                !TranslateSheet.availableFor(prefs) ||
                (note.aiSourceText ?? '').trim().isEmpty
            ? null
            : NoteMenuEntry(
                action,
                () =>
                    unawaited(_openNote(note, folderId: folderId, run: action)),
              ),
      NexHoldAction.summarize =>
        !prefs.effectiveAiCapabilities.summarization ||
                !aiTextAvailableWith(prefs.aiProvider) ||
                (note.aiSourceText?.length ?? 0) <= 80
            ? null
            : NoteMenuEntry(
                action,
                () =>
                    unawaited(_openNote(note, folderId: folderId, run: action)),
              ),
      NexHoldAction.folder =>
        NexDesktopScope.isDesktop(menuContext)
            ? null
            : NoteMenuEntry(
                action,
                () => unawaited(
                  folderId == null
                      ? chooseHomeFolder(context, widget.services, [note.id])
                      : removeFromHomeFolder(
                          context,
                          widget.services,
                          folderId,
                          [note.id],
                        ),
                ),
                submenu: folderId == null
                    ? homeFolderSubmenu(context, widget.services, note.id)
                    : null,
                label: folderId == null ? null : folderRemoveLabel(context),
                icon: folderId == null ? null : Icons.drive_file_move_outline,
              ),
      NexHoldAction.thread => NoteMenuEntry(
        action,
        () => unawaited(
          showThreadPicker(context, services: widget.services, noteId: note.id),
        ),
      ),
      NexHoldAction.setAside => NoteMenuEntry(
        action,
        () => unawaited(_setAside([note])),
      ),
      NexHoldAction.caption || NexHoldAction.details => NoteMenuEntry(
        action,
        () => unawaited(_openNote(note, folderId: folderId, run: action)),
      ),
      NexHoldAction.cover => NoteMenuEntry(
        action,
        () => unawaited(_editCardCover(note)),
      ),
      NexHoldAction.delete => NoteMenuEntry(
        action,
        () => unawaited(deleteWithUndo(note)),
        afterCardPaint:
            !NexDesktopScope.isDesktop(menuContext) &&
            !MediaQuery.disableAnimationsOf(menuContext) &&
            !_searching &&
            !widget.locked,
      ),
    };
    return [
      entry(NexHoldAction.select)!,
      for (final action in prefs.holdMenuActions) ?entry(action),
    ];
  }

  Future<void> _editCardCover(Note note) async {
    final result = await showNoteCardCover(context, note.cardCover);
    if (!mounted || result == null) return;
    try {
      await widget.services.setNoteCardCover(note.id, result.cover);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).noteCardCoverFailed,
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  /// Puts [notes] to one side — off the home screen, still in the library.
  Future<void> _setAside(List<Note> notes) => nexSetAsideNotes(
    context: context,
    services: widget.services,
    notes: notes,
    haptics: widget.preferences.haptics,
  );

  /// Brings back the notes whose set-aside time has come, and says so.
  ///
  /// The timeline already stops hiding them the moment their time passes, so
  /// this is not what makes them appear — it is what tells the person they
  /// did, once, instead of leaving a note to turn up unannounced somewhere in
  /// the list.
  Future<void> _releaseSetAside() async {
    final back = await widget.services.releaseDueSetAside();
    if (back.isEmpty || !mounted) return;
    await widget.services.refreshTimeline();
    if (!mounted) return;
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).setAsideBackBanner(back.length),
      haptics: widget.preferences.haptics,
    );
  }

  Future<void> _countSetAside() async {
    final count = await widget.services.setAsideCount();
    if (mounted && count != _setAsideTotal) {
      _rebuild(() => _setAsideTotal = count);
    }
  }

  /// The Set aside page, reached from an empty home screen. Whatever was
  /// brought back there is on the timeline when this returns.
  Future<void> _openSetAside() async {
    await Navigator.push(
      context,
      NexPageRoute<void>(
        builder: (_) => SetAsideScreen(
          services: widget.services,
          preferences: widget.preferences,
        ),
      ),
    );
    await widget.services.refreshTimeline();
    if (mounted) await _countSetAside();
  }

  Future<void> _runSwipe(NexSwipeAction action, Note note) async {
    final l10n = AppLocalizations.of(context);
    switch (action) {
      case NexSwipeAction.delete:
        await deleteWithUndo(note);
      case NexSwipeAction.addTag:
        await _addTagTo(note);
      case NexSwipeAction.pin:
        if (widget.services.homeFolders.owner.containsKey(note.id)) return;
        // The same swipe toggles the pin on or off.
        if (note.pinnedAt == null) {
          final pinned = await widget.services.pinNote(note.id);
          if (mounted) {
            if (pinned) {
              // The card has left the finger's neighbourhood for the pinned
              // section above; the banner says what became of it, and its
              // action is the trip there. The swipe's own tick is the whole
              // haptic receipt — the banner does not add a second one.
              nexShowBanner(
                context,
                message: l10n.notePinned,
                actionLabel: l10n.showPinned,
                onAction: () => unawaited(_scrollToPinned()),
                haptics: false,
              );
            } else {
              // The limit is not a refusal so much as a fork: see the five,
              // lift one, pin again. The banner's action is the trip that
              // used to cost the four taps of doing it by hand.
              nexShowBanner(
                context,
                message: l10n.pinLimitReached,
                actionLabel: l10n.showPinned,
                onAction: () => unawaited(_scrollToPinned()),
                haptics: false,
              );
            }
          }
        } else {
          await widget.services.unpinNote(note.id);
        }
        await widget.services.refreshTimeline();
      case NexSwipeAction.remind:
        await nexPickReminder(
          context: context,
          services: widget.services,
          note: note,
        );
        await widget.services.refreshTimeline();
      case NexSwipeAction.share:
        final attachments = note.attachmentCount > 0
            ? await widget.services.attachmentsFor(note.id)
            : const <NoteAttachment>[];
        if (!await nexShareNote(note, attachments: attachments) && mounted) {
          nexShowBanner(context, message: l10n.nothingToCopy);
        }
      case NexSwipeAction.ask:
        if (!mounted) return;
        // Same guard the detail sheet uses: a button that can only answer
        // "unavailable" is worse than no button, and an edge bound to this
        // with no provider configured is exactly that.
        if (!AiChatSheet.availableFor(widget.preferences)) {
          nexShowBanner(context, message: l10n.chatUnavailable);
          return;
        }
        await AiChatSheet.show(
          context,
          preferences: widget.preferences,
          services: widget.services,
          history: widget.preferences.chatHistory,
          focus: note,
        );
    }
  }

  /// The pin banners' "Show pinned" trip: up to the top of the list, where
  /// the pinned cards sit. The same scroll the search reveal takes, never a
  /// jump that would read as the list teleporting.
  Future<void> _scrollToPinned() async {
    if (!mounted) return;
    if (_model.collapsedGroups.contains('pinned')) {
      await _toggleGroup('pinned');
      if (!mounted) return;
    }
    if (!_scroll.hasClients || _scroll.offset == 0) return;
    final duration = NexMotion.of(context, NexMotion.standard);
    if (duration == Duration.zero) {
      _scroll.jumpTo(0);
      return;
    }
    await _scroll.animateTo(0, duration: duration, curve: NexMotion.curve);
  }

  /// A tap on a card, which means two different things depending on what the
  /// list already looked like.
  ///
  /// With a card swiped open, a tap anywhere — on the open card itself, or on
  /// any other one — used to both close it *and* open whatever was tapped,
  /// since the outer tap-to-close and the card's own tap handler both fired
  /// off the same touch. The first tap while something is open now only
  /// closes it; opening a note takes its own, second tap.
  void _tapNote(Note note) {
    if (_measuringSmoothness || _claimedByOverlay()) return;
    if (_selecting) return _toggleSelected(note);
    // Looked at: the bell stops, and its notification leaves the shade.
    unawaited(widget.services.answerRinging(note.id));
    unawaited(_openNote(note));
  }

  /// A tap on a card's icon: picks the note, or puts it back, whether or
  /// not anything was being picked — a mail list's avatar (2.6.27).
  void _pickNote(Note note) {
    if (_claimedByOverlay()) return;
    _toggleSelected(note);
  }

  /// One note by id, the way a card tap opens it.
  ///
  /// A Timeline widget row *is* a card, so tapping it lands on the same
  /// sheet. The lookup is the only thing the ordinary path does not need: a
  /// row that cold-started the app is asking for a note this screen has not
  /// loaded yet. When it is already here this is exactly a card tap, undo
  /// toast and all; when it is not, the sheet loads the note by id itself
  /// and the only thing missing is the undo a delete would have offered —
  /// which is honest, since there is nothing on this screen to undo it back
  /// into.
  Future<void> _openNoteById(String noteId) async {
    final known = _model.byId(noteId);
    if (known != null) return _openNote(known);
    final opened = await _showTimelineNote(noteId);
    // The 220ms the sheet spends leaving are the screen's own; the row read
    // and the timeline refresh its answer can trigger used to land inside
    // them and rebuild rows behind the falling sheet.
    await opened.closed;
    if (!mounted) return;
    // Opened and closed after a "remove when done" reminder rang (2.8.4).
    if (await widget.services.clearAnswered(noteId)) return;
    await widget.services.refreshTimeline();
  }

  /// The sheet may edit note metadata without emitting a timeline event.
  /// Compare its one fresh row with what the list already displays; avoid
  /// loading and repainting the entire timeline on a read-only dismissal.
  bool _matchesTimelineNote(Note old, Note fresh) {
    if (old.id != fresh.id ||
        old.type != fresh.type ||
        old.content != fresh.content ||
        old.mediaUri != fresh.mediaUri ||
        old.mediaHash != fresh.mediaHash ||
        old.durationMs != fresh.durationMs ||
        old.transcriptText != fresh.transcriptText ||
        old.ocrText != fresh.ocrText ||
        old.summaryText != fresh.summaryText ||
        old.caption != fresh.caption ||
        old.title != fresh.title ||
        old.linkExcerpt != fresh.linkExcerpt ||
        old.mimeType != fresh.mimeType ||
        old.updatedAt != fresh.updatedAt ||
        old.deletedAt != fresh.deletedAt ||
        old.rev != fresh.rev ||
        old.syncState != fresh.syncState ||
        old.pinnedAt != fresh.pinnedAt ||
        old.emoji != fresh.emoji ||
        old.cardCover != fresh.cardCover ||
        old.setAsideAt != fresh.setAsideAt ||
        old.setAsideUntil != fresh.setAsideUntil ||
        old.dueAt != fresh.dueAt ||
        old.dueRepeat != fresh.dueRepeat ||
        old.sortOrder != fresh.sortOrder ||
        old.attachmentCount != fresh.attachmentCount ||
        old.tags.length != fresh.tags.length) {
      return false;
    }
    for (var i = 0; i < old.tags.length; i++) {
      final before = old.tags[i];
      final after = fresh.tags[i];
      if (before.id != after.id ||
          before.name != after.name ||
          before.color != after.color) {
        return false;
      }
    }
    return true;
  }

  Future<void> _openNote(
    Note note, {
    bool edit = false,
    NexHoldAction? run,
    String? folderId,
  }) async {
    final (result: result, :closed) = await _showTimelineNote(
      note.id,
      note: note,
      folderId: folderId,
      edit: edit,
      run: run,
    );
    if (!mounted) return;
    if (result == DetailResult.deleted) {
      await deleteWithUndo(note);
      if (mounted && _searching) await _search.run();
      return;
    }
    // Let the sheet finish leaving before reading the row back: the read
    // and the timeline refresh it may decide on used to fire the moment the
    // pop started, and a rebuild landing behind the sheet mid-fall is a
    // dropped frame in exactly the frames people watch.
    await closed;
    if (!mounted) return;
    // Read the row once: answers both the "remove when done" reminder check
    // and whether a metadata-only edit inside the sheet requires refreshing
    // the timeline.
    final latest = await widget.services.getById(note.id);
    if (!mounted) return;
    // Opened and closed after a "remove when done" reminder rang: it is
    // answered, and the note goes to Recently deleted with an Undo (2.8.4).
    if (latest != null &&
        latest.dueClears &&
        latest.dueAt != null &&
        await widget.services.clearAnswered(note.id, note: latest)) {
      if (mounted && _searching) await _search.run();
      return;
    }
    final shown = _model.byId(note.id) ?? note;
    if (latest != null && _matchesTimelineNote(shown, latest)) return;
    await widget.services.refreshTimeline();
    // TimelineModel refreshes tag usage from the timeline stream itself.
    if (mounted && _searching) await _search.run();
  }

  /// What [_showTimelineNote] hands back: the sheet's answer, and the future
  /// that ends when its exit animation has finished leaving the screen.
  Future<({DetailResult? result, Future<Object?>? closed})> _showTimelineNote(
    String id, {
    Note? note,
    bool edit = false,
    NexHoldAction? run,
    String? folderId,
  }) async {
    // The modal route changes the sheet offset every frame. Keep the
    // contents in their own layer through the rise, drag and reversal.
    final details = RepaintBoundary(
      key: const ValueKey('note-detail-paint'),
      child: NoteDetailSheet(
        folderId: folderId,
        editOnOpen: edit,
        runOnOpen: run,
        services: widget.services,
        preferences: widget.preferences,
        noteId: id,
        initialNote: note,
      ),
    );
    Future<Object?>? closed;
    final prefs = widget.preferences;
    final result = await nexShowNoteDepthSheet<DetailResult>(
      context: context,
      source: folderId == null ? _noteDepth.currentState : _folderDepth,
      localScrim: folderId != null,
      customAccent:
          prefs.accentSeed != null || prefs.effectiveThemePreset != 'classic',
      onRoute: (route) {
        closed ??= route.completed;
        if (folderId != null) _followNestedFolderScrim(route);
      },
      builder: (_) => details,
    );
    // Let the sheet clear the card before the accent starts to fade in.
    unawaited(
      _markAfterSheetCloses(result == DetailResult.deleted ? null : id, closed),
    );
    return (result: result, closed: closed);
  }

  Future<void> _markAfterSheetCloses(
    String? id,
    Future<Object?>? closed,
  ) async {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == AppLifecycleState.hidden ||
        lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.detached) {
      return;
    }
    final epoch = _lastViewed.backgroundEpoch;
    await closed;
    // A closing animation from before the app went to the background must
    // not bring back the outline after the user returns.
    if (mounted && epoch == _lastViewed.backgroundEpoch) {
      _lastViewed.mark(id);
    }
  }
}
