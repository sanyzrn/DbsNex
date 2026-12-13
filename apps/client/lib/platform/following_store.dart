import 'dart:convert';
import 'dart:io';

import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'feed_reader.dart';

class NexFeedSource {
  const NexFeedSource({
    required this.id,
    required this.url,
    required this.title,
    required this.items,
    required this.refreshedAt,
  });

  final String id;
  final String url;
  final String title;
  final List<NexFeedItem> items;
  final DateTime refreshedAt;

  Map<String, Object?> _toJson() => {
    'url': url,
    'title': title,
    'items': [for (final item in items) item.toJson()],
    'refreshedAt': refreshedAt.toUtc().toIso8601String(),
  };

  static NexFeedSource? _fromJson(String id, Object? data) {
    if (data is! Map) return null;
    final url = data['url'];
    final title = data['title'];
    final stamp = data['refreshedAt'];
    final items = data['items'];
    if (url is! String ||
        title is! String ||
        stamp is! String ||
        items is! List) {
      return null;
    }
    final address = nexFeedSourceAddress(url);
    final refreshed = DateTime.tryParse(stamp);
    if (address == null || refreshed == null) return null;
    return NexFeedSource(
      id: id,
      url: address,
      title: title,
      items: List.unmodifiable(
        items.take(nexFeedItemLimit).map(NexFeedItem.fromJson).nonNulls,
      ),
      refreshedAt: refreshed,
    );
  }
}

/// Small, device-local feed snapshots. Each source has its own atomic write,
/// so one refresh can finish while another is still waiting for the network.
class NexFollowingStore {
  NexFollowingStore(String supportPath, {NexFeedFetcher? fetch})
    : _dir = Directory(p.join(supportPath, 'following')),
      _customFetch = fetch;

  static const maxSources = 12;
  static const _maxSavedSnapshotBytes = 256 * 1024;
  static final _id = RegExp(r'^[0-9a-f-]{36}$');
  final Directory _dir;
  final NexFeedFetcher? _customFetch;
  final _sources = <String, NexFeedSource>{};
  Future<void>? _opening;
  bool _ready = false;

  List<NexFeedSource> get sources => List.unmodifiable(
    _sources.values.toList()..sort((a, b) => a.id.compareTo(b.id)),
  );

  Future<void> open() async {
    if (_ready) return;
    final reading = _opening ??= _readSources();
    try {
      await reading;
      _ready = true;
    } finally {
      if (identical(_opening, reading)) _opening = null;
    }
  }

  Future<void> _readSources() async {
    if (!await _dir.exists()) return;
    await for (final entry in _dir.list(followLinks: false)) {
      if (_sources.length >= maxSources) break;
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      final id = p.basenameWithoutExtension(entry.path);
      if (!_id.hasMatch(id)) continue;
      try {
        if (await entry.length() > _maxSavedSnapshotBytes) continue;
        final source = NexFeedSource._fromJson(
          id,
          jsonDecode(await entry.readAsString()),
        );
        if (source != null) _sources[id] = source;
      } on FormatException {
        // A damaged cache affects only its own source.
      } on FileSystemException {
        // Another library session could have removed it.
      }
    }
  }

  final _adding = <String, Future<NexFeedSource?>>{};

  Future<NexFeedSource?> add(String value) async {
    await open();
    final url = nexFeedSourceAddress(value);
    if (url == null) return null;
    final identity = _feedIdentity(url);
    for (final source in _sources.values) {
      if (_feedIdentity(source.url) == identity) return source;
    }
    if (_sources.length >= maxSources) return null;
    return _adding.putIfAbsent(
      identity,
      () => _addSource(url).whenComplete(() {
        _adding.remove(identity);
      }),
    );
  }

  // Fragments never reach the feed server. URI comparison also normalizes
  // host case, default port, and a trailing path slash.
  String _feedIdentity(String url) {
    final uri = Uri.parse(url).removeFragment();
    final path = uri.path.length > 1 && uri.path.endsWith('/')
        ? uri.path.substring(0, uri.path.length - 1)
        : uri.path;
    return uri.replace(path: path).toString();
  }

  Future<NexFeedSource?> _addSource(String url) async {
    final custom = _customFetch;
    final String finalUrl;
    final NexFeedSnapshot snapshot;
    if (custom != null) {
      final fetched = await custom(url);
      if (fetched == null) return null;
      finalUrl = url;
      snapshot = fetched;
    } else {
      final resolved = await nexResolveFeed(url);
      if (resolved == null) return null;
      finalUrl = resolved.url;
      snapshot = resolved.snapshot;
    }
    final resolvedIdentity = _feedIdentity(finalUrl);
    for (final existing in _sources.values) {
      if (_feedIdentity(existing.url) == resolvedIdentity) return existing;
    }
    if (_sources.length >= maxSources) return null;
    return _publish(newUuidV7(), finalUrl, snapshot);
  }

  Future<bool> refresh(String id) async {
    await open();
    final source = _sources[id];
    if (source == null) return false;
    final custom = _customFetch;
    final snapshot = custom != null
        ? await custom(source.url)
        : await nexFetchFeed(source.url);
    if (snapshot == null || !identical(_sources[id], source)) return false;
    _publish(id, source.url, snapshot);
    return true;
  }

  /// Remove the source and cache alone. Link notes have their own lifetime.
  Future<void> remove(String id) async {
    await open();
    if (!_sources.containsKey(id)) return;
    final file = _file(id);
    if (file.existsSync()) file.deleteSync();
    _sources.remove(id);
  }

  /// Removes every followed feed snapshot from disk and memory (for example
  /// when restoring a different library).
  Future<void> clear() async {
    _sources.clear();
    _ready = false;
    try {
      if (await _dir.exists()) {
        await _dir.delete(recursive: true);
      }
    } on FileSystemException {
      // Best-effort cleanup; a missing or busy directory does not fail restore.
    }
  }

  /// Exports subscriptions for a Complete Backup without altering local state.
  Future<List<Map<String, Object?>>> exportForBackup() async {
    await open();
    return [
      for (final source in sources) {'id': source.id, ...source._toJson()},
    ];
  }

  /// Replaces local subscriptions with those from a Complete Backup.
  Future<void> restoreFromBackup(Object? data) async {
    await clear();
    if (data is! List) return;
    final seen = <String>{};
    for (final raw in data) {
      if (_sources.length >= maxSources) break;
      if (raw is! Map) continue;
      final rawId = raw['id'];
      final id = rawId is String && _id.hasMatch(rawId) ? rawId : newUuidV7();
      final source = NexFeedSource._fromJson(id, raw);
      if (source == null) continue;
      if (!seen.add(_feedIdentity(source.url))) continue;
      _writeSource(source);
    }
    _ready = true;
  }

  File _file(String id) => File(p.join(_dir.path, '$id.json'));

  NexFeedSource _publish(String id, String url, NexFeedSnapshot snapshot) {
    final source = NexFeedSource(
      id: id,
      url: url,
      title: snapshot.title.isEmpty ? urlHost(url) ?? url : snapshot.title,
      items: snapshot.items,
      refreshedAt: DateTime.now(),
    );
    _writeSource(source);
    return source;
  }

  void _writeSource(NexFeedSource source) {
    // Publish a single bounded feed at once. A removal or another add cannot
    // interleave between the check, rename and in-memory update.
    _dir.createSync(recursive: true);
    final file = _file(source.id);
    final staged = File('${file.path}.part');
    staged.writeAsStringSync(jsonEncode(source._toJson()), flush: true);
    staged.renameSync(file.path);
    _sources[source.id] = source;
  }
}
