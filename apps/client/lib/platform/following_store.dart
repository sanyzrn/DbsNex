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
    final address = nexFeedAddress(url);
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
      _fetch = fetch ?? nexFetchFeed;

  static const maxSources = 12;
  static const _maxSavedSnapshotBytes = 256 * 1024;
  static final _id = RegExp(r'^[0-9a-f-]{36}$');
  final Directory _dir;
  final NexFeedFetcher _fetch;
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
  // host case and the default port. Keep the submitted fetch URL and its query.
  String _feedIdentity(String url) =>
      Uri.parse(url).removeFragment().toString();

  Future<NexFeedSource?> _addSource(String url) async {
    final snapshot = await _fetch(url);
    if (snapshot == null || _sources.length >= maxSources) return null;
    return _publish(newUuidV7(), url, snapshot);
  }

  Future<bool> refresh(String id) async {
    await open();
    final source = _sources[id];
    if (source == null) return false;
    final snapshot = await _fetch(source.url);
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

  File _file(String id) => File(p.join(_dir.path, '$id.json'));

  NexFeedSource _publish(String id, String url, NexFeedSnapshot snapshot) {
    final source = NexFeedSource(
      id: id,
      url: url,
      title: snapshot.title.isEmpty ? urlHost(url) ?? url : snapshot.title,
      items: snapshot.items,
      refreshedAt: DateTime.now(),
    );
    // Publish a single bounded feed at once. A removal or another add cannot
    // interleave between the check, rename and in-memory update.
    _dir.createSync(recursive: true);
    final file = _file(id);
    final staged = File('${file.path}.part');
    staged.writeAsStringSync(jsonEncode(source._toJson()), flush: true);
    staged.renameSync(file.path);
    _sources[id] = source;
    return source;
  }
}
