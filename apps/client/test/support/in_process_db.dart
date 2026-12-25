import 'dart:io';

import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/local_embedder.dart';
import 'package:nex_client/platform/nex_db.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;

/// A [NexDb] that runs the real storage stack on the calling isolate.
///
/// `flutter_test` executes test bodies inside a fake-async zone. Real isolate
/// port traffic never resolves there, so awaiting a [NexDbWorker] reply hangs
/// forever — which is exactly what the smoke suite did: all 27 cases reported
/// "did not complete".
///
/// This runs the same repository, the same domain services and the same
/// `LibraryMaintenance` as the worker, just without the isolate hop. What it
/// deliberately does not cover is the hop itself — the isolate's own behaviour
/// is the worker's concern, and that is what the integration suites exercise.
class InProcessDb implements NexDb {
  InProcessDb({
    required this.dbPath,
    required this.deviceId,
    this.readDelay,
    this.captureDelay,
    AIAdapter? adapter,
  }) : _db = NexDatabase.open(dbPath) {
    _repo = SqliteNoteRepository(_db, localDeviceId: deviceId);
    _capture = CaptureService(_repo, deviceId: deviceId);
    _tags = TagService(_repo);
    _search = SearchService(_repo);
    _commitments = SqliteCommitmentRepository(_db, localDeviceId: deviceId);
    _threads = SqliteThreadRepository(_db, _repo, localDeviceId: deviceId);
    _scheduled = SqliteScheduledNoteRepository(_db, _repo);
    _cycle = SqliteCycleRepository(_db);
    _modules = SqliteModuleRecordRepository(_db);
    // Same composition as the real worker: the purge paths only delete
    // attachment files they can prove live under the media directory.
    _maintenance = LibraryMaintenance(
      _repo,
      mediaRoot: p.join(p.dirname(dbPath), 'media'),
    );
    _enrichment = EnrichmentService(
      repo: _repo,
      adapter: adapter ?? const NullAIAdapter(),
      // Named, now that the default is nothing.
      //
      // This double stands in for the real worker, which is handed its
      // capabilities in its boot message; the tests that care about one being
      // off call `setAiCapabilities` themselves. Inheriting "all six" from an
      // omitted argument is exactly the fail-open this constructor's default
      // was changed to stop, so the harness says what it wants out loud.
      capabilities: AiCapabilities.allOn,
    );
    _hasCustomAdapter = adapter != null && adapter.runtimeType != NullAIAdapter;
  }

  bool _semanticCap = true;
  bool _hasCustomAdapter = false;
  bool _hasUsableProvider = false;
  bool _hasLocalEmbedder = false;

  @override
  bool get semanticSearchEnabled =>
      _semanticCap &&
      (_hasCustomAdapter || _hasUsableProvider || _hasLocalEmbedder);

  final String dbPath;
  final String deviceId;

  /// Makes the timeline read take measurable time.
  ///
  /// The real worker crosses an isolate; this one answers within a microtask,
  /// which makes the "not loaded yet" state impossible to observe from a test.
  /// That state is the whole point of the timeline's tri-state, since treating
  /// it as "empty" is what flashed the onboarding screen on every cold launch.
  final Duration? readDelay;

  /// Holds a text capture open, so the window between the first keystroke and
  /// the id coming back is long enough for a test to type into.
  ///
  /// The same reason as [readDelay] pointed at the write side. In production
  /// that window is an isolate round trip behind a one-command-at-a-time
  /// queue; here every call resolves on the next microtask, which makes the
  /// state the capture sheet has to survive — "a note is being created and
  /// has no id yet" — unobservable without this.
  final Duration? captureDelay;

  final NexDatabase _db;
  late final SqliteNoteRepository _repo;
  late final CaptureService _capture;
  late final TagService _tags;
  late final SqliteCommitmentRepository _commitments;
  late final SqliteThreadRepository _threads;
  late final SqliteScheduledNoteRepository _scheduled;
  late final SqliteCycleRepository _cycle;
  late final SqliteModuleRecordRepository _modules;
  late final SqliteAttachmentRepository _attachments =
      SqliteAttachmentRepository(_repo, localDeviceId: 'test-device');
  late final SearchService _search;
  late final LibraryMaintenance _maintenance;
  late final EnrichmentService _enrichment;

  bool _closed = false;

  /// How many times the whole timeline window has been read.
  int timelineReads = 0;

  @override
  Future<List<Note>> timeline({
    int limit = 200,
    int offset = 0,
    String? tagId,
  }) async {
    timelineReads++;
    if (readDelay != null) await Future<void>.delayed(readDelay!);
    return _search.timeline(limit: limit, offset: offset, tagId: tagId);
  }

  @override
  Future<List<Note>> loadMore({required int offset, int limit = 50}) async =>
      _search.timeline(limit: limit, offset: offset);

  @override
  Future<List<Note>> search(SearchFilters filters) async =>
      _search.search(filters);

  /// How many times a note has been read back, so a test can tell a write
  /// that re-armed a reminder (which reads the note) from one that did not.
  int noteReads = 0;

  @override
  Future<Note?> getById(String id) async {
    noteReads++;
    return _repo.getById(id);
  }

  @override
  Future<List<String>> existingNoteIds(
    List<String> ids, {
    bool includeDeleted = false,
  }) async => _repo.existingNoteIds(ids, includeDeleted: includeDeleted);

  @override
  Future<Map<String, String>> savedLinkIds(List<String> urls) async =>
      _repo.savedLinkIds(urls, includeSetAside: true);

  @override
  Future<List<Note>> relatedArchiveNotes({
    required String title,
    required String excerpt,
    required String url,
    String? excludeId,
  }) async => _repo.relatedArchiveNotes(
    title: title,
    excerpt: excerpt,
    url: url,
    excludeId: excludeId,
  );

  @override
  Future<Note?> captureShared(Map<String, String> payload) async {
    if (captureDelay != null) await Future<void>.delayed(captureDelay!);
    if (failSharedReplies > 0) {
      // The commit lands; the reply does not. This is the shape a lost
      // isolate response takes in production, and what the capture
      // receipts exist for: a retry must find the note the commit already
      // made rather than make a second one.
      failSharedReplies--;
      _repo.captureShared(payload);
      throw StateError('reply lost by the test');
    }
    return _repo.captureShared(payload);
  }

  @override
  Future<LinkCaptureResult> captureLinkRequest(
    String requestId,
    String url, {
    String? caption,
    bool allowDuplicate = false,
    bool includeSetAside = false,
    String? initialTitle,
    String? initialExcerpt,
  }) async {
    if (captureDelay != null) await Future<void>.delayed(captureDelay!);
    final result = _repo.captureLinkRequest(
      requestId,
      url,
      caption: caption,
      allowDuplicate: allowDuplicate,
      includeSetAside: includeSetAside,
      initialTitle: initialTitle,
      initialExcerpt: initialExcerpt,
    );
    if (failSharedReplies > 0 && result.created) {
      failSharedReplies--;
      throw StateError('reply lost by the test');
    }
    return result;
  }

  @override
  Future<Note?> capturedFor(String requestId) async =>
      _repo.capturedFor(requestId);

  @override
  Future<Note?> captureText(String content) async {
    if (captureDelay != null) await Future<void>.delayed(captureDelay!);
    return _capture.submitTextCapture(content);
  }

  @override
  Future<Note?> captureChecklist(List<ChecklistItem> items) async =>
      _capture.submitChecklistCapture(items);

  @override
  Future<int> importNotes(String path, {required String mediaDir}) async {
    final read = NoteImportArchive.read(
      File(path),
      mediaInto: Directory(mediaDir),
    );
    return _capture
        .importNotes(read.notes, mediaFor: NoteImportArchive.mediaPathFor)
        .length;
  }

  @override
  Future<Note?> captureLink(String url) async =>
      _capture.submitLinkCapture(url);

  @override
  Future<Note> captureVoice({
    required String mediaUri,
    required String mediaHash,
    required int durationMs,
  }) async => _capture.submitVoiceCapture(
    mediaUri: mediaUri,
    mediaHash: mediaHash,
    durationMs: durationMs,
  );

  @override
  Future<Note> capturePhoto({
    required String mediaUri,
    required String mediaHash,
  }) async =>
      _capture.submitPhotoCapture(mediaUri: mediaUri, mediaHash: mediaHash);

  @override
  Future<Note> captureFile({
    required String mediaUri,
    required String mediaHash,
    String? originalFilename,
    String? mimeType,
  }) async => _capture.submitFileCapture(
    mediaUri: mediaUri,
    mediaHash: mediaHash,
    originalFilename: originalFilename,
    mimeType: mimeType,
  );

  @override
  Future<void> updateNote(String id, String content) async {
    if (failUpdates > 0) {
      failUpdates--;
      throw StateError('update refused by the test');
    }
    _repo.updateContent(id, content);
  }

  @override
  Future<void> convertMarkdown(
    String id,
    String text,
    String? uri,
    String? hash,
  ) async => _repo.convertMarkdown(id, text, uri, hash);

  @override
  Future<void> updateImageMedia(
    String id,
    String mediaUri,
    String mediaHash,
  ) async => _repo.updateImageMedia(id, mediaUri, mediaHash);

  /// How many of the next [updateNote] calls throw instead of writing — the
  /// full disk, or the worker that has gone, that the capture sheet used to
  /// treat as saved.
  int failUpdates = 0;
  int failReminders = 0;

  /// How many of the next [captureShared] calls commit and then throw —
  /// the reply the sheet never heard, after the note it already made.
  int failSharedReplies = 0;

  @override
  Future<void> deleteNote(String id) async => _repo.softDelete(id);

  @override
  Future<void> undelete(String id) async => _repo.undelete(id);

  @override
  Future<bool> appendCaption(String id, String text) async =>
      _repo.appendCaption(id, text);

  @override
  Future<bool> replaceCaption(
    String id,
    String text, {
    required String? expectedCaption,
  }) async => _repo.replaceCaption(id, text, expectedCaption: expectedCaption);

  @override
  Future<void> setCaption(String id, String caption) async =>
      _repo.setCaption(id, caption);

  @override
  Future<void> setTitle(String id, String? title) async =>
      _repo.setTitle(id, title);

  @override
  Future<void> setSummaryText(String id, String text) async =>
      _repo.setSummaryText(id, text);

  @override
  Future<bool> saveSummaryIfCurrent(
    String id,
    String? source,
    String text, {
    bool ifEmpty = false,
  }) async => _repo.saveSummaryIfCurrent(id, source, text, ifEmpty: ifEmpty);

  @override
  Future<void> setLinkMetadata(
    String id, {
    String? title,
    String? excerpt,
    bool keepTime = false,
    int? expectedRev,
  }) async => _repo.setLinkMetadata(
    id,
    title: title,
    excerpt: excerpt,
    keepTime: keepTime,
    expectedRev: expectedRev,
  );

  @override
  Future<void> toggleChecklistItem(String id, int index) async =>
      _repo.toggleChecklistItem(id, index);

  @override
  Future<bool> pinNote(String id) async => _repo.pinNote(id);

  @override
  Future<NexNudgeSnapshot> nudgeSnapshot() async =>
      _repo.nudgeSnapshot(_commitments.list());

  @override
  Future<void> setNoteEmoji(String id, String? emoji) async =>
      _repo.setNoteEmoji(id, emoji);

  @override
  Future<void> setNoteCardCover(String id, NoteCardCover? cover) async =>
      _repo.setNoteCardCover(id, cover);

  @override
  Future<void> unpinNote(String id) async => _repo.unpinNote(id);

  @override
  Future<int> pinnedNoteCount() async => _repo.pinnedNoteCount();

  @override
  Future<Map<String, int>> libraryNoteCounts() async =>
      _repo.libraryNoteCounts();

  @override
  Future<bool> hasUntaggedTimelineNotes() async =>
      _repo.hasUntaggedTimelineNotes();

  @override
  Future<bool> pendingSyncWork({bool textOnly = false}) async =>
      _repo.hasPendingSyncWork(textOnly: textOnly);

  @override
  Future<Map<String, int>> timelineShelfCounts() async =>
      _repo.timelineShelfCounts();

  @override
  Future<bool> setAside(String id, {DateTime? until}) async =>
      _repo.setAside(id, until: until);

  @override
  Future<void> bringBack(String id) async => _repo.bringBack(id);

  @override
  Future<List<Note>> listSetAside() async => _repo.listSetAside();

  @override
  Future<int> setAsideCount() async => _repo.setAsideCount();

  @override
  Future<List<String>> releaseDueSetAside() async => _repo.releaseDueSetAside();

  @override
  Future<Tag> addTag({
    required String noteId,
    required String name,
    String? color,
  }) async => _tags.addTag(noteId: noteId, name: name, color: color);

  @override
  Future<void> removeTag({
    required String noteId,
    required String tagId,
  }) async => _tags.removeTag(noteId: noteId, tagId: tagId);

  @override
  Future<Tag> createTag(String name, {String? color}) async =>
      _repo.upsertTag(name: name, color: color);

  @override
  Future<List<Tag>> listTags() async => _tags.listTags();

  // The real repository against the real table, not a stub: the arithmetic
  // these exercise is the point of having them, and a fake that stored a list
  // would test nothing.
  @override
  Future<List<NexCommitment>> listCommitments() async => _commitments.list();

  @override
  Future<NexCommitment> saveCommitment(NexCommitment commitment) async =>
      _commitments.save(commitment);

  @override
  Future<NexCommitment?> markCommitmentMet(String id, {DateTime? at}) async =>
      _commitments.markMet(id, at: at);

  @override
  Future<void> deleteCommitment(String id) async => _commitments.delete(id);

  @override
  Future<List<CyclePeriod>> cyclePeriods() async => _cycle.periods();

  @override
  Future<CyclePeriod> cycleStartPeriod(
    DateTime day, {
    int closeAfter = 5,
  }) async => _cycle.startPeriod(day, closeAfter: closeAfter);

  @override
  Future<void> cycleEndPeriod(String id, DateTime day) async =>
      _cycle.endPeriod(id, day);

  @override
  Future<void> cycleUpdatePeriod(
    String id,
    DateTime start,
    DateTime? end,
  ) async => _cycle.updatePeriod(id, start, end);

  @override
  Future<void> cycleDeletePeriod(String id) async => _cycle.deletePeriod(id);

  @override
  Future<List<CycleDayLog>> cycleDays(DateTime from, DateTime to) async =>
      _cycle.days(from, to);

  @override
  Future<void> cycleSaveDay(CycleDayLog log) async => _cycle.saveDay(log);

  @override
  Future<void> cycleDeleteAll() async => _cycle.deleteAll();

  @override
  Future<List<NoteAttachment>> attachmentsFor(String noteId) async =>
      _attachments.forNote(noteId);

  @override
  Future<NoteAttachment?> attachmentAdd(
    String noteId, {
    required AttachmentKind kind,
    required String mediaUri,
    required String mediaHash,
    String? name,
    String? mimeType,
    int? durationMs,
    String? caption,
  }) async => _attachments.add(
    noteId,
    kind: kind,
    mediaUri: mediaUri,
    mediaHash: mediaHash,
    name: name,
    mimeType: mimeType,
    durationMs: durationMs,
    caption: caption,
  );

  @override
  Future<bool> attachmentUpdateImage(
    String id,
    String mediaUri,
    String mediaHash,
    String expectedMediaHash,
  ) async => _attachments.updateImageMedia(
    id,
    mediaUri,
    mediaHash,
    expectedMediaHash: expectedMediaHash,
  );

  @override
  Future<void> attachmentRemove(String id) async => _attachments.remove(id);

  @override
  Future<bool> attachmentRestore(String id) async => _attachments.restore(id);

  @override
  Future<void> attachmentReorder(
    String noteId,
    List<String> orderedIds,
  ) async => _attachments.reorder(noteId, orderedIds);

  @override
  Future<void> attachmentSetCaption(String id, String? caption) async =>
      _attachments.setCaption(id, caption);

  @override
  Future<void> attachmentSetOcr(String id, String? text) async =>
      _attachments.setOcrText(id, text);

  late final _attachmentText = AttachmentTextReader(_attachments, _enrichment);

  @override
  Future<bool> attachmentReadText(String id, {bool refresh = false}) =>
      _attachmentText.read(id, refresh: refresh);

  @override
  Future<void> attachmentRename(String id, String? name) async =>
      _attachments.rename(id, name);

  @override
  Future<Note?> attachmentDetach(String id) async => _attachments.detach(id);

  @override
  Future<bool> attachmentPromote(String id) async => _attachments.promote(id);

  @override
  Future<List<ModuleRecord>> moduleRecords(String module, String kind) async {
    moduleRecordsCalls.add('$module/$kind');
    return _modules.list(module, kind);
  }

  @override
  Future<ModuleRecord?> moduleRecord(
    String module,
    String kind,
    String id,
  ) async => _modules.get(module, kind, id);

  @override
  Future<ModuleRecord> modulePut(
    String module,
    String kind,
    String id,
    Map<String, Object?> body,
  ) async => _modules.put(module, kind, id, body);

  @override
  Future<void> moduleDelete(String module, String kind, String id) async {
    _modules.delete(module, kind, id);
  }

  /// Calls this test has seen, as 'module/kind' — what the scoped reminder
  /// reconciliation reads, so a test can tell one module's business from
  /// every module's.
  final moduleRecordsCalls = <String>[];

  /// How many of the next [failModuleDeleteMany] bulk deletes throw after
  /// touching nothing — the worker that has gone, mid-Undo.
  int failModuleDeleteMany = 0;

  @override
  Future<void> moduleDeleteMany(
    String module,
    List<({String kind, String id})> records,
  ) async {
    if (failModuleDeleteMany > 0) {
      failModuleDeleteMany--;
      throw StateError('bulk delete refused by the test');
    }
    _modules.deleteMany(module, records);
  }

  /// How many of the next [failModuleDeleteAll] module wipes throw before
  /// deleting anything.
  int failModuleDeleteAll = 0;

  @override
  Future<int> moduleDeleteAll(String module) async {
    if (failModuleDeleteAll > 0) {
      failModuleDeleteAll--;
      throw StateError('module wipe refused by the test');
    }
    return _modules.deleteAll(module);
  }

  @override
  Future<ScheduledNote?> scheduleNote(
    String noteId,
    DateTime releaseAt,
  ) async => _scheduled.schedule(noteId, releaseAt);

  @override
  Future<List<ScheduledNote>> scheduledNotes() async => _scheduled.pending();

  @override
  Future<List<Note>> releaseDueNotes(DateTime now) async =>
      _scheduled.releaseDue(now);

  @override
  Future<Note?> releaseScheduledNow(String id, DateTime now) async =>
      _scheduled.releaseNow(id, now);

  @override
  Future<bool> rescheduleNote(String id, DateTime releaseAt) async =>
      _scheduled.reschedule(id, releaseAt);

  @override
  Future<void> discardScheduled(String id) async => _scheduled.discard(id);

  @override
  Future<List<NoteThread>> listThreads() async => _threads.list();

  @override
  Future<List<NoteThread>> threadsForNote(String noteId) async =>
      _threads.forNote(noteId);

  @override
  Future<List<Note>> threadNotes(String threadId) async =>
      _threads.notes(threadId);

  @override
  Future<NoteThread> createThread(
    String name, {
    List<String> noteIds = const [],
  }) async => _threads.create(name, noteIds: noteIds);

  @override
  Future<void> renameThread(String threadId, String name) async =>
      _threads.rename(threadId, name);

  @override
  Future<void> deleteThread(String threadId) async => _threads.delete(threadId);

  @override
  Future<void> addToThread(String threadId, String noteId) async =>
      _threads.add(threadId, noteId);

  @override
  Future<void> removeFromThread(String threadId, String noteId) async =>
      _threads.remove(threadId, noteId);

  @override
  Future<ThreadSuggestion?> suggestThread(String noteId) async =>
      _threads.suggest(noteId);

  @override
  Future<void> setTagColor({required String tagId, String? color}) async =>
      _tags.setColor(tagId: tagId, color: color);

  @override
  Future<void> setDueAt(
    String noteId,
    DateTime? when, {
    NoteRepeat repeat = NoteRepeat.once,
    bool clears = false,
  }) async {
    if (failReminders > 0) {
      failReminders--;
      throw StateError('reminder write refused by the test');
    }
    _repo.setDueAt(noteId, when, repeat: repeat, clears: clears);
  }

  @override
  Future<void> markReminderAcked(String id, DateTime at) async =>
      _repo.markReminderAcked(id, at);

  @override
  Future<List<Note>> upcomingReminders({int limit = 200}) async =>
      _repo.listUpcomingReminders(limit: limit);

  @override
  Future<List<Note>> planNotes(DateTime from, DateTime until) async =>
      _repo.listPlanNotes(from, until);

  @override
  Future<List<Note>> briefCandidates() async => _repo.listBriefCandidates();

  @override
  Future<List<({String a, String b, double score})>> briefSemanticPairs(
    List<String> noteIds,
  ) async => _repo.similarNotePairs(noteIds);

  @override
  Future<void> backup(
    String backupDir, {
    required String mediaDir,
    bool allowMissingMedia = false,
  }) async => _repo.backup(
    backupDir,
    mediaDir: mediaDir,
    allowMissingMedia: allowMissingMedia,
  );

  @override
  Future<String> exportArchive({
    required String outputPath,
    required String mediaRoot,
  }) async => (await _repo.exportArchive(
    outputPath: outputPath,
    mediaRoot: mediaRoot,
  )).path;

  @override
  Future<ImportResult> importArchive({
    required String archivePath,
    required String mediaRoot,
  }) =>
      _repo.importArchive(archiveFile: File(archivePath), mediaRoot: mediaRoot);

  @override
  Future<LibraryShelfCounts> libraryShelfCounts() async =>
      _maintenance.shelfCounts();

  @override
  Future<List<Note>> deletedNotes({int limit = 200}) async =>
      _maintenance.deletedNotes(limit: limit);

  @override
  Future<void> purgeDeletedBefore(
    DateTime cutoff, {
    bool syncConfigured = false,
    bool textOnly = false,
  }) async => _maintenance.purgeDeletedBefore(
    cutoff,
    syncConfigured: syncConfigured,
    textOnly: textOnly,
  );

  @override
  Future<int> sweepOrphanMedia() async => _maintenance.sweepOrphanMedia();

  @override
  Future<bool> purgeNote(
    String id, {
    bool syncConfigured = false,
    bool textOnly = false,
  }) async => _maintenance.purgeNote(
    id,
    syncConfigured: syncConfigured,
    textOnly: textOnly,
  );

  @override
  Future<void> purgeAllDeleted({
    bool syncConfigured = false,
    bool textOnly = false,
  }) async => _maintenance.purgeAllDeleted(
    syncConfigured: syncConfigured,
    textOnly: textOnly,
  );

  @override
  Future<List<TagUsage>> tagUsage({bool timelineOnly = false}) async =>
      _maintenance.tagUsage(timelineOnly: timelineOnly);

  @override
  Future<void> renameTag(String id, String name) async =>
      _maintenance.renameTag(id, name);

  @override
  Future<void> mergeTag({
    required String sourceId,
    required String targetId,
  }) async => _maintenance.mergeTag(sourceId: sourceId, targetId: targetId);

  @override
  Future<void> deleteTag(String id) async => _maintenance.deleteTag(id);

  @override
  Future<Note?> nearestMiss(String query) async =>
      _maintenance.nearestMiss(query);

  @override
  Future<StorageSnapshot> storage({
    required String dbPath,
    required String mediaDir,
    required String backupDir,
  }) => _maintenance.storage(dbPath, mediaDir, backupDir);

  @override
  Future<String?> readMediaOnDemand(String noteId) =>
      _enrichment.readMediaOnDemand(noteId);

  @override
  Future<void> enrichNote(String noteId) => _enrichment.enrichNote(noteId);

  @override
  Future<int> backfillEnrichment({int limit = 25}) async =>
      await _enrichment.backfill(limit: limit);

  @override
  Future<int> backfillEmbeddings({int limit = 25}) =>
      _enrichment.backfillEmbeddings(limit: limit);

  /// Writes a derived field the way a finished enrichment pass would.
  ///
  /// Test-only, and not on [NexDb]: the app has no reason to set a transcript
  /// by hand, but a test does — it is how "the background pass already ran"
  /// is expressed without standing up a fake provider.
  void seedTranscript(String noteId, String text) =>
      _repo.setTranscriptText(noteId, text);

  void seedReadText(String noteId, String text) =>
      _repo.setOcrText(noteId, text);

  /// Moves a note's timestamps back, so a test can have more than one date
  /// group without waiting a day for one.
  ///
  /// Test-only and deliberately raw: capture stamps `now`, and there is no
  /// app-level reason to rewrite that. Both columns move together — the
  /// timeline groups on `updated_at`, and a created date in the future of its
  /// update date is a state the app never produces.
  void backdate(String noteId, DateTime when) {
    final stamp = when.toUtc().toIso8601String();
    _db.db.execute(
      'UPDATE notes SET created_at = ?, updated_at = ? WHERE id = ?',
      [stamp, stamp, noteId],
    );
  }

  @override
  Future<List<TagSuggestion>> suggestTags(String noteId) =>
      _enrichment.suggestTags(noteId);

  @override
  Future<Summary?> summarizeOnDemand(String noteId) =>
      _enrichment.summarizeOnDemand(noteId);

  int relatedQueries = 0;

  @override
  Future<List<SemanticHit>> relatedNotes(String noteId, {int limit = 5}) {
    relatedQueries++;
    return _enrichment.relatedNotes(noteId, limit: limit);
  }

  @override
  Future<List<SemanticHit>> semanticSearch(String query, {int limit = 20}) =>
      _enrichment.semanticSearch(query, limit: limit);

  @override
  Future<List<Note>?> fusedSearch(SearchFilters filters) async {
    if (filters.query.trim().isEmpty) return _repo.search(filters);
    final hits = await _enrichment.semanticSearch(filters.query, limit: 100);
    if (hits.isEmpty) return null;
    return _repo.rankedSearch(
      filters,
      semantic: [for (final hit in hits) hit.noteId],
    );
  }

  @override
  Future<void> cancelSemanticSearch() async =>
      _enrichment.cancelSemanticSearch();

  @override
  Future<void> setAiCapabilities(AiCapabilities capabilities) async {
    _semanticCap = capabilities.semanticSearch;
    _enrichment.updateCapabilities(capabilities);
  }

  @override
  Future<void> setAiProvider(Map<String, String> config) async {
    final resolved = AiProviderConfig(
      provider: AiProviderWire.fromWire(config['provider']),
      apiKey: config['apiKey'] ?? '',
      baseUrl: config['baseUrl'] ?? '',
      model: config['model'] ?? '',
    );
    _hasCustomAdapter = false;
    _hasUsableProvider = resolved.isUsable;
    _enrichment.updateAdapter(
      resolved.isUsable
          ? CloudAIAdapter(config: resolved)
          : const OnDeviceAIAdapter(),
    );
  }

  /// The search model's path as last set, for a test to read back.
  String? localEmbedderPath;

  @override
  Future<void> setLocalEmbedder(String? modelPath) async {
    localEmbedderPath = modelPath;
    _hasLocalEmbedder = modelPath != null;
    _enrichment.updateEmbedder(
      modelPath == null ? null : NexLocalEmbedder(modelPath),
    );
  }

  @override
  Future<SyncResult> sync({
    required String baseUrl,
    String? bearerToken,
    String? pairedDeviceId,
  }) async {
    final client = SyncClient(
      baseUrl: baseUrl,
      deviceId: pairedDeviceId ?? deviceId,
      repo: _repo,
      bearerToken: bearerToken,
      textOnly: pairedDeviceId != null,
    );
    try {
      return await client.sync();
    } finally {
      client.close();
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _db.close();
  }
}
