import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';

/// The asynchronous database surface the app talks to.
///
/// In production this is [NexDbWorker], which forwards every call to a
/// dedicated isolate. The interface exists so it is not the *only* option:
/// `flutter_test` runs test bodies inside a fake-async zone, where real isolate
/// port traffic never resolves and awaiting a worker reply hangs forever. Tests
/// supply an in-process implementation instead.
///
/// Everything here returns a Future even where an implementation could answer
/// synchronously — the contract is the isolate boundary, not any one backend.
abstract interface class NexDb {
  Future<FolderIndex> folderIndex({int homeLimit = 0});
  Future<List<Note>> folderContents(
    String id, {
    int limit = -1,
    int offset = 0,
    bool byType = false,
    String? first,
  });
  Future<FolderChange?> changeFolder(FolderChange change);
  Future<PlanEdit?> editPlan(PlanEdit edit);
  Future<List<Note>> timeline({int limit, int offset, String? tagId});
  Future<NexNudgeSnapshot> nudgeSnapshot();

  Future<List<Note>> loadMore({required int offset, int limit});

  Future<List<Note>> search(SearchFilters filters);

  Future<Note?> getById(String id);

  /// Which of [ids] are live notes, as one read — the batched form of the
  /// per-id `getById != null` the link-art sweep used to cross the isolate
  /// once per link with a picture, at every launch.
  Future<List<String>> existingNoteIds(
    List<String> ids, {
    bool includeDeleted = false,
  });

  Future<Map<String, String>> savedLinkIds(List<String> urls);
  Future<List<Note>> relatedArchiveNotes({
    required String title,
    required String excerpt,
    required String url,
    String? excludeId,
  });

  Future<Note?> captureText(String content);
  Future<Note?> captureShared(Map<String, String> payload);
  Future<LinkCaptureResult> captureLinkRequest(
    String requestId,
    String url, {
    String? caption,
    bool allowDuplicate = false,
    bool includeSetAside = false,
    String? initialTitle,
    String? initialExcerpt,
  });

  /// The note share [requestId] already became, or null if it never
  /// committed.
  Future<Note?> capturedFor(String requestId);

  /// Null when the list is empty, the same as an empty text capture.
  Future<Note?> captureChecklist(List<ChecklistItem> items);

  /// Reads another app's export at [path] and writes what it finds.
  ///
  /// Returns how many notes actually landed. Takes a path rather than parsed
  /// notes because the whole job — unzipping, parsing, inserting — belongs on
  /// the far side of the isolate port, and because notes are not primitives
  /// the port could carry anyway.
  /// [mediaDir] is where an export's photos are written. Passed rather than
  /// derived: the worker runs in its own isolate and has no path_provider.
  Future<int> importNotes(String path, {required String mediaDir});

  /// Null when what was pasted is not a usable URL.
  Future<Note?> captureLink(String url);

  Future<Note> captureVoice({
    required String mediaUri,
    required String mediaHash,
    required int durationMs,
  });

  Future<Note> capturePhoto({
    required String mediaUri,
    required String mediaHash,
  });

  Future<Note> captureFile({
    required String mediaUri,
    required String mediaHash,
    String? originalFilename,
    String? mimeType,
  });

  Future<void> updateNote(String id, String content);

  Future<void> convertMarkdown(
    String id,
    String text,
    String? uri,
    String? hash,
  );

  Future<void> updateImageMedia(String id, String mediaUri, String mediaHash);

  Future<void> deleteNote(String id);

  Future<void> undelete(String id);

  Future<void> setCaption(String id, String caption);

  Future<bool> appendCaption(String id, String text);

  Future<bool> replaceCaption(
    String id,
    String text, {
    required String? expectedCaption,
  });

  /// Null or empty clears the title.
  Future<void> setTitle(String id, String? title);

  /// The AI's read of a note, written straight in rather than derived from a
  /// note the enrichment pipeline owns — a link's summary comes from the page
  /// it points at, which only the UI isolate has fetched.
  Future<void> setSummaryText(String id, String text);

  /// Keeps [text] as [id]'s summary while its source text is still
  /// [source] — null for a note that has none, which is a link with no
  /// caption and no excerpt.
  Future<bool> saveSummaryIfCurrent(
    String id,
    String? source,
    String text, {
    bool ifEmpty = false,
  });

  /// Fetched link metadata. A null field is left alone rather than cleared;
  /// [keepTime] leaves the note's time, and its place, as they are.
  Future<void> setLinkMetadata(
    String id, {
    String? title,
    String? excerpt,
    bool keepTime = false,
    int? expectedRev,
  });

  Future<void> toggleChecklistItem(String id, int index);

  Future<bool> pinNote(String id);
  Future<void> setNoteEmoji(String id, String? emoji);
  Future<void> setNoteCardCover(String id, NoteCardCover? cover);

  Future<void> unpinNote(String id);

  Future<int> pinnedNoteCount();
  Future<Map<String, int>> libraryNoteCounts();
  Future<bool> hasUntaggedTimelineNotes();

  /// Whole-timeline counts per kind, tag and untagged, for the arranged home
  /// (2.7.0) — see `SqliteNoteRepository.timelineShelfCounts`.
  Future<Map<String, int>> timelineShelfCounts();

  /// Puts a note to one side: off the home timeline, still searchable. A null
  /// [until] means until it is brought back. False when the note is gone or
  /// [until] is not in the future.
  Future<bool> setAside(String id, {DateTime? until});

  Future<void> bringBack(String id);

  Future<List<Note>> listSetAside();

  Future<int> setAsideCount();

  /// Brings back every note whose return time has come; the ids returned are
  /// the ones that came back.
  Future<List<String>> releaseDueSetAside();

  Future<Tag> addTag({
    required String noteId,
    required String name,
    String? color,
  });

  Future<void> removeTag({required String noteId, required String tagId});

  /// Creates a tag that is not attached to any note yet. `upsertTag` is
  /// idempotent on name, so re-adding an existing tag returns it unchanged.
  Future<Tag> createTag(String name, {String? color});

  Future<List<Tag>> listTags();

  /* ------------------------------------------- recurring obligations */

  /// Every live commitment, soonest first.
  Future<List<NexCommitment>> listCommitments();

  /// Writes one, inserting or replacing by id.
  Future<NexCommitment> saveCommitment(NexCommitment commitment);

  /// Marks one met and rolls it forward. Null when there is no such one.
  Future<NexCommitment?> markCommitmentMet(String id, {DateTime? at});

  Future<void> deleteCommitment(String id);

  /* ------------------------------------------------------------ cycle */

  /// Every logged period, the earliest first.
  Future<List<CyclePeriod>> cyclePeriods();

  Future<CyclePeriod> cycleStartPeriod(DateTime day, {int closeAfter = 5});

  Future<void> cycleEndPeriod(String id, DateTime day);

  Future<void> cycleUpdatePeriod(String id, DateTime start, DateTime? end);

  Future<void> cycleDeletePeriod(String id);

  Future<List<CycleDayLog>> cycleDays(DateTime from, DateTime to);

  /// Saves a day's log, or forgets the day when it is empty.
  Future<void> cycleSaveDay(CycleDayLog log);

  /// Every period and logged day, gone.
  Future<void> cycleDeleteAll();

  /* ------------------------------------------------------ attachments */

  /// [noteId]'s attachments, in order — not its own file
  /// (docs/14-attachments.md).
  Future<List<NoteAttachment>> attachmentsFor(String noteId);

  /// A file already under the media root, put at the end of [noteId]'s
  /// attachments. Null when the note is not there.
  Future<NoteAttachment?> attachmentAdd(
    String noteId, {
    required AttachmentKind kind,
    required String mediaUri,
    required String mediaHash,
    String? name,
    String? mimeType,
    int? durationMs,
    String? caption,
  });

  /// Replaces one image without changing its identity, order or caption.
  /// False if removed or changed while the editor was open.
  Future<bool> attachmentUpdateImage(
    String id,
    String mediaUri,
    String mediaHash,
    String expectedMediaHash,
  );

  Future<void> attachmentRemove(String id);

  /// Undoes [attachmentRemove]. Whether there was one to put back.
  Future<bool> attachmentRestore(String id);

  Future<void> attachmentReorder(String noteId, List<String> orderedIds);

  Future<void> attachmentSetCaption(String id, String? caption);

  Future<void> attachmentSetOcr(String id, String? text);

  Future<void> attachmentSetTranscript(String id, String? text);

  /// Reads the words in an attached photo, when reading text in photos is
  /// on. Whether it learned anything.
  Future<bool> attachmentReadText(String id, {bool refresh = false});

  Future<void> attachmentRename(String id, String? name);

  /// Makes an attachment a note of its own; the new note, or null.
  Future<Note?> attachmentDetach(String id);

  /// Makes an attached photo its photo note's own; whether it could.
  Future<bool> attachmentPromote(String id);

  /* ---------------------------------------------------------- modules */

  /// Every record [module] saved under [kind], the newest first — see
  /// SqliteModuleRecordRepository.
  Future<List<ModuleRecord>> moduleRecords(String module, String kind);

  Future<ModuleRecord?> moduleRecord(String module, String kind, String id);

  Future<ModuleRecord> modulePut(
    String module,
    String kind,
    String id,
    Map<String, Object?> body,
  );

  Future<void> moduleDelete(String module, String kind, String id);

  /// Deletes several of [module]'s records in one storage transaction:
  /// either every one is gone, or none is — what a module's Undo runs in
  /// place of the journal it used to keep.
  Future<void> moduleDeleteMany(
    String module,
    List<({String kind, String id})> records,
  );

  /// Everything [module] saved, gone. Resolves to how many records went.
  Future<int> moduleDeleteAll(String module);

  /* -------------------------------------------------- scheduled notes */

  /// Takes the live text note [noteId] out of the library until
  /// [releaseAt] — see [ScheduledNote]. Null when it cannot be scheduled.
  Future<ScheduledNote?> scheduleNote(String noteId, DateTime releaseAt);

  /// Everything waiting, the soonest first.
  Future<List<ScheduledNote>> scheduledNotes();

  /// Puts every note whose time has come on the timeline.
  Future<List<Note>> releaseDueNotes(DateTime now);

  /// Delivers one now, whatever its time.
  Future<Note?> releaseScheduledNow(String id, DateTime now);

  Future<bool> rescheduleNote(String id, DateTime releaseAt);

  /// Throws a waiting note away for good.
  Future<void> discardScheduled(String id);

  /* ---------------------------------------------------------- threads */

  /// Every live thread, the most recently active first (W5.3).
  Future<List<NoteThread>> listThreads();

  /// The live threads a note is in.
  Future<List<NoteThread>> threadsForNote(String noteId);

  /// A thread's live notes, oldest first.
  Future<List<Note>> threadNotes(String threadId);

  Future<NoteThread> createThread(String name, {List<String> noteIds});

  Future<void> renameThread(String threadId, String name);

  /// Deletes the thread; its notes are untouched.
  Future<void> deleteThread(String threadId);

  Future<void> addToThread(String threadId, String noteId);

  Future<void> removeFromThread(String threadId, String noteId);

  /// What to offer right after [noteId] was captured, or null.
  Future<ThreadSuggestion?> suggestThread(String noteId);

  Future<void> setTagColor({required String tagId, String? color});

  Future<void> setDueAt(
    String noteId,
    DateTime? when, {
    NoteRepeat repeat,
    bool clears,
  });

  /// Records that **Done** was pressed for [id]'s reminder at [at].
  ///
  /// Durable, unlike the preference hand-off written by the isolate behind
  /// the notification's button: the daily nudge reads this, and the answer
  /// survives the timeline consuming that hand-off.
  Future<void> markReminderAcked(String id, DateTime at);

  Future<List<Note>> upcomingReminders({int limit});

  Future<List<Note>> planNotes(DateTime from, DateTime until);

  /// The daily brief's candidate set, read from the library itself: every
  /// note that can be waiting plus the newest ordinary prose — see
  /// `NoteRepository.listBriefCandidates`.
  Future<List<Note>> briefCandidates();

  /// Pairs among [noteIds] whose stored embeddings say they are about one
  /// subject — see `NoteRepository.similarNotePairs`.
  Future<List<({String a, String b, double score})>> briefSemanticPairs(
    List<String> noteIds,
  );

  Future<void> backup(
    String backupDir, {
    required String mediaDir,
    bool allowMissingMedia = false,
  });

  Future<String> exportArchive({
    required String outputPath,
    required String mediaRoot,
  });

  Future<ImportResult> importArchive({
    required String archivePath,
    required String mediaRoot,
  });

  Future<LibraryShelfCounts> libraryShelfCounts();
  Future<List<Note>> deletedNotes({int limit});

  /// Whether a sync server is paired decides what a purge may take: with
  /// one, a trashed note stays until the server has acknowledged its
  /// deletion (see `LibraryMaintenance`), because nothing can otherwise
  /// stop the next pull putting the note right back. Without one there is
  /// nobody to put it back, and the purge is unconditional.
  Future<void> purgeDeletedBefore(
    DateTime cutoff, {
    bool syncConfigured = false,
    bool textOnly = false,
  });

  /// Deletes attachment files no note points at any more, and answers how
  /// many went. See `LibraryMaintenance.sweepOrphanMedia`.
  Future<int> sweepOrphanMedia();

  /// Permanently removes one trashed note, under the same
  /// `syncConfigured` rule as [purgeDeletedBefore].
  Future<bool> purgeNote(
    String id, {
    bool syncConfigured = false,
    bool textOnly = false,
  });

  /// Empties the trash, under the same `syncConfigured` rule as
  /// [purgeDeletedBefore].
  Future<void> purgeAllDeleted({
    bool syncConfigured = false,
    bool textOnly = false,
  });

  Future<List<TagUsage>> tagUsage({bool timelineOnly = false});

  Future<void> renameTag(String id, String name);

  Future<void> mergeTag({required String sourceId, required String targetId});

  Future<void> deleteTag(String id);

  Future<Note?> nearestMiss(String query);

  Future<StorageSnapshot> storage({
    required String dbPath,
    required String mediaDir,
    required String backupDir,
  });

  Future<void> enrichNote(String noteId);

  Future<String?> readMediaOnDemand(String noteId);

  /// Indexes existing text; never uploads unread photos or recordings.
  Future<int> backfillEnrichment({int limit});

  /// Embeds up to [limit] notes that have no vector yet, and answers how
  /// many. Only the vectors — what a new vector space needs back.
  Future<int> backfillEmbeddings({int limit});

  Future<List<TagSuggestion>> suggestTags(String noteId);

  Future<Summary?> summarizeOnDemand(String noteId);

  Future<List<SemanticHit>> relatedNotes(String noteId, {int limit});

  /// Notes ranked by embedding similarity to [query], meaning-based rather
  /// than keyword-based. Empty whenever the capability is off or no provider
  /// is configured to embed with — see [EnrichmentService.semanticSearch].
  Future<List<SemanticHit>> semanticSearch(String query, {int limit});

  /// Whether semantic search has both its capability enabled and a usable
  /// embedding source (custom adapter, cloud provider, or local model).
  bool get semanticSearchEnabled;

  /// One ranked list: the keyword matches for [filters] fused with what a
  /// meaning search finds for its query (W2.2). Waits on the provider for
  /// the query's embedding; without one it is the keyword ranking alone.
  /// Returns null when semantic search produced no hits, so callers can keep
  /// the already-ranked keyword results without re-serializing them.
  Future<List<Note>?> fusedSearch(SearchFilters filters);

  Future<void> cancelSemanticSearch();

  Future<void> setAiCapabilities(AiCapabilities capabilities);

  /// Points the enrichment service at a provider.
  ///
  /// Takes the configuration rather than a built adapter: the adapter owns an
  /// HTTP client, which cannot be sent across the isolate boundary, so the
  /// worker constructs it on its own side.
  Future<void> setAiProvider(Map<String, String> config);

  /// Puts every vector — notes, searches, related notes — on the on-device
  /// search model at [modelPath], or hands them back to the provider when
  /// null. Switching throws the old vectors away; [backfillEmbeddings]
  /// brings them back.
  Future<void> setLocalEmbedder(String? modelPath);

  Future<SyncResult> sync({
    required String baseUrl,
    String? bearerToken,
    String? pairedDeviceId,
  });

  /// Whether the sync outbox holds any pending note or tag — the auto-sync
  /// scheduler's cheap check, so an idle library never pays for a cycle.
  Future<bool> pendingSyncWork({bool textOnly = false});

  Future<void> close();
}
