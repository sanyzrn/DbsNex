import 'dart:async';
import 'dart:convert';

import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';

class StudioConflict implements Exception {}

class StudioRunLimitReached implements Exception {}

/// One queue shared by every route in this module session. Fresh-body checks
/// prevent an editor or Undo overwriting a later change.
///
/// Unknown fields are the caller's to keep: every save here merges over the
/// stored record (`{...prior, ...fields}`), so a field this version does not
/// read survives a save made through this version.
class StudioRepository {
  StudioRepository(this.store);
  final NexModuleStore store;
  Future<void> _tail = Future.value();
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  /// Saves [fields] as [id] if [expected] matches the stored JSON, ignoring
  /// workbench metadata. An older editor cannot overwrite a later edit.
  Future<void> save(
    String id,
    Map<String, Object?>? expected,
    Map<String, Object?> fields,
  ) => _serial(() async {
    final prior = await store.get('entry', id);
    if (!_sameEntry(prior, expected)) throw StudioConflict();
    // A version of the *text* is kept only when the text fields this save
    // actually carries differ. Keys the save does not carry — a tag-only or
    // flag-only save — must not fabricate a revision with unchanged text.
    final changed =
        prior != null &&
        [
          'title',
          'body',
          'category',
          'notes',
        ].any((key) => fields.containsKey(key) && prior[key] != fields[key]);
    await store.put('entry', id, {
      ...?prior,
      ...fields,
      'v': 1,
      'updatedAt': DateTime.now().toIso8601String(),
      if (changed) 'versionId': store.newId(),
      if (changed)
        'history': [
          {
            ...promptRevision(prior),
            if (prior['historyName'] case final String name) 'name': name,
            'at': prior['updatedAt'],
            'versionId': promptVersionId(prior['versionId']),
          },
          for (final (index, item) in PromptEntry(
            id,
            prior,
          ).storedHistory.take(9).indexed)
            if (item is Map<String, Object?>)
              {
                ...item,
                'versionId': promptVersionId(
                  item['versionId'],
                  historyIndex: index,
                ),
              }
            else
              item,
        ],
    });
  });

  Future<Map<String, Object?>> delete(PromptEntry entry) => _serial(() async {
    final raw = await store.get('entry', entry.id);
    if (raw == null || !_sameEntry(raw, entry.raw)) throw StudioConflict();
    await store.delete('entry', entry.id);
    return raw;
  });

  bool _sameEntry(Map<String, Object?>? left, Map<String, Object?>? right) {
    if (left == null || right == null) return left == right;
    Map<String, Object?> content(Map<String, Object?> raw) => {
      for (final field in raw.entries)
        if (field.key != 'uses' &&
            field.key != 'lastUsedAt' &&
            field.key != 'presets' &&
            field.key != 'runs')
          field.key: field.value,
    };
    return jsonEncode(content(left)) == jsonEncode(content(right));
  }

  Future<void> undo(String id, Map<String, Object?> raw) => _serial(() async {
    if (await store.get('entry', id) != null) throw StudioConflict();
    await store.put('entry', id, raw);
  });

  Future<Map<String, Object?>> presets(String id) async =>
      _presetsOf(await store.get('entry', id));

  /// Value sets follow their prompt through backups, deletion and Undo.
  Future<void> putPreset(
    String id,
    String presetId,
    Map<String, Object?>? value,
  ) => _serial(() async {
    final prior = await store.get('entry', id);
    if (prior == null) throw StudioConflict();
    final presets = _presetsOf(prior);
    if (value == null) {
      presets.remove(presetId);
    } else {
      presets[presetId] = value;
    }
    await store.put('entry', id, {...prior, 'presets': presets});
  });

  Map<String, Object?> _presetsOf(Map<String, Object?>? entry) => {
    if (entry?['presets'] case final Map<Object?, Object?> presets)
      for (final item in presets.entries)
        if (item.key case final String id) id: item.value,
  };

  Future<void> addRun(String id, Map<String, Object?> run) =>
      _saveRuns(id, (runs) {
        if (runs.length >= studioRunLimit) throw StudioRunLimitReached();
        return [...runs, run];
      });

  Future<void> deleteRun(String id, String runId) => _saveRuns(
    id,
    (runs) => [
      for (final run in runs)
        if (run is! Map || run['id'] != runId) run,
    ],
  );

  // Update the latest list inside the queue so parallel actions retain each
  // other's work and fields from newer builds survive unchanged.
  Future<void> _saveRuns(
    String id,
    List<Object?> Function(List<Object?>) update,
  ) => _serial(() async {
    final prior = await store.get('entry', id);
    if (prior == null) throw StudioConflict();
    final runs = switch (prior['runs']) {
      final List<Object?> value => value,
      _ => const <Object?>[],
    };
    await store.put('entry', id, {...prior, 'runs': update(runs)});
  });

  /// Records one use of [id] — what Copy runs, and what "most used" sorts
  /// by. Only the counter fields are written; the text is merged through
  /// [save] by the editor, and the stored body is never re-specified here,
  /// so a use never risks overwriting a concurrent edit's content.
  Future<void> markUsed(String id) => _serial(() async {
    final prior = await store.get('entry', id);
    if (prior == null) return;
    await store.put('entry', id, {
      ...prior,
      'uses': (prior['uses'] is int ? prior['uses'] as int : 0) + 1,
      'lastUsedAt': DateTime.now().toIso8601String(),
    });
  });
}
