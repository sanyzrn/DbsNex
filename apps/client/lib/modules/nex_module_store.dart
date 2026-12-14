import 'package:nex_data/nex_data.dart' show ModuleRecord, newUuidV7;

import 'dart:async';

import '../platform/crash_reporter.dart';
import '../platform/nex_services.dart';

/// A module's own shelf in the library — the only storage a module has.
///
/// Records are JSON objects filed under a kind the module chooses ("spot",
/// "word", "receipt") and an id. Every call is bound to the module's id, so a
/// module cannot read, write or delete another module's records, or
/// anything else in the library. Records ride along in every backup and are
/// never searched, embedded, shown on the timeline or read by the assistant.
///
/// Values must be what JSON can hold: strings, numbers, booleans, null, and
/// lists and maps of those. A date goes in as `toIso8601String()`.
class NexModuleStore {
  NexModuleStore(this._services, this.module);

  /// A child store sharing the same backing [NexServices] and [module].
  NexModuleStore.from(NexModuleStore parent)
    : _services = parent._services,
      module = parent.module;

  final NexServices _services;

  /// The module these records belong to.
  final String module;

  /// The kinds the platform keeps for itself. A module cannot write them
  /// directly: a raw `__reminder` would schedule notifications without the
  /// permission and availability checks [setReminder] applies, and
  /// `__recovery` is the quarantine the storage layer owns. Reading
  /// `__reminder` stays open — Habits reads its version-1 reminders there
  /// while migrating them.
  static const _reservedKinds = {'__reminder', '__recovery'};

  void _checkKind(String kind, String call) {
    if (_reservedKinds.contains(kind)) {
      throw ArgumentError.value(kind, 'kind', '$call on a reserved kind');
    }
  }

  /// Every record of [kind], the most recently saved first.
  Future<List<ModuleRecord>> list(String kind) =>
      _logged('list', () => _services.moduleRecords(module, kind));

  /// The record [id] of [kind]'s fields, or null if there is none.
  Future<Map<String, Object?>?> get(String kind, String id) async =>
      (await _logged(
        'get',
        () => _services.moduleRecord(module, kind, id),
      ))?.body;

  /// Saves [body] as [id], replacing what was there.
  Future<void> put(String kind, String id, Map<String, Object?> body) {
    _checkKind(kind, 'put');
    return _logged('put', () => _services.modulePut(module, kind, id, body));
  }

  Future<void> delete(String kind, String id) {
    _checkKind(kind, 'delete');
    return _logged('delete', () => _services.moduleDelete(module, kind, id));
  }

  /// Deletes several of this module's records as one storage transaction:
  /// either every one of them is gone, or none is. This is what Undo's
  /// "delete it with everything that hangs off it" runs, so a failure or a
  /// crash cannot leave half of it deleted.
  Future<void> deleteRecords(List<({String kind, String id})> records) {
    for (final record in records) {
      _checkKind(record.kind, 'deleteRecords');
    }
    return _logged(
      'deleteRecords',
      () => _services.moduleDeleteMany(module, records),
    );
  }

  /// Runs [action]; a failure is written to the diagnostics log (2.1.10) —
  /// which module and which call, never what was being stored — and thrown on.
  Future<T> _logged<T>(String call, Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      unawaited(NexCrashLog.handled('module.$module.$call', error));
      rethrow;
    }
  }

  /// Preserves an unrecognised record before taking it out of active recovery.
  /// A failed copy leaves the original untouched and the error visible.
  Future<void> quarantine(ModuleRecord record) async {
    unawaited(NexCrashLog.failed('module.$module', 'record quarantined'));
    // The recovery envelope is the storage layer's own; it goes around the
    // reserved-kind check the module's writes pass.
    await _logged(
      'quarantine',
      () => _services.modulePut(module, '__recovery', newId(), {
        'kind': record.kind,
        'id': record.id,
        'body': record.body,
        'updatedAt': record.updatedAt.toIso8601String(),
      }),
    );
    await delete(record.kind, record.id);
  }

  Stream<void> get draftChanges => _services.moduleDraftChanges
      .where((changed) => changed == module)
      .map((_) {});

  bool get remindersEnabled => _services.moduleRemindersEnabled(module);
  bool get solarCalendar => _services.solarCalendar;

  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => _services.setModuleReminder(
    module,
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );

  /// A reminder that rings at the clock face of [at] every day, from the next
  /// one still ahead, until it is cleared.
  Future<bool> setDailyReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => _services.setModuleReminder(
    module,
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
    daily: true,
  );

  Future<void> clearReminder(String key) =>
      _services.clearModuleReminder(module, key);

  /// For automatic renewal: remove a future alarm without clearing a notice
  /// already in the shade. Explicit user changes still use [clearReminder].
  Future<void> withdrawReminder(String key) =>
      _services.withdrawModuleReminder(module, key);

  /// A new, unique, time-ordered id for a record.
  String newId() => newUuidV7();

  /// Fires after this module's records change — what a screen listing them
  /// rebuilds on.
  Stream<void> get changes =>
      _services.moduleChanges.where((changed) => changed == module).map((_) {});
}

/// Implemented by per-book stores that belong to the unified `notebooks`
/// module while presenting a specific notebook family's experience.
abstract interface class NotebookFamilyScopedStore {
  String get notebookFamilyModule;
  String? get notebookBookName => null;
}

/// Keeps [NexModuleStore]'s interface unchanged for test doubles while
/// letting notebook widgets resolve the active family cleanly.
extension NexModuleNotebookFamily on NexModuleStore {
  String get notebookFamilyModule => switch (this) {
    final NotebookFamilyScopedStore scoped => scoped.notebookFamilyModule,
    _ => module,
  };

  String? get notebookBookName => switch (this) {
    final NotebookFamilyScopedStore scoped => scoped.notebookBookName,
    _ => null,
  };
}

/// The photos a module's records may keep, on the app's own media
/// lifecycle. An extension, so the store's interface stays what it was: a
/// test double of the store keeps compiling without knowing about photos,
/// and a module that never picks one never sees these.
extension NexModulePhotoStore on NexModuleStore {
  /// A photo for one of this module's records, from the app's own camera or
  /// gallery. Written under the media root like every other capture, riding
  /// in every backup; what a record keeps is the reference this returns —
  /// a bare filename relative to the media root, never an absolute path,
  /// so a backup restored onto another phone still opens the photo itself.
  ///
  /// Null when the person cancelled or the copy failed. A photo a record
  /// never takes is swept with any other stray, by the same pass that keeps
  /// the app's own media honest.
  Future<String?> pickModulePhoto({required bool camera}) async {
    try {
      return await _logged(
        'pickPhoto',
        () => _services.pickModulePhoto(module, camera: camera),
      );
    } catch (_) {
      return null;
    }
  }

  /// Copies an already-captured image at [sourcePath] (for example from Nex's
  /// custom camera) into the app's media root for this module and returns the
  /// stored reference basename, or null if the copy fails.
  Future<String?> saveModulePhoto(String sourcePath) async {
    try {
      return await _logged(
        'savePhoto',
        () => _services.saveModulePhoto(module, sourcePath),
      );
    } catch (_) {
      return null;
    }
  }

  /// The photo behind a stored reference, as a path this sandbox can open —
  /// or null when the reference is not one of this library's photos: a
  /// filename typed by hand, or a web address. What a person reads offline
  /// is the file itself; a reference alone opens nothing.
  String? modulePhotoPath(String reference) {
    try {
      return _services.modulePhotoPath(module, reference);
    } catch (_) {
      return null;
    }
  }

  bool modulePhotoExists(String reference) =>
      modulePhotoPath(reference) != null;

  /// Whether this device can take a photo — the picker's own answer, because
  /// the camera is a platform capability and a module must not guess.
  bool get hasCamera => _services.mediaPicker.supportsCamera;
}
