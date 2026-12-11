# Several attachments on one note

Status: **done: steps 1 to 4 in 1.99.70, the rest in 1.99.80.** Written at the
owner's request in 1.93.2 and approved in 1.93.3 with two changes from the
first draft:

- **The note's own file stays where it is.** It is not copied into the new
  table.
- **Sync of attachments waits for media sync (W1.3).**

What 1.99.70 has:

- the `note_attachments` table, its repository, reference counting in the
  trash purge and the sweep, export v3, and attachment files in the complete
  backup (step 1);
- **Attach** beside **Tag** on text, photo and file notes, and the
  **Attached** strip once a note has one: take a photo, choose several from
  the gallery, or choose a file; open, caption, and remove with Undo (steps 2
  to 4);
- several photos chosen while capturing: the first is the note, the rest are
  attached to it;
- the card's paperclip mark with the count, spoken by screen readers;
- **Share** sends the note's own file and every attachment.

1.99.80 finished it:

- **Multi-file share-in.** `SEND_MULTIPLE` is registered on the share
  window. Each file still travels alone through the share inbox, with its own
  acknowledgement; the files are tied by the first one's request id. The
  first becomes the note and the rest are attached to it. A repeated delivery
  is attached once (matched by hash), and if the first never became a note
  (refused as too large) the others become notes of their own.
- **Reordering.** Hold a tile and drag it. A hold released where it started
  opens the tile's menu, which also has **Move earlier** and **Move later**
  for a screen reader.
- **Text in attached photos.** When reading text in photos is on, a photo
  attached to a note is read in the background, and older ones are read by
  the enrichment backfill (`AttachmentTextReader`). The words go into the
  attachment's `ocr_text`, which the note's search row carries. Reading does
  not count as editing the note. An empty result is kept, so a photo with no
  words is not read again.

1.99.90 made it complete:

- **Gallery.** Every photo of a note — its own and each attached one — in
  one pager, with a position count and each photo's caption. A zoomed photo
  pans instead of turning the page.
- **Tiles that say what a file is.** A PDF by its first page and a video by
  a frame (both from the platform, cached), a voice clip by its length,
  other files by kind and extension; a photo's caption along its bottom.
  The strip's heading says how many files and how much room they take.
- **Voice clips.** Recorded with the voice note sheet, attached as
  `voice`, played in a sheet; transcribed in the background like attached
  photos are read (`AttachmentTextReader`), and searched with the note.
- **The menu.** Share or save one file on its own (a photo without its
  location), rename a file, make an attached photo the photo note's own
  (`promote`: the two swap, each keeping its caption and words; the note
  is embedded again), and take one out as a note of its own (`detach`: a
  photo, voice or file note sharing the same file, with its caption and
  words).
- **The card.** The reminder and the paperclip sit together at the end of the note's last line, the way a message's time sits at the end of its last line in a chat: a short note carries them on its one line, and a note that fills its lines fades out just before them (`_Tucked` in `packages/ui/lib/widgets/note_card_footnote.dart`). So they cost the card no line and no column. A checklist carries them at the end of its first row, since its last row ends in "+3"; a voice note's length joins them; an expanded card, which grows, keeps them on a line of their own under the note. Before: a column beside the words (too wide), a line under the words (cut off on a compact card, 1.99.93), and that line taking the words' last line (a line of the note lost, 1.99.94).

## Voice notes

Voice notes use the same attachment picker and strip as other notes. The
original recording is still the primary media. Checklists do not offer Attach.

## Inline readers and link notes (2.1.4)

Link notes now support the same Attach action as text/photo/file notes; the
existing attachment table, backup and search paths require no schema change.
PDF and video attachments open below their strip in the note detail sheet.
The note's own PDF or video opens inline too. External opening is always
available. Videos use Flutter's official video_player with platform decoders,
allocated only after Play, paused on cover/background, and disposed on close.
PDF pages use Android's existing PdfRenderer on the render worker, bounded to
three million pixels, with one current page and no retained renderer session.
The viewer supports page buttons, page seeking and zoom; it does not promise
PDF text selection, search, annotation or password entry. Unsupported/encrypted
files show a fallback instead of pretending to have rendered successfully.

## Current AI behavior (2.0.4–2.0.7)

Since 2.0.4, attachment media is read only by an explicit request, rather than
the background behavior described in the historical 1.x notes above.

Attachment image readings and transcripts appear in the note's AI workspace
below its content and tags, labelled by source and attachment position. Non-image
file text is labelled Extracted text. Copy applies to the selected result; Add to
caption is available only when the parent is not a text note. Hide/Show retains
existing output. An existing caption offers Cancel, Append
or Replace; replacement rejects concurrent caption edits. Reading an attachment
never changes its media or automatically writes its output into the caption.
Similar-note suggestions are temporarily paused.

The remaining sections preserve the accepted implementation plan and rationale.

## What is asked

- **A photo note can hold several photos.**
- **A file note can hold several files.**
- **A text note can carry a photo or a file.**

## Is it worth doing

Yes. "A note with a few photos" is one of the most common capture shapes:
- a receipt and its invoice;
- three angles of something broken;
- the pages of a document.

Today the user has to make one note per picture and tie them together with a
thread, which is the right tool for a story over time and the wrong one for
"these belong to each other".

It is not a small change. Every note holds **at most one media file** today:
the `media_uri`, `media_hash` and `duration_ms` columns on `notes`. That
assumption runs through every part of the app:

- capture;
- the card;
- the detail sheet;
- copy and share;
- search, through the OCR and transcript text;
- the export archive;
- the full backup;
- media garbage collection;
- sync's change tracking;
- the widget snapshot.

The design below keeps that assumption true for every existing note: no
existing row is rewritten, and no file moves.

## The shape

### Data

A new table. It is not more columns on `notes`, and not new note types:

```sql
CREATE TABLE note_attachments (
  id          TEXT PRIMARY KEY NOT NULL,   -- UUIDv7, like every row
  note_id     TEXT NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
  position    INTEGER NOT NULL,            -- 1 first; 0 is the note's own file
  kind        TEXT NOT NULL,               -- photo | voice | file
  media_uri   TEXT NOT NULL,
  media_hash  TEXT NOT NULL,               -- content address, as today
  mime_type   TEXT,
  duration_ms INTEGER,
  caption     TEXT,                        -- each picture can say what it is
  ocr_text    TEXT,                        -- derived text belongs to its file
  transcript_text TEXT,
  created_at  TEXT NOT NULL,
  updated_at  TEXT NOT NULL,
  deleted_at  TEXT,                        -- tombstone, for sync later
  device_id   TEXT NOT NULL,
  rev         INTEGER NOT NULL,
  sync_state  TEXT NOT NULL
);
CREATE INDEX idx_attachments_note ON note_attachments(note_id, position);
```

- **The note's type stays what it is.** A photo note with three photos is
  still a photo note, and a text note with a picture is still a text note.
  Types decide how a note reads, and attachments are what it carries.
- **The note's own file is attachment 0, where it already is.** Its
  `media_uri`, `media_hash`, caption, OCR and transcript stay on `notes`,
  written by the code that writes them today. The new table holds only the
  files *after* the first, from position 1. A text note has no file of its
  own, so its attachments all live in the table, also from position 1.

  This replaced the first draft, which copied every existing file into the
  table as attachment 0 and kept both copies in step. It is decided this way
  for three reasons:
  - **No migration.** The upgrade only creates an empty table, so no
    existing library is rewritten.
  - **One home per fact.** Nothing is stored twice, so nothing can drift.
  - **Older builds keep working.** An older build, or an export reader,
    sees exactly the first file it sees today.
- **Reading a note's files** is "the note's own file, if any, then the
  table's rows by position". One repository method answers it, and every
  screen asks that method instead of reading `media_uri` directly.
- **Content-addressed media stays as it is.** The same photo attached twice
  is still one file on disk, and garbage collection counts references across
  both `notes` and `note_attachments`.

### Sync and backup

- **The full backup needs no change for the rows.** It copies
  `nex.sqlite`, so the table rides along. The media it packs is chosen by
  reference, so that query gains the new table.
- **The export archive (v3) carries the table.** An older build importing a
  v3 archive takes the note's own file and says how many it left out.
- **Sync waits for media sync (W1.3).** Today's sync carries a note's text
  and tags and no files at all, nor captions, OCR or transcripts. Syncing
  attachment rows before their files would put on the other device a
  reference to a file it does not have.
  - The table is shaped for sync from the start: `rev`, `device_id`, a
    tombstone and `sync_state`, like `commitments` and `threads`.
  - When W1.3 lands, attachments join sync as their own rows. Removing one
    photo from a note is then one change, not an edit of the whole note.
  - At that point the merge rules (`spec/` and the conformance test) gain
    the table. A note deleted on one device and given an attachment on
    another follows the existing rule for tombstones.

### Search and AI

- Each attachment's caption, OCR and transcript text go into the note's FTS
  row and its embedding, so a word in the third photo finds the note.
- The assistant and the brief read the same joined text they read today.

### The interface

- **Capture:**
  - the photo capture gains "add another" before saving;
  - the system picker allows several photos;
  - sharing several images into Nex makes one note, not one per image;
  - the file picker and share-in allow several files.
- **Text note:** an "attach" action in the editor and in the detail sheet
  adds a photo or a file to the note.
- **Card:** the first picture, plus a small `+3` mark.
  - A text note with an attachment shows a paperclip and the count.
  - A file note shows the first file's name and the count.
- **Detail sheet:** a horizontal strip of attachments under the body. A tap
  opens one full screen (photos swipe), and a hold reorders or removes.
  Each item has its own caption and its own OCR or transcript copy button.
- **Copy and share:**
  - Copy follows today's rule: the note's own words first. A note with only
    pictures copies their captions, and then their OCR text.
  - Share sends every file plus the note's text, with metadata stripped from
    photos as today (SEC-08).
- **Widgets and the timeline widget:** the first attachment only, as today.

## Order of work

1. **Data first, behind no UI.** This step is the most sensitive, because it
   touches the database schema and the compatibility of backups. Review it
   with the owner before it starts. It covers:
   - the table, created empty;
   - repository methods, including "a note's files in order";
   - garbage-collection reference counting;
   - export v3, and the media the full backup packs.

   It ships with tests that open an older database, upgrade it, and
   round-trip it through backup and export.
2. **Several photos on a photo note:** capture, the card mark, the detail
   strip and share.
3. **Attachments on a text note.**
4. **Several files on a file note**, and multi-file share-in.
5. **Later:** voice clips as attachments, and per-attachment AI actions.

## What it deliberately does not do

- **Folders or nested notes.** An attachment is a file on a note, not a note
  of its own. If it needs its own tags or reminder, it should be its own note
  in a thread.
- **Mixing kinds as a new note type.** Type stays the reading mode, and
  attachments stay the payload.
