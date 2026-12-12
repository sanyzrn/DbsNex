import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'article_document.dart';

/// Persists explicitly saved offline reading copies of article links.
///
/// Each saved article is stored as a compact, text-only JSON file keyed by
/// its `noteId` under `<appSupportDir>/saved_articles/`. No images, video,
/// scripts, or raw HTML are stored. Saving or removing an offline copy never
/// modifies or deletes the underlying note.
class NexArticleStore extends ChangeNotifier {
  NexArticleStore._();

  static final instance = NexArticleStore._();

  Directory? _dir;
  Future<Directory?>? _opening;
  final Set<String> _savedIds = {};

  static final RegExp _safeId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  /// Synchronous check against the loaded directory index.
  bool has(String noteId) => _savedIds.contains(noteId);

  /// Opens the offline-articles folder and indexes which notes have a saved
  /// copy so UI surfaces can show offline status without reading bodies.
  Future<void> open() async {
    await _folder();
    notifyListeners();
  }

  Future<Directory?> _folder() => _opening ??= () async {
    if (_dir != null) return _dir;
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/saved_articles');
      await dir.create(recursive: true);
      _index(dir);
      return _dir = dir;
    } catch (_) {
      return null;
    }
  }();

  void _index(Directory dir) {
    _savedIds.clear();
    if (!dir.existsSync()) return;
    for (final entity in dir.listSync(followLinks: false).whereType<File>()) {
      final name = entity.uri.pathSegments.last;
      if (!name.endsWith('.json')) continue;
      final id = name.substring(0, name.length - '.json'.length);
      if (_safeId.hasMatch(id)) _savedIds.add(id);
    }
  }

  File? _fileFor(Directory dir, String noteId) {
    if (!_safeId.hasMatch(noteId)) return null;
    return File('${dir.path}/$noteId.json');
  }

  /// Whether [noteId] currently has a saved offline article on disk.
  Future<bool> contains(String noteId) async {
    final dir = await _folder();
    if (dir == null) return false;
    final file = _fileFor(dir, noteId);
    if (file == null) return false;
    final exists = await file.exists();
    if (exists) {
      _savedIds.add(noteId);
    } else {
      _savedIds.remove(noteId);
    }
    return exists;
  }

  /// Loads the offline article saved for [noteId], or null when none exists
  /// or the stored file is unreadable.
  Future<NexArticleDocument?> load(String noteId) async {
    final dir = _dir ?? await _folder();
    if (dir == null) return null;
    if (!_savedIds.contains(noteId)) return null;
    final file = _fileFor(dir, noteId);
    if (file == null || !file.existsSync()) {
      _savedIds.remove(noteId);
      return null;
    }
    try {
      final raw = file.readAsStringSync();
      final article = NexArticleDocument.tryDecodeJson(raw);
      if (article == null) return null;
      _savedIds.add(noteId);
      return article.savedAt == null
          ? article.copyWith(savedAt: file.lastModifiedSync())
          : article;
    } catch (_) {
      return null;
    }
  }

  /// Explicitly saves [article] (text & headings only) for offline reading
  /// under [noteId]. Returns the saved copy stamped with `savedAt`.
  Future<NexArticleDocument?> save(
    String noteId,
    NexArticleDocument article,
  ) async {
    final dir = _dir ?? await _folder();
    if (dir == null) return null;
    final target = _fileFor(dir, noteId);
    if (target == null) return null;
    final stamped = article.copyWith(savedAt: DateTime.now().toUtc());
    final part = File('${target.path}.part');
    try {
      part.writeAsStringSync(stamped.encodeJson(), flush: true);
      part.renameSync(target.path);
      _savedIds.add(noteId);
      notifyListeners();
      return stamped;
    } catch (_) {
      try {
        if (part.existsSync()) part.deleteSync();
      } catch (_) {}
      return null;
    }
  }

  /// Removes the offline copy for [noteId] without touching the note itself.
  Future<void> remove(String noteId) async {
    final dir = _dir ?? await _folder();
    if (dir != null && _remove(dir, noteId)) notifyListeners();
  }

  bool _remove(Directory dir, String noteId) {
    final target = _fileFor(dir, noteId);
    if (target == null) return false;
    try {
      final part = File('${target.path}.part');
      if (part.existsSync()) part.deleteSync();
      if (target.existsSync()) target.deleteSync();
    } on FileSystemException {
      // Keep failed removals indexed so the next sweep can retry them.
      return false;
    }
    return _savedIds.remove(noteId);
  }

  /// Removes copies whose notes no longer exist, including leftovers from
  /// an interrupted purge. The caller includes notes still in Trash.
  Future<void> sweep(
    Future<List<String>> Function(List<String>) existingNotes,
  ) async {
    final dir = await _folder();
    if (dir == null || _savedIds.isEmpty) return;
    final ids = _savedIds.toList();
    final existing = (await existingNotes(ids)).toSet();
    var changed = false;
    for (final id in ids) {
      if (!existing.contains(id)) changed = _remove(dir, id) || changed;
    }
    if (changed) notifyListeners();
  }

  /// Clears all saved offline articles (e.g., on full library replacement).
  Future<void> clear() async {
    final dir = await _folder();
    final hadAny = _savedIds.isNotEmpty;
    _savedIds.clear();
    if (dir != null) {
      try {
        await dir.delete(recursive: true);
        await dir.create(recursive: true);
      } catch (_) {}
    }
    if (hadAny) notifyListeners();
  }

  /// Points the store at [dir] for isolated tests (and simulates an app
  /// restart when called again with the same directory).
  @visibleForTesting
  void debugUse(Directory dir) {
    _savedIds.clear();
    _dir = dir;
    _opening = Future.value(dir);
    _index(dir);
  }
}
