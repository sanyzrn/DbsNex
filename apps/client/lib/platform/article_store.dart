import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'article_document.dart';

/// Persists explicitly saved offline reading copies of article links.
///
/// Each saved article is stored as a compact, text-only JSON file keyed by
/// its `noteId` under `<appSupportDir>/saved_articles/`. No images, video,
/// scripts, or raw HTML are stored. Saving or removing an offline copy never
/// modifies or deletes the underlying note.
class NexArticleStore extends ChangeNotifier {
  NexArticleStore(Directory support)
    : _dir = Directory(p.join(support.path, 'saved_articles'));

  final Directory _dir;
  bool _indexed = false;
  final Set<String> _savedIds = {};
  final Set<String> _unreadableIds = {};

  static final RegExp _safeId = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  /// Synchronous check against the loaded directory index.
  bool has(String noteId) =>
      _savedIds.contains(noteId) && !_unreadableIds.contains(noteId);

  /// Index an existing folder without creating one on the read path.
  void open() {
    if (_indexed) return;
    try {
      _index(_dir);
      _indexed = true;
      if (_savedIds.isNotEmpty) notifyListeners();
    } on FileSystemException {
      // If the directory is temporarily unreadable, try on the next use.
    }
  }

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
    open();
    final file = _fileFor(_dir, noteId);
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
    open();
    if (!_savedIds.contains(noteId)) return null;
    final file = _fileFor(_dir, noteId);
    if (file == null || !file.existsSync()) {
      if (_savedIds.remove(noteId)) notifyListeners();
      return null;
    }
    try {
      final raw = file.readAsStringSync();
      final article = NexArticleDocument.tryDecodeJson(raw);
      if (article == null) {
        if (_unreadableIds.add(noteId)) notifyListeners();
        return null;
      }
      if (_unreadableIds.remove(noteId)) notifyListeners();
      return article.savedAt == null
          ? article.copyWith(savedAt: file.lastModifiedSync())
          : article;
    } on FileSystemException {
      if (_unreadableIds.add(noteId)) notifyListeners();
      return null;
    }
  }

  /// Explicitly saves [article] (text & headings only) for offline reading
  /// under [noteId]. Returns the saved copy stamped with `savedAt`.
  Future<NexArticleDocument?> save(
    String noteId,
    NexArticleDocument article,
  ) async {
    open();
    final target = _fileFor(_dir, noteId);
    if (target == null) return null;
    final stamped = article.copyWith(savedAt: DateTime.now().toUtc());
    final part = File('${target.path}.part');
    try {
      _dir.createSync(recursive: true);
      part.writeAsStringSync(stamped.encodeJson(), flush: true);
      part.renameSync(target.path);
      _unreadableIds.remove(noteId);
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
    if (_remove(noteId)) notifyListeners();
  }

  bool _remove(String noteId) {
    final target = _fileFor(_dir, noteId);
    if (target == null) return false;
    try {
      final part = File('${target.path}.part');
      if (part.existsSync()) part.deleteSync();
      if (target.existsSync()) target.deleteSync();
    } on FileSystemException {
      // Keep failed removals indexed so the next sweep can retry them.
      return false;
    }
    _unreadableIds.remove(noteId);
    return _savedIds.remove(noteId);
  }

  /// Removes copies whose notes no longer exist, including leftovers from
  /// an interrupted purge. The caller includes notes still in Trash.
  Future<void> sweep(
    Future<List<String>> Function(List<String>) existingNotes,
  ) async {
    open();
    if (_savedIds.isEmpty) return;
    final ids = _savedIds.toList();
    final existing = (await existingNotes(ids)).toSet();
    var changed = false;
    for (final id in ids) {
      if (!existing.contains(id)) changed = _remove(id) || changed;
    }
    if (changed) notifyListeners();
  }

  /// Clears all saved offline articles (e.g., on full library replacement).
  Future<void> clear() async {
    final hadAny = _savedIds.isNotEmpty;
    try {
      if (_dir.existsSync()) await _dir.delete(recursive: true);
      _savedIds.clear();
      _unreadableIds.clear();
      _indexed = true;
      if (hadAny) notifyListeners();
    } on FileSystemException {
      // Failed removals remain eligible for a later cleanup.
    }
  }
}
