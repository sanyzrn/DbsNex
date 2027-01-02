part of '../note_detail_sheet.dart';

extension _DetailActionList on _NoteDetailSheetState {
  /// Builds only the up-to-three primary toolbar actions needed for Frame 1,
  /// deferring the remaining More-menu actions until More is tapped.
  List<_DetailAction> _primaryDetailActions(
    Note note,
    AppLocalizations l10n, {
    required bool archived,
    required bool isText,
    required bool hasMedia,
    required bool canSave,
    required bool copyable,
    required bool editableImage,
  }) {
    final candidates = <_DetailAction>[
      if (hasMedia && note.type == NoteType.file)
        _DetailAction(
          icon: Icons.open_in_new,
          label: l10n.open,
          primaryRank: 1,
          onPressed: _openExternally,
        ),
      if (nexCanShare)
        _DetailAction(
          icon: Icons.ios_share,
          label: l10n.share,
          primaryRank: 2,
          onPressed: _share,
        ),
      if (canSave)
        _DetailAction(
          icon: Icons.save_alt,
          label: l10n.saveToDevice,
          primaryRank: 3,
          onPressed: _saveToDevice,
        ),
      if (copyable)
        _DetailAction(
          icon: Icons.copy_outlined,
          label: l10n.copy,
          primaryRank: 3,
          onPressed: _copyText,
        ),
      if (isText && widget.preferences != null)
        _DetailAction(
          icon: Icons.edit_outlined,
          label: l10n.edit,
          primaryRank: 1,
          onPressed: _editContent,
        ),
      if (editableImage && !archived)
        _DetailAction(
          icon: Icons.crop_rotate,
          label: l10n.edit,
          primaryRank: 1,
          onPressed: () => unawaited(_editImage()),
        ),
      if (note.type == NoteType.checklist &&
          !archived &&
          widget.preferences != null)
        _DetailAction(
          icon: Icons.edit_outlined,
          label: l10n.edit,
          primaryRank: 1,
          onPressed: _editChecklist,
        ),
      if (note.type == NoteType.link)
        _DetailAction(
          icon: Icons.open_in_new,
          label: l10n.openLink,
          primaryRank: 1,
          onPressed: _openLink,
        ),
    ];
    final ranked =
        [
          for (final (at, action) in candidates.indexed)
            (at: at, action: action),
        ]..sort(
          (a, b) => a.action.primaryRank == b.action.primaryRank
              ? a.at.compareTo(b.at)
              : a.action.primaryRank.compareTo(b.action.primaryRank),
        );
    return [for (final each in ranked.take(3)) each.action];
  }

  /// Lazily builds the overflow actions for the More menu when tapped.
  List<_DetailAction> _moreDetailActions(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool archived,
    required bool isText,
    required NexCodeSnippet? snippet,
    required bool hasMedia,
    required bool canSave,
    required bool copyable,
    required bool editableImage,
  }) {
    final all = _detailActionGroups(
      context,
      note,
      l10n,
      archived: archived,
      isText: isText,
      snippet: snippet,
      hasMedia: hasMedia,
      canSave: canSave,
      copyable: copyable,
      editableImage: editableImage,
    ).expand((group) => group).toList();
    final ranked =
        <({int rank, int at, _DetailAction action})>[
          for (final (at, action) in all.indexed)
            if (action.primaryRank < _DetailAction.unranked)
              (rank: action.primaryRank, at: at, action: action),
        ]..sort(
          (a, b) => a.rank == b.rank
              ? a.at.compareTo(b.at)
              : a.rank.compareTo(b.rank),
        );
    final visible = [for (final each in ranked.take(3)) each.action];
    return all.where((action) => !visible.contains(action)).toList();
  }

  List<List<_DetailAction>> _detailActionGroups(
    BuildContext context,
    Note note,
    AppLocalizations l10n, {
    required bool archived,
    required bool isText,
    required NexCodeSnippet? snippet,
    required bool hasMedia,
    required bool canSave,
    required bool copyable,
    required bool editableImage,
  }) => [
    // The note itself: take it somewhere, or change it.
    [
      if (hasMedia)
        _DetailAction(
          icon: Icons.open_in_new,
          label: l10n.open,
          // A file is opened to be opened: the primary slot is its own. A
          // photo or a video is already on the sheet — leaving is the
          // exception, and stays in More.
          primaryRank: note.type == NoteType.file ? 1 : _DetailAction.unranked,
          onPressed: _openExternally,
        ),
      // Absent on Windows rather than present and broken: the platform has no
      // share sheet this app can use, and an action that does nothing teaches
      // the wrong lesson.
      if (nexCanShare)
        _DetailAction(
          icon: Icons.ios_share,
          label: l10n.share,
          primaryRank: 2,
          onPressed: _share,
        ),
      if (nexCanShare && snippet != null)
        _DetailAction(
          icon: Icons.file_upload_outlined,
          label: l10n.codeShareFile,
          onPressed: _shareCodeFile,
        ),
      if (canSave)
        _DetailAction(
          icon: Icons.save_alt,
          label: l10n.saveToDevice,
          primaryRank: 3,
          onPressed: _saveToDevice,
        ),
      if (note.hasNamedFile && !archived)
        _DetailAction(
          icon: Icons.drive_file_rename_outline,
          label: l10n.rename,
          onPressed: _renameFile,
        ),
      if (copyable)
        _DetailAction(
          icon: Icons.copy_outlined,
          label: l10n.copy,
          primaryRank: 3,
          onPressed: _copyText,
        ),
      // The editor needs the preferences it reads the AI settings off.
      // Everywhere a note is opened from has them; a caller without them keeps
      // the note readable rather than offering a button that cannot open.
      if (isText && widget.preferences != null)
        _DetailAction(
          icon: Icons.edit_outlined,
          label: l10n.edit,
          // A text is opened to be worked on: the editor is the primary action.
          primaryRank: 1,
          onPressed: _editContent,
        ),
      if (editableImage && !archived)
        _DetailAction(
          icon: Icons.crop_rotate,
          label: l10n.edit,
          primaryRank: 1,
          onPressed: () => unawaited(_editImage()),
        ),
      // Needs the preferences the sheet it opens reads its haptics from.
      // Everywhere a checklist is opened from has them; a caller that does not
      // gets the sheet it had before rather than a button that cannot work.
      if (note.type == NoteType.checklist &&
          !archived &&
          widget.preferences != null)
        _DetailAction(
          icon: Icons.edit_outlined,
          label: l10n.edit,
          primaryRank: 1,
          onPressed: _editChecklist,
        ),
      if (!archived &&
          (note.type == NoteType.text ||
              (note.type == NoteType.file &&
                  NexTextImport.canConvert(
                    note.originalFilename ?? note.mediaUri,
                    mimeType: note.mimeType,
                  ))))
        _DetailAction(
          icon: Icons.description_outlined,
          label: note.type == NoteType.text
              ? l10n.convertToMarkdown
              : l10n.convertToNote,
          onPressed: _convertingMarkdown ? null : _convertMarkdown,
        ),
      if (note.type == NoteType.link)
        _DetailAction(
          icon: Icons.open_in_new,
          label: l10n.openLink,
          // The one thing a link is for, in the first slot rather than behind
          // More.
          primaryRank: 1,
          onPressed: _openLink,
        ),
    ],
    // Where it sits and when it comes back. Tag and caption both already have
    // their own affordance further up the sheet — repeating them here
    // duplicated an action that was never out of reach.
    [
      _DetailAction(
        icon: Icons.emoji_emotions_outlined,
        label: l10n.noteEmoji,
        onPressed: _pickEmoji,
      ),
      // An archived note is off the home screen: pinning it to the top of that
      // screen, or opening its card up there, means nothing until it is back
      // (2.3.0).
      if (!note.isSetAside() &&
          !widget.services.homeFolders.owner.containsKey(note.id))
        _DetailAction(
          icon: note.pinnedAt != null
              ? Icons.push_pin
              : Icons.push_pin_outlined,
          // The label is always just the word: the limit is said by the banner
          // a press at the limit raises (see [_togglePin]), not by turning the
          // button into a disabled sentence — a sentence for a label was a
          // button that read as broken, and disabled gave the same press
          // nothing to learn from.
          label: note.pinnedAt != null ? l10n.unpin : l10n.pin,
          onPressed: _togglePin,
        ),
      _DetailAction(
        icon: note.isSetAside()
            ? Icons.unarchive_outlined
            : Icons.archive_outlined,
        label: note.isSetAside() ? l10n.setAsideBringBack : l10n.setAside,
        onPressed: _toggleSetAside,
      ),
      // Beside Pin, because the two answer the same kind of question: where
      // this note sits on the timeline, and how hard it is to miss.
      if (widget.preferences case final preferences?
          when !note.isSetAside() &&
              // A grid tile has one height; nothing to show in full there
              // (2.6.28).
              !preferences.timelineGrid &&
              (note.displayText != null || note.type == NoteType.checklist))
        _DetailAction(
          icon: preferences.isNoteExpanded(note.id)
              ? Icons.unfold_less
              : Icons.unfold_more,
          label: preferences.isNoteExpanded(note.id)
              ? l10n.collapseCard
              : l10n.expandCard,
          onPressed: () => unawaited(_toggleExpanded(note.id)),
        ),
      // Archived: only to change or clear a reminder it already had, which
      // still rings.
      if (NexReminders.supported && (!archived || note.dueAt != null))
        _DetailAction(
          icon: note.dueAt == null
              ? Icons.notifications_outlined
              : Icons.notifications_active,
          label: l10n.remind,
          onPressed: _pickReminder,
        ),
      if (!archived &&
          !NexDesktopScope.isDesktop(context) &&
          (widget.folderId == null ||
              widget.services.homeFolders.owner[note.id] == widget.folderId))
        _DetailAction(
          icon: widget.folderId == null
              ? Icons.create_new_folder_outlined
              : Icons.drive_file_move_outline,
          label: widget.folderId == null
              ? NexHoldAction.folder.label(context)
              : folderRemoveLabel(context),
          onPressed: () {
            if (widget.folderId case final id?) {
              unawaited(
                removeFromHomeFolder(this.context, widget.services, id, [
                  note.id,
                ]),
              );
            } else {
              unawaited(
                chooseHomeFolder(this.context, widget.services, [note.id]),
              );
            }
          },
        ),
      if (!archived)
        _DetailAction(
          icon: Icons.timeline_outlined,
          label: l10n.threads,
          onPressed: () => unawaited(_pickThreads(note.id)),
        ),
    ],
    // What the note is, and getting rid of it.
    [
      _DetailAction(
        icon: Icons.info_outline,
        label: l10n.details,
        onPressed: _showDetails,
      ),
      _DetailAction(
        icon: Icons.delete_outline,
        label: l10n.delete,
        destructive: true,
        onPressed: () => Navigator.pop(context, DetailResult.deleted),
      ),
    ],
  ];
}
