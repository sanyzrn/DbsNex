import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import 'nex_module_store.dart';

/// A draft uses a separate record kind and is never counted as saved data.
/// Serial writes coalesce rapid typing; closing an editor drains the newest
/// snapshot. A baseline fingerprint prevents stale edit drafts overriding a
/// record that has since been saved or changed elsewhere.
///
/// One implementation serves both names it has shipped under: the checked
/// variant's behaviour is the superset — an untouched form writes no
/// checkpoint on close, `start` cannot double-listen, a failed load is
/// visible through [loadFailed], and [clear] says whether it succeeded.
/// (Modules that wrote against `NexCheckedModuleFormDraft` get the same
/// class through a typedef in `module_checked_draft.dart`.)
class NexModuleFormDraft {
  NexModuleFormDraft(
    this.store,
    this.id,
    this.base,
    this.controllers,
    this.extra, {
    this.snapshotText,
    this.ignoredBaseFields = const {},
  });
  final NexModuleStore store;
  final String id;
  final Map<String, Object?> base;
  final Map<String, TextEditingController> controllers;
  final Map<String, Object?> Function() extra;

  /// Optional canonical spelling for fields whose presentation can change.
  final String Function(String key, String text)? snapshotText;

  /// Record fields that can change independently of the editor's values.
  final Set<String> ignoredBaseFields;
  Future<void> _tail = Future.value();
  Map<String, Object?>? _pending;
  bool _draining = false;
  Timer? _debounce;
  bool _closed = false;
  bool _started = false;
  bool _touched = false;
  String? _lastSnapshot;
  bool loadFailed = false;

  Future<Map<String, Object?>?> load() async {
    loadFailed = false;
    try {
      return await read(store, id, base, ignoredBaseFields: ignoredBaseFields);
    } catch (_) {
      loadFailed = true;
      return null;
    }
  }

  /// Reads a usable draft. Storage failures propagate to callers that offer
  /// recovery before opening an editor.
  static Future<Map<String, Object?>?> read(
    NexModuleStore store,
    String id,
    Map<String, Object?> base, {
    Set<String> ignoredBaseFields = const {},
  }) async {
    final body = await store.get('draft', id);
    if (body == null ||
        body['discarded'] == true ||
        !_matchesBase(body['base'], base, ignoredBaseFields)) {
      return null;
    }
    final raw = body['fields'];
    if (raw is! Map) return null;
    final recordId = raw['recordId'];
    if (id.endsWith(':new') &&
        recordId is String &&
        recordId.isNotEmpty &&
        await store.get(id.split(':').first, recordId) != null) {
      return null;
    }
    return {
      for (final key in raw.keys)
        if (key is String) key: raw[key],
    };
  }

  static bool _matchesBase(
    Object? stored,
    Map<String, Object?> base,
    Set<String> ignoredFields,
  ) {
    if (stored == jsonEncode(base)) return true;
    if (ignoredFields.isEmpty || stored is! String) return false;
    try {
      final previous = jsonDecode(stored);
      if (previous is! Map) return false;
      final comparable = {...base};
      for (final field in ignoredFields) {
        previous.remove(field);
        comparable.remove(field);
      }
      return jsonEncode(previous) == jsonEncode(comparable);
    } on FormatException {
      return false;
    }
  }

  void start() {
    if (_closed || loadFailed) {
      return;
    }
    _started = true;
    for (final controller in controllers.values) {
      controller.removeListener(changed);
      controller.addListener(changed);
    }
  }

  void changed() {
    if (_closed || !_started || loadFailed) {
      return;
    }
    final snapshot = _snapshot();
    final encoded = jsonEncode(snapshot);
    if (encoded == _lastSnapshot) {
      return;
    }
    _touched = true;
    _lastSnapshot = encoded;
    _pending = snapshot;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _drain);
  }

  Map<String, Object?> _snapshot() => {
    'v': 1,
    'base': jsonEncode(base),
    'fields': {
      for (final entry in controllers.entries)
        entry.key:
            snapshotText?.call(entry.key, entry.value.text) ?? entry.value.text,
      ...extra(),
    },
  };

  void _drain() {
    _debounce?.cancel();
    _debounce = null;
    if (_draining || _pending == null) return;
    _draining = true;
    _tail = _tail
        .then((_) async {
          try {
            var retries = 0;
            while (_pending != null) {
              final body = _pending!;
              _pending = null;
              try {
                await store.put('draft', id, body);
              } catch (_) {
                // Prefer a newer queued edit, even if the form has closed.
                _pending ??= body;
                if (retries++ >= 1) rethrow;
              }
            }
          } finally {
            _draining = false;
          }
        })
        .catchError((Object _) {
          _draining = false;
          _lastSnapshot = null;
        });
  }

  void _detach() {
    for (final controller in controllers.values) {
      controller.removeListener(changed);
    }
  }

  /// Save/discard removes the checkpoint after all older writes finish.
  /// False when even the marker that supersedes it could not be written.
  Future<bool> clear() async {
    _closed = true;
    _detach();
    _debounce?.cancel();
    _debounce = null;
    _pending = null;
    await _tail;
    // A write that was already in flight may have requeued itself on failure.
    _pending = null;
    return discard(store, id);
  }

  /// Discards a checkpoint whose editor is closed. A marker supersedes
  /// the draft when the storage provider cannot delete it.
  static Future<bool> discard(NexModuleStore store, String id) async {
    try {
      await store.delete('draft', id);
      return true;
    } catch (_) {
      try {
        await store.put('draft', id, {'v': 1, 'discarded': true});
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Back/swipe keeps the draft. Snapshot before controllers are disposed —
  /// but only what was touched: a form opened and left alone writes
  /// nothing, and its values are the ones the record already holds.
  void close() {
    if (_touched) changed();
    _closed = true;
    _detach();
    _drain();
  }

  Future<bool> finish() async {
    close();
    return flush();
  }

  Future<bool> flush() async {
    _drain();
    await _tail;
    return _pending == null;
  }

  /// Persists the current snapshot before committing a new record. Older
  /// drafts may not have had a record ID when they were first written.
  Future<bool> checkpoint() async {
    if (_closed || !_started || loadFailed) return false;
    _lastSnapshot = null;
    changed();
    return flush();
  }

  /// [markCurrentAsClean] starts a new checkpoint after a successful action
  /// while leaving the completed values visible. Moving the caret is not a
  /// new draft, and closing without a change writes nothing.
  void resume({bool markCurrentAsClean = false}) {
    if (loadFailed) return;
    _closed = false;
    _lastSnapshot = markCurrentAsClean ? jsonEncode(_snapshot()) : null;
    if (markCurrentAsClean) _touched = false;
    start();
  }

  void apply(Map<String, Object?> body) {
    for (final entry in controllers.entries) {
      final value = body[entry.key];
      if (value is String) entry.value.text = value;
    }
  }
}
