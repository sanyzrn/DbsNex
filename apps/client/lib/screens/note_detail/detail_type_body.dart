part of '../note_detail_sheet.dart';

/// What the sheet shows for the note's own type — the list, the link, the
/// text, the player, the picture or the file — and, for anything but text,
/// its caption. Split out of the sheet's build (REL-10).
extension _DetailTypeBody on _NoteDetailSheetState {
  /// Whether a photo note's own file can really be drawn as a picture.
  ///
  /// A build before 2.8.22 could store a PDF or a video as a photo when the
  /// Android picker handed back a document. Its sheet used to draw a blank
  /// 220-pixel frame; now that note falls through to the file body below,
  /// which shows the PDF reader or the video player the file actually needs.
  ///
  /// An unknown kind — an old photo copy with no extension and no MIME type —
  /// is still given to the image decoder: refusing to draw it would lose more
  /// real photos than it saves.
  bool _showsOwnPhoto(Note note) {
    final path = note.mediaUri;
    if (path == null || !File(path).existsSync()) return false;
    final kind = NexFileKinds.of(path: path, mimeType: note.mimeType);
    return kind == NexFileKind.image || kind == NexFileKind.other;
  }

  List<Widget> _typeBody(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool showCaption,
  }) => [
    if (note.type == NoteType.checklist)
      // The one place a checklist is interactive. On the card it
      // is a picture of a list; here it is the list.
      _ChecklistBody(
        items: note.checklistItems,
        onToggle: (index) => unawaited(_toggleItem(index)),
      )
    else if (note.type == NoteType.link)
      _LinkBody(
        note: note,
        store: widget.services.articles,
        onOpen: _openLink,
        onRead: _readLink,
      )
    else if (note.type == NoteType.text)
      FoldedNote(
        text: note.content ?? '',
        onTapLink: _openHref,
        onHoldLink: (href, at) => unawaited(_showLinkMenu(context, href, at)),
        onCopyCode: (code) => unawaited(_copyCodeSpan(context, code)),
      )
    else if (note.type == NoteType.voice) ...[
      const SizedBox(height: NexSpacing.sm),
      // There with the rest of the note, not a moment after it: the player
      // fills in while the card already stands.
      NexVoicePlayer(
        path: note.mediaUri,
        steady: _steady,
        length: Duration(milliseconds: note.durationMs ?? 0),
      ),
      const SizedBox(height: NexSpacing.xs),
      if (_playerFailed)
        Text(
          l10n.mediaUnavailable,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.error),
        )
      else if (note.transcriptText == null &&
          !note.isSetAside() &&
          widget.services.audioTranscriptionAvailable)
        Text(
          l10n.voiceSearchHint,
          style: Theme.of(context).textTheme.bodySmall,
        ),
    ] else if (note.type == NoteType.photo && _showsOwnPhoto(note)) ...[
      GestureDetector(
        onTap: () => unawaited(_openGallery(note, at: note.mediaUri!)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(NexRadius.md),
          child: Image.file(
            File(note.mediaUri!),
            semanticLabel: l10n.photo,
            fit: BoxFit.contain,
            height: 220,
            width: double.infinity,
            cacheWidth: _imageCacheWidth(context),
            // A file that is there but will not decode says so, rather
            // than leaving the 220 pixels blank.
            errorBuilder: (_, _, _) => SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  l10n.mediaUnavailable,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: NexSpacing.sm),
      Text(l10n.tapToExpand, style: Theme.of(context).textTheme.bodySmall),
    ] else if (note.type == NoteType.photo &&
        (note.mediaUri == null || !File(note.mediaUri!).existsSync())) ...[
      Text(l10n.mediaUnavailable, style: Theme.of(context).textTheme.bodyLarge),
    ] else ...[
      // File — same sheet, ADR-008 display fields. Tapping the row
      // hands it to the OS, so the note behaves like the same file
      // does in a file manager.
      InkWell(
        onTap: _openExternally,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: NexSpacing.sm,
            horizontal: NexSpacing.xs,
          ),
          child: Row(
            children: [
              Icon(
                Icons.insert_drive_file_outlined,
                color: Theme.of(context).colorScheme.secondary,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      note.content?.trim().isNotEmpty == true
                          ? note.content!
                          : (note.mediaUri != null
                                ? p.basename(note.mediaUri!)
                                : l10n.file),
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    if (note.mediaUri != null &&
                        File(note.mediaUri!).existsSync())
                      Text(
                        [
                          nexDigits(
                            nexFormatBytes(File(note.mediaUri!).lengthSync()),
                            persian:
                                Localizations.localeOf(context).languageCode ==
                                'fa',
                          ),
                          if (note.mimeType != null) note.mimeType!,
                        ].join(' · '),
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.revealInFolder,
                onPressed: _copyPath,
                icon: const Icon(Icons.folder_outlined, size: 18),
                color: Theme.of(context).colorScheme.secondary,
              ),
              Icon(
                Icons.open_in_new,
                size: 18,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ],
          ),
        ),
      ),
      // A file shown rather than merely listed. The note
      // itself only ever held the filename — the content is in
      // a file on disk — so this is the one place in the app
      // that reads a note's media back.
      if (note.mediaUri != null)
        _FileBody(
          path: note.mediaUri!,
          kind: note.type == NoteType.video
              ? NexFileKind.video
              : NexFileKinds.of(path: note.mediaUri, mimeType: note.mimeType),
          mimeType: note.mimeType,
          player: _steady,
          onOpen: _openExternally,
        ),
    ],
    if (showCaption) ...[
      const SizedBox(height: NexSpacing.md),
      Text(l10n.caption, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: NexSpacing.xs),
      if (note.caption != null && note.caption!.trim().isNotEmpty)
        // The caption editor offers the same bold, italic and
        // link actions as a text note's, so a caption that
        // used them is drawn the way a text note's body is.
        nexLooksLikeMarkdown(note.caption!)
            ? NexSelectionArea(
                child: NexMarkdown(
                  note.caption!,
                  selectable: false,
                  onTapLink: _openHref,
                  onHoldLink: (href, at) =>
                      unawaited(_showLinkMenu(context, href, at)),
                  onCopyCode: (code) => unawaited(_copyCodeSpan(context, code)),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              )
            : NexLinkText(
                note.caption!,
                onTapLink: _openHref,
                onHoldLink: (href, at) =>
                    unawaited(_showLinkMenu(context, href, at)),
                style: Theme.of(context).textTheme.bodyLarge,
                selectable: true,
              )
      else
        Text(
          l10n.noCaption,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.secondary),
        ),
      if (!note.isSetAside())
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _editCaption,
            style: TextButton.styleFrom(
              foregroundColor: nexReadableOn(
                Theme.of(context).colorScheme.primary,
                Theme.of(context).colorScheme.surface,
              ),
              // The button's label is the column's next line, not a control
              // beside it: the theme's 16dp of leading padding put "Add
              // caption" on its own left edge, off the one the caption
              // label and value are on. The tap target is the row's height
              // and the label's own width either way.
              padding: EdgeInsets.zero,
            ),
            child: Text(
              note.caption == null || note.caption!.trim().isEmpty
                  ? l10n.addCaption
                  : l10n.editCaption,
            ),
          ),
        ),
    ],
  ];
}
