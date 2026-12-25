import '../files/file_kind.dart';
import '../text/code_snippet.dart';
import 'checklist.dart';
import 'note_emoji.dart';
import 'note_card_cover.dart';
import 'tag.dart';

/// Note types. Generic `file` ships in Phase 2 (ADR-008 deferred out of v1).
///
/// `checklist` and `link` are text notes with a shape. Neither carries media,
/// and both keep everything they know in [Note.content] — a checklist as
/// markdown task lines, a link as the bare URL — which is what lets search,
/// sync, export and merge treat them as the ordinary text they are underneath.
/// The database no longer constrains this set; [fromWire] is the one gate.
enum NoteType {
  text,
  voice,
  photo,
  file,
  checklist,
  link,
  video;

  String get wireName => name;

  /// File-based captures use their original name and media MIME to
  /// distinguish a video from a document or another downloadable file.
  static NoteType forFile({
    String? path,
    String? originalFilename,
    String? mimeType,
  }) {
    final stored = NexFileKinds.of(path: path, mimeType: mimeType);
    final kind = stored == NexFileKind.other
        ? NexFileKinds.of(path: originalFilename, mimeType: mimeType)
        : stored;
    return kind == NexFileKind.video ? video : file;
  }

  /// A [photo] filter represents Media and includes both photos and videos.
  static bool filterMatches(NoteType filter, NoteType type) =>
      filter == type || (filter == NoteType.photo && type == NoteType.video);

  static NoteType fromWire(String value) {
    return NoteType.values.firstWhere(
      (t) => t.name == value,
      orElse: () =>
          throw ArgumentError.value(value, 'type', 'unknown note type'),
    );
  }
}

/// Sync state present from v1 for sync-readiness (ADR-006); unused until v2.
enum SyncState {
  pending,
  synced,
  conflict;

  String get wireName => name;

  static SyncState fromWire(String value) {
    return SyncState.values.firstWhere(
      (s) => s.name == value,
      orElse: () =>
          throw ArgumentError.value(value, 'sync_state', 'unknown sync state'),
    );
  }
}

/// A captured note. Field names match `02-product-specification.md` Data Model.
///
/// AI-derived fields (`transcriptText`, `ocrText`, `summaryText`) are clearly
/// labeled and never overwrite original `content` / `mediaUri` (09-ai.md).
class Note {
  const Note({
    required this.id,
    required this.type,
    this.content,
    this.mediaUri,
    this.mediaHash,
    this.durationMs,
    this.transcriptText,
    this.ocrText,
    this.summaryText,
    this.caption,
    this.title,
    this.linkExcerpt,
    this.mimeType,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    required this.deviceId,
    required this.rev,
    required this.syncState,
    this.tags = const [],
    this.pinnedAt,
    this.emoji,
    this.cardCover,
    this.setAsideAt,
    this.setAsideUntil,
    this.dueAt,
    this.dueRepeat = NoteRepeat.once,
    this.dueClears = false,
    this.reminderAckedAt,
    this.sortOrder,
    this.attachmentCount = 0,
  });

  final String id;
  final NoteType type;
  final String? content;
  final String? mediaUri;
  final String? mediaHash;
  final int? durationMs;
  final String? transcriptText;
  final String? ocrText;
  final String? summaryText;

  /// Optional user-authored description on photo/voice/file (never at capture).
  final String? caption;

  /// A link note's own headline, read off the page it points at.
  ///
  /// Was briefly offered as a user-editable title on every type, and taken
  /// back out: naming a note is a filing habit, and this is not a filing app —
  /// the point of Nex is that a capture is finished the moment it exists.
  /// Nothing writes this but [NoteRepository.setLinkMetadata] now.
  ///
  /// The column stays, and so does its precedence in [displayText], because a
  /// link's card is meant to show the page's name rather than its URL. A title
  /// set by hand in the one version that offered it is still honoured — it is
  /// simply no longer editable, and nothing new will set one.
  final String? title;

  /// A linked page's own description, read off the page.
  ///
  /// The machine-derived text field for links, the way [transcriptText] is for
  /// voice and [ocrText] is for photos — never user-authored, never the same
  /// thing as [summaryText], which is what an AI provider made of the page.
  final String? linkExcerpt;

  /// MIME type from share-intent / file pick when known.
  final String? mimeType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String deviceId;
  final int rev;
  final SyncState syncState;
  final List<Tag> tags;

  /// Set on at most five notes at a time (see `NoteRepository.pinNote`).
  ///
  /// Local only — never synced or exported, the same as [sortOrder]: both
  /// are how *this device* likes its own timeline arranged, not something
  /// that means anything to another device or survives a JSON export.
  final DateTime? pinnedAt;

  /// One local decorative reaction, independent of recap and nudge priority.
  final String? emoji;
  bool get hasFireMark => emoji == NoteEmoji.fire;

  /// Optional device-local solid cover for the home timeline only.
  final NoteCardCover? cardCover;

  /// When this note was put to one side, or null.
  ///
  /// A set-aside note is still a live note — searchable, still carrying its
  /// reminder, still in backups — it is only kept off the home timeline until
  /// it is brought back. Local only, like [pinnedAt]: where *this* device
  /// likes its own home screen is not something another device or a JSON
  /// export has any use for.
  final DateTime? setAsideAt;

  /// When a set-aside note returns by itself, or null for "until I bring it
  /// back". Stored in UTC like every other instant here.
  final DateTime? setAsideUntil;

  /// Whether the note is out of the home timeline at [now].
  ///
  /// Time-aware on purpose: a note whose [setAsideUntil] has passed is back on
  /// the timeline the moment it passes, whether or not anything has yet
  /// cleared the two columns.
  bool isSetAside([DateTime? now]) {
    if (setAsideAt == null) return false;
    final until = setAsideUntil;
    return until == null || until.isAfter(now ?? DateTime.now());
  }

  /// When the app should bring this note back up, or null.
  ///
  /// Stored in UTC like every other instant here. The reminder itself is an
  /// OS-scheduled notification — this is the record of what was asked for, so
  /// a reinstall, a restore or a device that dropped its alarms can put them
  /// back from the library rather than losing them silently.
  final DateTime? dueAt;

  /// Whether [dueAt] is a single moment or the first of a series.
  ///
  /// A reminder that only ever fires once cannot say "the bins, every
  /// Tuesday", which is most of what people set reminders for — every app
  /// that has reminders has this, and the shortcut list here offered four
  /// one-off times and nothing else.
  ///
  /// Local only, like [pinnedAt] and [sortOrder]: the alarm it describes is
  /// scheduled on *this* device's OS, so it is not something another device
  /// can honour and not something a JSON export means anything by.
  final NoteRepeat dueRepeat;

  /// A one-time reminder that takes its note away once it is answered
  /// (2.8.4): **Done** in the shade, or the card opened and closed after it
  /// rang. The note goes to Recently deleted, never further, and an Undo is
  /// offered. Local only, like [dueRepeat], and cleared with [dueAt].
  final bool dueClears;

  /// When **Done** was pressed for this note's reminder, stored in UTC, or
  /// null. Local only, like [pinnedAt]: an acknowledgement is what the
  /// notification on *this* device was answered with, not a fact another
  /// device can produce or disagree with.
  ///
  /// Durable on purpose. The background isolate that receives the button has
  /// no database, so it can only leave the id where the app will read it.
  /// Once the app is in front, that hand-off is written here. The daily nudge
  /// then plans against this column, not against the hand-off list, which the
  /// timeline consumes at launch — the order in which the two run can no
  /// longer decide whether an answered reminder is mentioned.
  ///
  /// It does not replace [dueAt]. Answering a reminder says what happened to
  /// one ring, not that the note no longer has the time its owner gave it.
  final DateTime? reminderAckedAt;

  /// Whether **Done** was pressed for this note on the day [day] falls in.
  ///
  /// The comparison is in the person's local day, not UTC: an answer at 00:30
  /// belongs to the day they woke up on, and a zone offset must not move it to
  /// the previous one. A UTC [day] (as some tests use) is compared in UTC.
  bool reminderAnsweredOn(DateTime day) {
    final acked = reminderAckedAt;
    if (acked == null) return false;
    final local = day.isUtc ? acked.toUtc() : acked.toLocal();
    return local.year == day.year &&
        local.month == day.month &&
        local.day == day.day;
  }

  /// Manual position, set by dragging in Rearrange mode. Null means "not
  /// manually placed" — such notes sort by [updatedAt] ahead of any that
  /// have been (see [NoteRepository.listTimeline]), so a fresh capture still
  /// surfaces at the top rather than waiting at the bottom of a hand-ordered
  /// list it was never part of arranging.
  final int? sortOrder;

  /// How many files the note carries after its own — the `+3` on its card.
  /// Read with the note, never written through it: attachments are their
  /// own rows (`NoteAttachment`, docs/14-attachments.md).
  final int attachmentCount;

  bool get isDeleted => deletedAt != null;

  /// A file or video whose original filename is stored in [content].
  bool get hasNamedFile => type == NoteType.file || type == NoteType.video;

  String? get originalFilename => hasNamedFile ? content : null;

  /// A link note's target, or null on every other type.
  String? get linkUrl => type == NoteType.link ? content?.trim() : null;

  static final _checklistCache = Expando<List<ChecklistItem>>('checklistItems');

  /// A checklist note's items, parsed out of [content].
  ///
  /// Empty for every other type, so a caller can ask without checking first.
  List<ChecklistItem> get checklistItems {
    if (type != NoteType.checklist) return const [];
    final cached = _checklistCache[this];
    if (cached != null) return cached;
    final parsed = List<ChecklistItem>.unmodifiable(parseChecklist(content));
    _checklistCache[this] = parsed;
    return parsed;
  }

  bool get isImageMedia =>
      type == NoteType.photo ||
      (type == NoteType.file &&
          NexFileKinds.of(path: mediaUri, mimeType: mimeType) ==
              NexFileKind.image);

  bool get isAudioMedia =>
      type == NoteType.voice ||
      (type == NoteType.file &&
          NexFileKinds.of(path: mediaUri, mimeType: mimeType) ==
              NexFileKind.audio);

  /// Substance for text-only AI operations; a media filename is not content.
  String? get aiSourceText {
    if (isImageMedia) return _joinSearchable([ocrText]);
    if (isAudioMedia) return _joinSearchable([transcriptText]);
    return switch (type) {
      NoteType.text => _joinSearchable([content, caption]),
      NoteType.checklist => _joinSearchable([
        for (final item in checklistItems) item.text,
      ]),
      NoteType.link => _joinSearchable([content, linkExcerpt, caption]),
      NoteType.file ||
      NoteType.video => _joinSearchable([ocrText, transcriptText, caption]),
      _ => null,
    };
  }

  /// Text used for keyword search — original body or AI-derived text.
  String? get searchableDerivedText {
    switch (type) {
      case NoteType.text:
        return _joinSearchable([title, content, caption]);
      case NoteType.voice:
        return _joinSearchable([title, transcriptText, caption]);
      case NoteType.photo:
        return _joinSearchable([title, ocrText, caption]);
      case NoteType.file:
      case NoteType.video:
        return _joinSearchable([
          title,
          content,
          caption,
          ocrText,
          transcriptText,
        ]);
      // The markers are stripped: searching for "milk" should find a ticked
      // item, and nobody searches for "[x]".
      case NoteType.checklist:
        return _joinSearchable([
          title,
          for (final item in checklistItems) item.text,
          caption,
        ]);
      // The URL is searchable too — looking a bookmark up by its domain is
      // the most obvious way to go back to one.
      case NoteType.link:
        return _joinSearchable([title, content, linkExcerpt, caption]);
    }
  }

  static String? _joinSearchable(List<String?> parts) {
    final joined = parts
        .whereType<String>()
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .join(' ');
    return joined.isEmpty ? null : joined;
  }

  /// Text a card or the copy button shows as the note's own line: the
  /// caption once there is one, the AI-derived read of the media otherwise.
  ///
  /// Unlike [searchableDerivedText], this never joins the two — captioning a
  /// note is the user's own word on it, and it replaces the machine's
  /// reading on screen rather than sitting next to it. The transcript or OCR
  /// text stays reachable (and searchable) behind its own small copy icon;
  /// it just stops being the headline once someone has written one.
  ///
  /// A [title] outranks all of it — except on a link, where the title is the
  /// page's own name read off the web and a caption is the user's word on
  /// it, so the caption comes first there as it does everywhere else.
  String? get displayText {
    final named = title?.trim();
    if (type != NoteType.link && named != null && named.isNotEmpty) {
      return named;
    }
    switch (type) {
      case NoteType.text:
        return content;
      case NoteType.voice:
        return _firstNonEmpty([caption, transcriptText]);
      case NoteType.photo:
        return _firstNonEmpty([caption, ocrText]);
      case NoteType.file:
      case NoteType.video:
        return _firstNonEmpty([caption, content]);
      // The items themselves, in order, on one line — the card renders its own
      // ticked/unticked view, and this is what search results and screen
      // readers get.
      case NoteType.checklist:
        final items = checklistItems;
        return items.isEmpty
            ? null
            : items.map((item) => item.text).join(' · ');
      case NoteType.link:
        return _firstNonEmpty([caption, title, linkExcerpt, content]);
    }
  }

  /// Shared, bounded recognition for cards, glyphs and assistant context.
  /// Notes are immutable; dropping a timeline row also releases its cache.
  static final _snippetPreviews = Expando<({NexCodeSnippet? value})>();
  NexCodeSnippet? get snippetPreview {
    final source = content;
    if (type != NoteType.text || source == null) return null;
    return (_snippetPreviews[this] ??= (
      value: NexCodeSnippet.previewOf(source),
    )).value;
  }

  /// What Copy puts on the clipboard — from the hold menu, the selection bar
  /// and the note itself alike.
  ///
  /// The note's own words first: a text note's content, and on a photo,
  /// voice or file note the caption the person wrote, ahead of what a model
  /// read out of it. The OCR or transcript is copied only when there is no
  /// caption; it keeps its own copy button in the note's details.
  String? get copyText {
    // A snippet copies as code, not as the Markdown that stores it. The code
    // is returned untouched — no trim — because its indentation and its
    // trailing spaces are part of what the person wrote.
    if (type == NoteType.text) {
      final snippet = NexCodeSnippet.parse(content ?? '');
      if (snippet != null) {
        return snippet.code.trim().isEmpty ? null : snippet.code;
      }
    }
    return switch (type) {
      NoteType.text || NoteType.checklist => _firstNonEmpty([content]),
      NoteType.voice => _firstNonEmpty([caption, transcriptText]),
      NoteType.photo => _firstNonEmpty([caption, ocrText]),
      NoteType.file || NoteType.video => _firstNonEmpty([caption, content]),
      NoteType.link => _firstNonEmpty([content, caption]),
    };
  }

  static String? _firstNonEmpty(List<String?> parts) {
    for (final part in parts) {
      final text = part?.trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  Note copyWith({
    String? content,
    String? mediaUri,
    String? mediaHash,
    int? durationMs,
    String? transcriptText,
    String? ocrText,
    String? summaryText,
    String? caption,
    bool clearCaption = false,
    String? title,
    bool clearTitle = false,
    String? linkExcerpt,
    String? mimeType,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    int? rev,
    SyncState? syncState,
    List<Tag>? tags,
    DateTime? pinnedAt,
    String? emoji,
    bool clearEmoji = false,
    NoteCardCover? cardCover,
    bool clearCardCover = false,
    bool clearPinnedAt = false,
    DateTime? setAsideAt,
    DateTime? setAsideUntil,
    bool clearSetAside = false,
    DateTime? dueAt,
    bool clearDueAt = false,
    NoteRepeat? dueRepeat,
    bool? dueClears,
    DateTime? reminderAckedAt,
    int? sortOrder,
    bool clearSortOrder = false,
    int? attachmentCount,
  }) {
    return Note(
      id: id,
      type: type,
      content: content ?? this.content,
      mediaUri: mediaUri ?? this.mediaUri,
      mediaHash: mediaHash ?? this.mediaHash,
      durationMs: durationMs ?? this.durationMs,
      transcriptText: transcriptText ?? this.transcriptText,
      ocrText: ocrText ?? this.ocrText,
      summaryText: summaryText ?? this.summaryText,
      caption: clearCaption ? null : (caption ?? this.caption),
      title: clearTitle ? null : (title ?? this.title),
      linkExcerpt: linkExcerpt ?? this.linkExcerpt,
      mimeType: mimeType ?? this.mimeType,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      deviceId: deviceId,
      rev: rev ?? this.rev,
      syncState: syncState ?? this.syncState,
      tags: tags ?? this.tags,
      // The four that used to be missing.
      //
      // They are not optional extras on this type: [pinnedAt] and
      // [sortOrder] are what the timeline orders by, and [dueAt] with
      // [dueRepeat] is the whole of what the reminder scheduler reads. A copy
      // that dropped them silently reverted all four to their defaults — a
      // pinned note came back unpinned, a note with an alarm came back
      // without one, and nothing anywhere said so.
      //
      // Nothing reached that: every write in the repository goes through a
      // dedicated method (`pinNote`, `setDueAt`, `updateContent`,
      // `_bumpNote`), and `insert(Note)` is the only Note-taking write. So
      // this was latent rather than lost. It is closed here because the shape
      // of the failure is the bad one — it would have surfaced as "the
      // reminder disappeared", days later, with no error and no diff to
      // point at.
      pinnedAt: clearPinnedAt ? null : (pinnedAt ?? this.pinnedAt),
      emoji: clearEmoji ? null : emoji ?? this.emoji,
      cardCover: clearCardCover ? null : cardCover ?? this.cardCover,
      setAsideAt: clearSetAside ? null : (setAsideAt ?? this.setAsideAt),
      setAsideUntil: clearSetAside
          ? null
          : (setAsideUntil ?? this.setAsideUntil),
      dueAt: clearDueAt ? null : (dueAt ?? this.dueAt),
      dueRepeat: dueRepeat ?? this.dueRepeat,
      dueClears: dueClears ?? this.dueClears,
      reminderAckedAt: reminderAckedAt ?? this.reminderAckedAt,
      sortOrder: clearSortOrder ? null : (sortOrder ?? this.sortOrder),
      attachmentCount: attachmentCount ?? this.attachmentCount,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.wireName,
    'content': content,
    'media_uri': mediaUri,
    'media_hash': mediaHash,
    'duration_ms': durationMs,
    'transcript_text': transcriptText,
    'ocr_text': ocrText,
    'summary_text': summaryText,
    'caption': caption,
    'title': title,
    'link_excerpt': linkExcerpt,
    'mime_type': mimeType,
    'created_at': createdAt.toUtc().toIso8601String(),
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'device_id': deviceId,
    'rev': rev,
    'sync_state': syncState.wireName,
    'tags': tags.map((t) => t.toJson()).toList(),
  };

  factory Note.fromRow(
    Map<String, Object?> row, {
    List<Tag> tags = const [],
    int attachmentCount = 0,
  }) {
    return Note(
      id: row['id']! as String,
      type: NoteType.fromWire(row['type']! as String),
      content: row['content'] as String?,
      mediaUri: row['media_uri'] as String?,
      mediaHash: row['media_hash'] as String?,
      durationMs: row['duration_ms'] as int?,
      transcriptText: row['transcript_text'] as String?,
      ocrText: row['ocr_text'] as String?,
      summaryText: row['summary_text'] as String?,
      caption: row['caption'] as String?,
      title: row['title'] as String?,
      linkExcerpt: row['link_excerpt'] as String?,
      mimeType: row['mime_type'] as String?,
      createdAt: DateTime.parse(row['created_at']! as String).toUtc(),
      updatedAt: DateTime.parse(row['updated_at']! as String).toUtc(),
      deletedAt: (row['deleted_at'] as String?) != null
          ? DateTime.parse(row['deleted_at']! as String).toUtc()
          : null,
      deviceId: row['device_id']! as String,
      rev: row['rev']! as int,
      syncState: SyncState.fromWire(row['sync_state']! as String),
      tags: tags,
      emoji: row.containsKey('emoji')
          ? row['emoji'] as String?
          : (row['is_urgent'] == 1 || row['is_urgent'] == true
                ? NoteEmoji.fire
                : null),
      cardCover: row.containsKey('card_cover')
          ? NoteCardCover.decode(row['card_cover'])
          : null,
      dueAt: (row['due_at'] as String?) != null
          ? DateTime.parse(row['due_at']! as String).toUtc()
          : null,
      dueRepeat: NoteRepeat.fromWire(row['due_repeat'] as String?),
      dueClears: row['due_clears'] == 1 || row['due_clears'] == true,
      reminderAckedAt: (row['reminder_acked_at'] as String?) != null
          ? DateTime.parse(row['reminder_acked_at']! as String).toUtc()
          : null,
      pinnedAt: (row['pinned_at'] as String?) != null
          ? DateTime.parse(row['pinned_at']! as String).toUtc()
          : null,
      setAsideAt: (row['set_aside_at'] as String?) != null
          ? DateTime.parse(row['set_aside_at']! as String).toUtc()
          : null,
      setAsideUntil: (row['set_aside_until'] as String?) != null
          ? DateTime.parse(row['set_aside_until']! as String).toUtc()
          : null,
      sortOrder: row['sort_order'] as int?,
      attachmentCount: attachmentCount,
    );
  }
}

/// Whether two reads of the notes table say the same thing, new instances
/// notwithstanding.
///
/// A re-read always makes fresh [Note] objects, so `identical` is useless for
/// "did anything move": callers that repaint a list after a page above it
/// closes — the timeline's stream, the threads page, the archive — need a
/// content answer or they repaint identical rows mid pop-transition.
bool nexSameNotes(List<Note> before, List<Note> after) {
  if (before.length != after.length) return false;
  for (var i = 0; i < before.length; i++) {
    if (!nexSameNote(before[i], after[i])) return false;
  }
  return true;
}

/// Whether two [Note]s say the same thing to a reader.
///
/// Field by field, deliberately: AI enrichment (summary, transcript, OCR)
/// writes without bumping `rev` or `updatedAt`, and reminder, pin and
/// reaction metadata is local-only, so those columns cannot stand in for the
/// fields themselves. [syncState] is deliberately absent — nothing a card
/// or a collection row draws reads it.
bool nexSameNote(Note a, Note b) {
  if (identical(a, b)) return true;
  if (a.id != b.id ||
      a.type != b.type ||
      a.rev != b.rev ||
      a.updatedAt != b.updatedAt ||
      a.createdAt != b.createdAt ||
      a.deletedAt != b.deletedAt ||
      a.content != b.content ||
      a.caption != b.caption ||
      a.title != b.title ||
      a.linkExcerpt != b.linkExcerpt ||
      a.transcriptText != b.transcriptText ||
      a.ocrText != b.ocrText ||
      a.summaryText != b.summaryText ||
      a.mediaUri != b.mediaUri ||
      a.mediaHash != b.mediaHash ||
      a.durationMs != b.durationMs ||
      a.mimeType != b.mimeType ||
      a.pinnedAt != b.pinnedAt ||
      a.emoji != b.emoji ||
      a.cardCover != b.cardCover ||
      a.setAsideAt != b.setAsideAt ||
      a.setAsideUntil != b.setAsideUntil ||
      a.dueAt != b.dueAt ||
      a.dueRepeat != b.dueRepeat ||
      a.dueClears != b.dueClears ||
      a.reminderAckedAt != b.reminderAckedAt ||
      a.sortOrder != b.sortOrder ||
      a.attachmentCount != b.attachmentCount) {
    return false;
  }
  if (a.tags.length != b.tags.length) return false;
  for (var i = 0; i < a.tags.length; i++) {
    if (a.tags[i].id != b.tags[i].id ||
        a.tags[i].name != b.tags[i].name ||
        a.tags[i].color != b.tags[i].color) {
      return false;
    }
  }
  return true;
}

/// How often a reminder comes back.
///
/// Deliberately three, and deliberately these three. Android and iOS both
/// express a repeating alarm as "the same clock time, matching this
/// component" — the time of day, or the weekday and the time of day. Anything
/// outside that set has to be rescheduled by the app on every firing, which is
/// a promise this app cannot keep while it is not running.
///
/// That is why there is no "weekdays" here, tempting as it is: it is not one
/// alarm the OS can match, it is five, and five alarms per note is five things
/// to cancel, verify and keep in step. A wrong "every weekday" that quietly
/// fires once a week would be worse than not offering it.
enum NoteRepeat {
  once('once'),
  daily('daily'),
  weekly('weekly');

  const NoteRepeat(this.wireName);

  final String wireName;

  /// Unknown and missing values both read as [once].
  ///
  /// A row written by a newer version with a repeat this build does not know
  /// still gives a reminder that fires — once, at the time it says — rather
  /// than a parse failure that loses the note.
  static NoteRepeat fromWire(String? wire) => values.firstWhere(
    (value) => value.wireName == wire,
    orElse: () => NoteRepeat.once,
  );
}
