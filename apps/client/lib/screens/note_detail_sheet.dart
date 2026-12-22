import '../platform/crash_reporter.dart';
import '../widgets/card_audio.dart';
import '../widgets/folded_note.dart';
import '../widgets/note_emoji_picker.dart';

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/rendering.dart' show RenderParagraph;

import '../platform/note_copy.dart';
import '../widgets/copy_feedback.dart';
import '../platform/photo_encoding.dart';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';

import '../documents/docx_markdown.dart';
import '../documents/text_import.dart';
import '../platform/hold_menu.dart';
import '../platform/display_date.dart' show nexReadableDate;
import '../widgets/nex_shelf.dart' show NexHue;
import '../l10n/app_localizations.dart';
import '../l10n/relative_span.dart';
import '../widgets/card_strings.dart';
import '../widgets/tag_label.dart';
import '../widgets/due_label.dart';
import '../widgets/dismiss_on_overscroll.dart';
import '../widgets/steady_position.dart';
import '../widgets/voice_player.dart';
import '../platform/voice_spool.dart';
import '../widgets/ai_chat_sheet.dart';

import 'package:nex_ai/cloud.dart';

import '../platform/file_opener.dart';
import '../platform/sharing.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/rename_file_dialog.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/pdf_reader.dart';
import '../platform/reminders.dart';
import '../widgets/video_player.dart';
import '../widgets/youtube_player.dart';
import '../platform/youtube_playback.dart';
import '../widgets/checklist_capture_sheet.dart';
import '../widgets/note_editor_sheet.dart';
import '../widgets/nex_paragraph_editor.dart' show nexNormalizedEditorText;
import '../widgets/snippet_editor_sheet.dart';
import '../widgets/code_language_button.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/attachment_tile.dart';
import '../widgets/recording_sheet.dart';
import '../widgets/voice_clip_sheet.dart';
import '../widgets/nex_banner.dart';
import '../widgets/attachment_picker.dart';
import '../widgets/reminder_picker.dart';
import '../widgets/set_aside_flow.dart';
import '../widgets/tag_picker.dart';
import '../widgets/translate_sheet.dart';
import '../widgets/ai_failure_message.dart';
import '../platform/article_store.dart';
import 'article_reader_screen.dart';
import 'following/related_archive.dart';
import 'camera_sheet.dart';
import 'photo_crop_screen.dart';
import 'threads_screen.dart';

part 'note_detail/detail_frame.dart';
part 'note_detail/detail_media.dart';
part 'note_detail/detail_bodies.dart';
part 'note_detail/detail_documents.dart';
part 'note_detail/detail_actions.dart';
part 'note_detail/detail_ai_panel.dart';
part 'note_detail/detail_ai_widgets.dart';
part 'note_detail/detail_type_body.dart';
part 'note_detail/detail_snippet.dart';
part 'note_detail/detail_snippet_find.dart';
part 'note_detail/detail_attachments.dart';
part 'note_detail/detail_compare.dart';
part 'note_detail/detail_attachment_menu.dart';
part 'note_detail/detail_facts.dart';

/// What the sheet reports back when it closes.
///
/// The timeline already switched on this to offer undo after a delete, but the
/// type was never declared and the sheet popped without a value, so the undo
/// path was unreachable.
enum DetailResult { deleted }

/// The share of the screen a note's sheet may take. Low enough that its
/// handle is clear of the status bar's pull-down zone on every phone.
const nexNoteSheetMaxHeight = 0.85;

class NoteDetailSheet extends StatefulWidget {
  const NoteDetailSheet({
    super.key,
    required this.services,
    required this.noteId,
    this.preferences,
    this.focusAddTag = false,
    this.editOnOpen = false,
    this.runOnOpen,
    this.initialNote,
    this.articleFetcher,
    this.articleBrowserOpener,
  });

  final NexServices services;
  final String noteId;
  final NexArticleFetcher? articleFetcher;
  final NexBrowserOpener? articleBrowserOpener;

  /// The note as the card that opened this already had it, drawn on the
  /// first frame while the fresh read happens underneath.
  ///
  /// Without it the sheet rose with a one-line skeleton in it, waited for
  /// three reads from the database worker, and only then grew to the note's
  /// height — a second movement after the first, and most of what made
  /// opening a note feel slow.
  final Note? initialNote;

  /// Optional, and only for the Ask action.
  ///
  /// Nullable rather than required because this sheet is opened from several
  /// places and none of the rest of it needs preferences — an argument added
  /// to every call site for one conditional button would be worse than a
  /// button that is simply absent where nobody wired it up.
  final NexPreferences? preferences;
  final bool focusAddTag;
  final bool editOnOpen;

  /// An action chosen from the note's hold menu that only this sheet knows
  /// how to do — the description, a conversion, a summary, a translation,
  /// the details. Run once, as soon as the note has loaded.
  final NexHoldAction? runOnOpen;

  @override
  State<NoteDetailSheet> createState() => _NoteDetailSheetState();
}

class _NoteDetailSheetState extends State<NoteDetailSheet> {
  Note? _note;
  List<TagSuggestion> _suggestions = const [];

  /// The threads this note is in, shown beside its tags.
  List<NoteThread> _threads = const [];

  /// The files it carries after its own (docs/14-attachments.md).
  List<NoteAttachment> _attachments = const [];
  String? _previewAttachmentId;

  /// The attachment list the strip's byte total was measured for, and that
  /// total: stated once per change of the list rather than on every build,
  /// by [_attachmentBytes] in the attachments part file.
  List<NoteAttachment>? _attachmentBytesOf;
  int _attachmentBytesTotal = 0;

  /// Cached stat/header result for the note's primary media path so `build()`
  /// does not repeat synchronous `existsSync`/`lengthSync`/`openSync` syscalls
  /// across the sheet and its child bodies.
  String? _probedMediaUri;
  bool _probedMediaExists = false;
  int _probedMediaBytes = 0;
  bool? _probedMediaIsImage;

  /// Whether the first read has come back, whatever it found.
  ///
  /// Separate from `_note != null`, because the interesting case is exactly
  /// the one where both are false: nothing loaded *yet* is not nothing to
  /// load.
  bool _read = false;

  /// True while an on-demand summary is out.
  bool _summarizing = false;
  bool _readingMedia = false;
  bool _addingCaption = false;
  final _readingAttachments = <String>{};

  /// Whether the user has asked to see what the intelligence layer produced.
  ///
  /// Existing output starts folded; explicitly reading media reveals it.
  bool _showAi = false;

  /// Remembered per note (2.3.3): results hidden here stay hidden the next
  /// time the note is opened, until they are shown again or a new AI action
  /// asks for them.
  late bool _hiddenAi =
      widget.preferences?.aiResultsHidden(widget.noteId) ?? false;
  bool get _hideAiResults => _hiddenAi;
  set _hideAiResults(bool hidden) {
    if (hidden == _hiddenAi) return;
    _hiddenAi = hidden;
    unawaited(widget.preferences?.setAiResultsHidden(widget.noteId, hidden));
  }

  bool _loadingAi = false;
  String? _activeAiResult;
  bool _translationRequested = false;
  String _translationText = '';
  AudioPlayer? _player;
  NexSteadyPosition? _steady;
  bool _playerLoading = false;

  /// The file would not open: said under the player instead of leaving its
  /// button dimmed for good, and not tried again on every reload.
  bool _playerFailed = false;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<List<Note>>? _linkDetailsSub;

  @override
  void initState() {
    super.initState();
    if (widget.initialNote case final note? when note.id == widget.noteId) {
      _note = note;
    }
    final initialRead = _reload();
    _linkDetailsSub = widget.services.libraryRefreshes.listen((notes) {
      final current = _note;
      if (!mounted || current == null || current.type != NoteType.link) return;
      final update = notes.where((note) => note.id == current.id).firstOrNull;
      if (update != null) {
        if (update.rev >= current.rev &&
            (update.summaryText != current.summaryText ||
                update.linkExcerpt != current.linkExcerpt ||
                update.title != current.title)) {
          unawaited(_reload());
        }
      } else if (current.title == null || current.summaryText == null) {
        // Notes opened from Search or Archive sit outside the active timeline
        // window, so re-read by id when background enrichment finishes.
        unawaited(_reload());
      }
    });
    if (widget.editOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await initialRead;
        final note = _note;
        if (!mounted || note == null || note.isSetAside()) return;
        if (note.type == NoteType.text) {
          await _editContent();
        } else if (note.type == NoteType.checklist) {
          await _editChecklist();
        } else if (note.type == NoteType.photo &&
            note.mediaUri != null &&
            _looksLikeImageFile(note.mediaUri!)) {
          await _editImage();
        } else {
          await _editCaption();
        }
      });
    }
    if (widget.focusAddTag) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await initialRead;
        final note = _note;
        if (!mounted || note == null || note.isSetAside()) return;
        await _addTag();
      });
    }
    if (widget.runOnOpen case final action?) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await initialRead;
        final note = _note;
        if (!mounted || note == null) return;
        // An archived note is read only (2.3.3): a hold action from search
        // that would change it or ask AI about it does not run on it.
        if (note.isSetAside() && action != NexHoldAction.details) return;
        switch (action) {
          case NexHoldAction.thread:
            await _pickThreads(note.id);
          case NexHoldAction.caption:
            await _editCaption();
          case NexHoldAction.convert:
            await _convertMarkdown();
          case NexHoldAction.summarize:
            await _summarize(note.id);
          case NexHoldAction.describeImage || NexHoldAction.transcribeAudio:
            await _readMedia();
          case NexHoldAction.details:
            await _showDetails();
          case NexHoldAction.translate:
            if (widget.preferences case final preferences?
                when TranslateSheet.availableFor(preferences) &&
                    _translationSource(note).isNotEmpty) {
              _openTranslation();
            }
          default:
            break;
        }
      });
    }
    // Cached derived text is previewed by the workspace without making a
    // request. Media reads, translation and tag suggestions need an action.
  }

  /// [setState], for the extensions in `note_detail/` that carry this
  /// sheet's actions (W4.2): an extension is not a subclass, so it cannot
  /// call the protected method itself.
  void _rebuild(VoidCallback change) => setState(change);

  @override
  void dispose() {
    _stateSub?.cancel();
    _linkDetailsSub?.cancel();
    _player?.dispose();
    _snippetScrollController?.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    // Together rather than one after another: three round trips to the
    // database worker, none of which needs another's answer.
    final (loaded, threads, attachments) = await (
      widget.services.getById(widget.noteId),
      widget.services.threadsForNote(widget.noteId),
      widget.services.attachmentsFor(widget.noteId),
    ).wait;
    if (!mounted) return;
    // Cache invalidation is a read's side effect and runs only when a
    // translation for this note exists in session memory or was requested.
    String? source;
    if (loaded != null &&
        (_translationRequested || TranslateSheet.hasAnyFor(loaded.id))) {
      source = _translationSource(loaded);
      TranslateSheet.invalidate(loaded.id, source);
    }
    // Home supplies the note for the first frame. Avoid rebuilding its body
    // mid-transition if the database confirms it, including on the first
    // read. A missing note must still replace a skeleton or stale preview.
    final hadPlaceholderStrip =
        !_read && (_note?.attachmentCount ?? 0) > 0 && attachments.isEmpty;
    final sameAttachments = _sameAttachments(_attachments, attachments);
    _read = true;
    final unchanged =
        !hadPlaceholderStrip &&
        loaded != null &&
        _note != null &&
        nexSameNote(_note!, loaded) &&
        _sameThreads(_threads, threads) &&
        sameAttachments &&
        !(_translationRequested && _translationText != source);
    if (!unchanged) {
      setState(() {
        _probedMediaUri = null;
        _note = loaded;
        if (loaded != null) {
          if (_translationRequested && _translationText != source) {
            _translationText = source!;
            _translationRequested = false;
            if (_activeAiResult == 'translation') _activeAiResult = null;
          }
        }
        _threads = threads;
        if (!sameAttachments) _attachments = attachments;
      });
    }
    final note = _note;
    // A voice note, and now a music file someone shared in as well. Both are a
    // path to something the bundled player already decodes, and there was
    // never a reason for the second to be a filename and a byte count.
    if (note != null &&
        note.mediaUri != null &&
        _player == null &&
        !_playerLoading &&
        !_playerFailed) {
      final playable =
          note.type == NoteType.voice ||
          (note.type == NoteType.file &&
              NexFileKinds.of(path: note.mediaUri, mimeType: note.mimeType) ==
                  NexFileKind.audio);
      if (playable) {
        unawaited(
          _initPlayer(note.mediaUri!, voice: note.type == NoteType.voice),
        );
      }
    }
  }

  /// One player per sheet. A note just recorded reloads several times while
  /// it is read and transcribed, and each reload used to start loading
  /// another player before the first had finished — the bar then followed
  /// one while the button drove the other.
  Future<void> _initPlayer(String uri, {bool voice = false}) async {
    // The sheet has its own player; one played from a card stops for it.
    unawaited(NexCardAudio.instance.stop());
    if (!File(uri).existsSync()) {
      setState(() => _playerFailed = true);
      return;
    }
    _playerLoading = true;
    final player = AudioPlayer();
    try {
      // A voice note recorded before 1.99.92 plays from a corrected copy.
      await player.setFilePath(voice ? await NexVoiceSpool.playable(uri) : uri);
      if (!mounted) {
        await player.dispose();
        return;
      }
      final steady = NexSteadyPosition(player);
      _player = player;
      _steady = steady;
      // At the end: back to the start, with Play on the button.
      _stateSub = player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed &&
            state.playing) {
          unawaited(steady.rewind());
        }
      });
      setState(() {});
    } catch (_) {
      await player.dispose();
      if (mounted) setState(() => _playerFailed = true);
    } finally {
      _playerLoading = false;
    }
  }

  /// Editing a text note in place. `updateNote` existed on every layer down to
  /// the repository, but no screen ever called it — a captured note could not
  /// be corrected after the fact.
  ///
  /// The editor itself is [NoteEditorSheet]: a sheet that can fill the screen,
  /// with the AI edits on it when there is a model to ask. It was an
  /// `AlertDialog` with three lines in it, which is the shape a question has
  /// rather than the shape of somebody's writing.
  bool _convertingMarkdown = false;
  final Set<String> _failedAttachments = {};
  String? _parsedSnippetSource;
  NexCodeSnippet? _parsedSnippet;

  /// The snippet reader on this sheet, so Find in code can scroll a result
  /// into view. One note per sheet, so one key; null until a snippet note
  /// builds its reader.
  GlobalKey<_SnippetReaderState>? _snippetReader;

  /// The scroll view a snippet's reader sits in, created with the reader and
  /// disposed with the sheet.
  ScrollController? _snippetScrollController;

  ({bool exists, int bytes, bool isImage}) _probeMedia(
    String? uri, {
    required bool checkImageHeader,
  }) {
    if (uri == null || uri.isEmpty) {
      _probedMediaUri = null;
      _probedMediaExists = false;
      _probedMediaBytes = 0;
      _probedMediaIsImage = null;
      return (exists: false, bytes: 0, isImage: false);
    }
    if (_probedMediaUri != uri) {
      _probedMediaUri = uri;
      _probedMediaIsImage = null;
      try {
        final stat = FileStat.statSync(uri);
        _probedMediaExists = stat.type != FileSystemEntityType.notFound;
        _probedMediaBytes = _probedMediaExists && stat.size > 0 ? stat.size : 0;
      } catch (_) {
        _probedMediaExists = false;
        _probedMediaBytes = 0;
      }
    }
    if (checkImageHeader && _probedMediaExists && _probedMediaIsImage == null) {
      _probedMediaIsImage = _looksLikeImageFile(uri);
    }
    return (
      exists: _probedMediaExists,
      bytes: _probedMediaBytes,
      isImage: _probedMediaIsImage ?? false,
    );
  }

  bool _hasCopyableText(Note note, NexCodeSnippet? snippet) {
    if (snippet != null) return _hasNonWhitespace(snippet.code);
    return switch (note.type) {
      NoteType.text || NoteType.checklist => _hasNonWhitespace(note.content),
      NoteType.voice =>
        _hasNonWhitespace(note.caption) ||
            _hasNonWhitespace(note.transcriptText),
      NoteType.photo =>
        _hasNonWhitespace(note.caption) || _hasNonWhitespace(note.ocrText),
      NoteType.file || NoteType.video =>
        _hasNonWhitespace(note.caption) || _hasNonWhitespace(note.content),
      NoteType.link =>
        _hasNonWhitespace(note.content) || _hasNonWhitespace(note.caption),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final note = _note;
    if (note == null) {
      // "Not found" is a conclusion, and it needs the read to have finished
      // to be one. It used to be shown for any null note, which includes
      // every note that had simply not arrived yet — so opening a perfectly
      // good note on slow storage said it was gone, then produced it. That is
      // a temporary wait told as data loss, about the one thing this app is
      // for.
      return Padding(
        padding: const EdgeInsets.all(NexSpacing.lg),
        child: _read ? Text(l10n.noteNotFound) : const NexSkeleton(height: 16),
      );
    }
    // An archived note is read, not worked on, until it is unarchived
    // (2.3.3): what changes it, schedules it or asks AI about it waits.
    final archived = note.isSetAside();
    final isText = note.type == NoteType.text && !archived;
    final snippet = note.type == NoteType.text ? _snippetFor(note) : null;
    final isImageCandidate =
        note.type == NoteType.photo ||
        (note.type == NoteType.file &&
            NexFileKinds.of(path: note.mediaUri, mimeType: note.mimeType) ==
                NexFileKind.image);
    final media = _probeMedia(
      note.mediaUri,
      checkImageHeader: isImageCandidate && !archived,
    );
    final hasMedia = media.exists;
    final copyable = _hasCopyableText(note, snippet);
    // A text-only note exports the same source it copies. Generate the file
    // name and export content only when Save is actually pressed.
    final canSave = switch (note.type) {
      NoteType.text ||
      NoteType.checklist => (note.mediaUri?.isNotEmpty ?? false) || copyable,
      _ => nexSaveTargetFor(note) != null,
    };
    final editableImage = hasMedia && isImageCandidate && media.isImage;
    final screenHeight = MediaQuery.sizeOf(context).height;
    // The sheet is as tall as what is in it, up to almost the whole screen.
    //
    // There used to be a floor as well: past 220 characters of text the sheet
    // was forced to 70% of the screen. That is a step, and a step is exactly
    // what it looked like — a note one word over the line jumped to two thirds
    // of the display and then left the bottom third empty underneath its own
    // last sentence, because the content it was making room for was not that
    // tall. Where the threshold fell also depended on things the reader could
    // not see; a voice note's hidden transcript used to trip it.
    //
    // Nothing is needed in its place. `Flexible` inside a `MainAxisSize.min`
    // column already grows with the text and stops at the cap, so a long note
    // opens tall and a two-line thought hugs itself — which is what the floor
    // was trying to approximate in one jump.
    //
    // And it stops short of the top. At 92% its handle — the one part of a
    // long note that does not scroll, so the way to close it from the last
    // line — sat right under the status bar, and pulling it down opened the
    // phone's notification shade instead of closing the note.
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: screenHeight * nexNoteSheetMaxHeight,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            // A long note's sheet is almost entirely content, so the handle
            // at the top was the only part of it that could be dragged shut.
            child: NexDismissOnOverscroll(
              child: _detailScroll(
                context,
                note,
                l10n,
                archived: archived,
                snippet: snippet,
                mediaExists: hasMedia,
                mediaBytes: media.bytes,
              ),
            ),
          ),
          // The actions are pinned below the scroll rather than sitting at the
          // end of it: a long note would otherwise bury them under a screenful
          // of text, and they belong to the note, not to its ending.
          //
          // Common actions have labels in a short fixed row. The remaining
          // actions are listed by name in a menu, so none need a horizontally
          // scrolling strip of unexplained icons. The timeline still owns
          // soft-delete and its undo toast.
          Divider(height: 1, color: Theme.of(context).colorScheme.outline),
          Padding(
            padding: EdgeInsets.only(
              left: NexSpacing.md,
              right: NexSpacing.md,
              top: NexSpacing.sm,
              bottom: MediaQuery.viewInsetsOf(context).bottom + NexSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ActionRow(
                  groups: [
                    // The note itself: take it somewhere, or change it.
                    [
                      if (hasMedia)
                        _DetailAction(
                          icon: Icons.open_in_new,
                          label: l10n.open,
                          // A file is opened to be opened: the primary slot
                          // is its own. A photo or a video is already on the
                          // sheet — leaving is the exception, and stays in
                          // More.
                          primaryRank: note.type == NoteType.file
                              ? 1
                              : _DetailAction.unranked,
                          onPressed: _openExternally,
                        ),
                      // Absent on Windows rather than present and broken: the
                      // platform has no share sheet this app can use, and an
                      // action that does nothing teaches the wrong lesson.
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
                      // The editor needs the preferences it reads the AI
                      // settings off. Everywhere a note is opened from has
                      // them; a caller without them keeps the note readable
                      // rather than offering a button that cannot open.
                      if (isText && widget.preferences != null)
                        _DetailAction(
                          icon: Icons.edit_outlined,
                          label: l10n.edit,
                          // A text is opened to be worked on: the editor is
                          // the primary action.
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
                      // Needs the preferences the sheet it opens reads its
                      // haptics from. Everywhere a checklist is opened from
                      // has them; a caller that does not gets the sheet it
                      // had before rather than a button that cannot work.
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
                          onPressed: _convertingMarkdown
                              ? null
                              : _convertMarkdown,
                        ),
                      if (note.type == NoteType.link)
                        _DetailAction(
                          icon: Icons.open_in_new,
                          label: l10n.openLink,
                          // The one thing a link is for, in the first slot
                          // rather than behind More.
                          primaryRank: 1,
                          onPressed: _openLink,
                        ),
                    ],
                    // Where it sits and when it comes back. Tag and caption
                    // both already have their own affordance further up the
                    // sheet — repeating them here duplicated an action that
                    // was never out of reach.
                    [
                      _DetailAction(
                        icon: Icons.emoji_emotions_outlined,
                        label: l10n.noteEmoji,
                        onPressed: _pickEmoji,
                      ),
                      // An archived note is off the home screen: pinning it
                      // to the top of that screen, or opening its card up
                      // there, means nothing until it is back (2.3.0).
                      if (!note.isSetAside())
                        _DetailAction(
                          icon: note.pinnedAt != null
                              ? Icons.push_pin
                              : Icons.push_pin_outlined,
                          // The label is always just the word: the limit is
                          // said by the banner a press at the limit raises
                          // (see [_togglePin]), not by turning the button
                          // into a disabled sentence — a sentence for a label
                          // was a button that read as broken, and disabled
                          // gave the same press nothing to learn from.
                          label: note.pinnedAt != null ? l10n.unpin : l10n.pin,
                          onPressed: _togglePin,
                        ),
                      _DetailAction(
                        icon: note.isSetAside()
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                        label: note.isSetAside()
                            ? l10n.setAsideBringBack
                            : l10n.setAside,
                        onPressed: _toggleSetAside,
                      ),
                      // Beside Pin, because the two answer the same kind of
                      // question: where this note sits on the timeline, and
                      // how hard it is to miss.
                      if (widget.preferences case final preferences?
                          when !note.isSetAside() &&
                              // A grid tile has one height; nothing to show
                              // in full there (2.6.28).
                              !preferences.timelineGrid &&
                              (note.displayText != null ||
                                  note.type == NoteType.checklist))
                        _DetailAction(
                          icon: preferences.isNoteExpanded(note.id)
                              ? Icons.unfold_less
                              : Icons.unfold_more,
                          label: preferences.isNoteExpanded(note.id)
                              ? l10n.collapseCard
                              : l10n.expandCard,
                          onPressed: () => unawaited(_toggleExpanded(note.id)),
                        ),
                      // Archived: only to change or clear a reminder it
                      // already had, which still rings.
                      if (NexReminders.supported &&
                          (!archived || note.dueAt != null))
                        _DetailAction(
                          icon: note.dueAt == null
                              ? Icons.notifications_outlined
                              : Icons.notifications_active,
                          label: l10n.remind,
                          onPressed: _pickReminder,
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
                        onPressed: () =>
                            Navigator.pop(context, DetailResult.deleted),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Checks whether [text] contains any non-whitespace character without
/// allocating a trimmed copy of long notes.
bool _hasNonWhitespace(String? text) {
  if (text == null || text.isEmpty) return false;
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit > 0x20 && unit < 0x85) return true;
    if (unit > 0xA0 && unit < 0x1680) return true;
    if (unit > 0x3000 && unit != 0xFEFF) return true;
    final space =
        (unit >= 0x09 && unit <= 0x0D) ||
        unit == 0x20 ||
        unit == 0x85 ||
        unit == 0xA0 ||
        unit == 0x1680 ||
        (unit >= 0x2000 && unit <= 0x200A) ||
        unit == 0x2028 ||
        unit == 0x2029 ||
        unit == 0x202F ||
        unit == 0x205F ||
        unit == 0x3000 ||
        unit == 0xFEFF;
    if (!space) return true;
  }
  return false;
}
