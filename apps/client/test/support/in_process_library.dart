part of 'in_process_db.dart';

mixin _LibraryDb implements NexDb {
  @override
  Future<FolderIndex> folderIndex({int homeLimit = 0}) async =>
      SqliteHomeFolders(_repo).index(homeLimit: homeLimit);
  @override
  Future<List<Note>> folderContents(
    String id, {
    int limit = -1,
    int offset = 0,
    bool byType = false,
    String? first,
  }) async => SqliteHomeFolders(_repo)
      .contents(id, limit: limit, offset: offset, byType: byType, first: first);
  @override
  Future<FolderChange?> changeFolder(FolderChange change) async =>
      SqliteHomeFolders(_repo).change(change);
  TagService get _tags;
  int failReminders = 0;
  SqliteNoteRepository get _repo;
  SqliteScheduledNoteRepository get _scheduled;
  SqliteThreadRepository get _threads;
  SqliteCommitmentRepository get _commitments;
  LibraryMaintenance get _maintenance;

  @override
  Future<PlanEdit?> editPlan(PlanEdit edit) async =>
      edit.apply(_repo, _commitments, _scheduled);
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
}
