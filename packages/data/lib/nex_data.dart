/// Nex — Local-first data layer.
///
/// Pure Dart. Zero Flutter dependency (see `06-development.md`).
library;

/// The domain models moved to packages/core, where the ports that describe them
/// already lived. They are re-exported here so callers of the storage layer
/// still get the types its methods traffic in from a single import.
///
/// This direction is legal and is the whole point of the refactor: data depends
/// on core. What was forbidden — and what `nex_core.dart` used to do — is the
/// reverse.
export 'package:nex_core/nex_core.dart'
    show
        AttachmentKind,
        MemoryKind,
        NexCadence,
        NexCommitment,
        MemoryRecord,
        MemorySource,
        Note,
        NoteAttachment,
        NoteEmbedding,
        NoteType,
        SearchFilters,
        SyncPort,
        SyncResult,
        ScheduledNote,
        SyncState,
        Tag,
        newUuidV7,
        sha256OfBytes,
        sha256OfFile;

export 'module_photo_reference.dart';
export 'repositories/plan_edit.dart';
export 'repositories/home_folders.dart';
export 'repositories/attachment_repository.dart';
export 'repositories/attachment_text.dart';
export 'repositories/commitment_repository.dart';
export 'repositories/cycle_repository.dart';
export 'repositories/library_maintenance.dart';
export 'repositories/memory_repository.dart';
export 'repositories/module_record_repository.dart';
export 'repositories/note_repository.dart';
export 'repositories/scheduled_note_repository.dart';
export 'repositories/thread_repository.dart';
export 'schema/backup_archive.dart';
export 'schema/import_archive.dart';
export 'schema/database.dart';
export 'schema/restore_transaction.dart';
export 'schema/write_lock.dart';
export 'search/vector_index.dart';
export 'sync_client/sync_client.dart';
export 'sync_client/sync_wire.dart';
export 'sync_client/text_sync_pairing.dart';
