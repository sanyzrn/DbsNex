import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:nex_core/nex_core.dart';
import 'package:path_provider/path_provider.dart';

import 'link_reader.dart';

/// A link's picture and its site's icon, kept on the phone (2.8.3).
typedef NexLinkPictures = ({File? cover, File? icon});

/// The pictures that make a link's card look like what it points at.
///
/// Fetched the way the page's title is — straight from the site, never
/// through a service — when a link is saved, and once later for a link that
/// was saved without them (offline, or a site that was out of reach). A
/// picture is taken only from the page's own site, or the one a known site
/// serves its pictures from (YouTube's thumbnails), so no one but the site
/// learns what was bookmarked.
///
/// Kept small, re-encoded (nothing of the original file's metadata comes
/// along), outside backups — they can always be fetched again — and removed
/// with the note: a deleted note's picture is not left behind.
class NexLinkArt extends ChangeNotifier {
  NexLinkArt._();

  static final instance = NexLinkArt._();

  /// Where the pictures live; set by [debugUse] in tests.
  Directory? _dir;
  Future<Directory?>? _opening;
  final _known = <String, NexLinkPictures>{};

  /// Notes whose site had nothing to give, as the day they were last asked.
  final _empty = <String, DateTime>{};

  /// Asked this run already: a site out of reach is not asked again until
  /// the next one.
  final _asked = <String>{};
  final _queue = <(String, String, int?)>[];
  bool _running = false;

  static const _coverWidth = 720;

  /// The icon's file: `icon1` since icons are kept as one frame (2.8.4).
  static const _iconName = 'icon1.png';
  static const _iconSize = 96;

  /// How long a site that had no picture is left alone.
  static const _askAgainAfter = Duration(days: 7);

  /// What is known of [noteId]'s pictures, read without waiting.
  NexLinkPictures? of(String noteId) => _known[noteId];

  Future<Directory?> _folder() => _opening ??= () async {
    if (_dir != null) return _dir;
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/link_art');
      await dir.create(recursive: true);
      _load(dir);
      return _dir = dir;
    } catch (_) {
      return null;
    }
  }();

  void _load(Directory dir) {
    for (final entry in dir.listSync().whereType<File>()) {
      final name = entry.uri.pathSegments.last;
      final dot = name.indexOf('.');
      if (dot <= 0) continue;
      final id = name.substring(0, dot);
      final kind = name.substring(dot + 1);
      final known = _known[id] ?? (cover: null, icon: null);
      if (kind == 'cover.jpg') {
        _known[id] = (cover: entry, icon: known.icon);
      } else if (kind == _iconName) {
        _known[id] = (cover: known.cover, icon: entry);
      } else if (kind == 'icon.png') {
        // Written by 2.8.3, perhaps with every frame of an animated icon.
        _legacyIcons[id] = entry;
      } else if (kind == 'none') {
        _empty[id] = entry.lastModifiedSync();
      }
    }
  }

  /// Opens the folder, so [of] knows what is there before the first tile.
  Future<void> open() async {
    await _folder();
    notifyListeners();
    await _settleLegacyIcons();
  }

  /// Icons as 2.8.3 kept them, still to be brought to one frame.
  final _legacyIcons = <String, File>{};

  /// An icon is kept as one still frame (2.8.4). 2.8.3 kept every frame of
  /// an animated one — a site whose icon moves — so its mark on the card
  /// played the animation, and looked like it was jumping. Those are
  /// re-encoded once, offline, under the new name: a new name, so the
  /// moving copy an image cache may still hold is never shown again.
  Future<void> _settleLegacyIcons() async {
    final dir = _dir;
    if (dir == null || _legacyIcons.isEmpty) return;
    final legacy = Map.of(_legacyIcons);
    _legacyIcons.clear();
    var changed = false;
    for (final MapEntry(key: id, value: file) in legacy.entries) {
      try {
        final still = await compute(_stillIcon, await file.readAsBytes());
        if (still != null) {
          final next = await _write(dir, '$id.$_iconName', still);
          final known = _known[id] ?? (cover: null, icon: null);
          _known[id] = (cover: known.cover, icon: next);
          changed = true;
        }
      } catch (_) {}
      try {
        await file.delete();
      } catch (_) {}
    }
    if (changed) notifyListeners();
  }

  /// Fetches pictures using the same page metadata as the title.
  Future<void> fetch(
    String noteId,
    String url, {
    required bool Function() allowed,
    LinkPreview? page,
    LinkReader? reader,
    Future<void> Function(String?, String?)? onWords,
  }) async {
    if (!allowed()) return;
    final dir = await _folder();
    if (dir == null || !allowed()) return;
    _asked.add(noteId);
    final face = NexLinkFace.of(url);
    final client = reader ?? LinkReader();
    try {
      Uri? cover;
      Uri? icon;
      // Whether the site answered at all: one out of reach (offline,
      // filtered) is asked again later, one that answered with nothing is
      // left alone for a week.
      var reached = false;
      if (face.youTubeId case final id?) {
        cover = Uri.parse('https://i.ytimg.com/vi/$id/hqdefault.jpg');
        if (onWords != null) {
          final about = await client.readJson(
            Uri.https('www.youtube.com', '/oembed', {
              'url': 'https://www.youtube.com/watch?v=$id',
              'format': 'json',
            }),
          );
          final title = about?['title'];
          final channel = about?['author_name'];
          if (allowed() && title is String && title.trim().isNotEmpty) {
            await onWords(
              title.trim(),
              channel is String ? channel.trim() : null,
            );
          }
        }
      } else {
        final found = page ?? await client.read(url);
        // A page that was read has an icon address at least (its
        // /favicon.ico); one that was not has nothing at all.
        reached = found.iconUrl != null || !found.isEmpty;
        if (allowed() && page == null && !found.isEmpty) {
          await onWords?.call(found.title, found.excerpt);
        }
        final pageUri = Uri.tryParse(url);
        if (found.imageUrl case final image?
            when pageUri != null && nexSameSite(pageUri, image)) {
          cover = image;
        }
        if (found.iconUrl case final i?
            when pageUri != null && nexSameSite(pageUri, i)) {
          icon = i;
        }
      }
      if (!allowed()) return;
      final coverBytes = cover == null ? null : await client.readImage(cover);
      if (!allowed()) return;
      final iconBytes = icon == null
          ? null
          : await client.readImage(icon, maxBytes: 256 << 10);
      if (!allowed()) return;
      if (face.youTubeId != null) reached = coverBytes != null;
      final shrunk = await compute(_shrink, (
        cover: coverBytes,
        icon: iconBytes,
        youTube: face.youTubeId != null,
      ));
      if (!allowed()) return;
      File? coverFile;
      File? iconFile;
      if (shrunk.cover case final bytes?) {
        coverFile = await _write(dir, '$noteId.cover.jpg', bytes);
      }
      if (shrunk.icon case final bytes?) {
        iconFile = await _write(dir, '$noteId.$_iconName', bytes);
      }
      if (coverFile == null && iconFile == null) {
        if (reached) {
          await _write(dir, '$noteId.none', const []);
          _empty[noteId] = DateTime.now();
        }
        return;
      }
      _empty.remove(noteId);
      _known[noteId] = (cover: coverFile, icon: iconFile);
      notifyListeners();
    } catch (_) {
      // A link card without a picture is still a link card.
    } finally {
      if (!allowed()) _asked.remove(noteId);
      if (reader == null) client.close();
    }
  }

  static Future<File> _write(
    Directory dir,
    String name,
    List<int> bytes,
  ) async {
    final file = File('${dir.path}/$name');
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    return part.rename(file.path);
  }

  /// Asks once, in the background and one at a time, for the pictures of
  /// the links among [notes] that have none yet.
  void fillIn(
    Iterable<Note> notes, {
    required bool Function() allowed,
    required Future<void> Function(String, int, String?, String?) onWords,
    int most = 24,
  }) {
    // Nowhere to keep them yet (or ever, in a test): nothing is asked.
    if (_dir == null || !allowed()) return;
    for (final note in notes) {
      if (_queue.length >= most) break;
      final url = note.linkUrl;
      if (note.type != NoteType.link || url == null) continue;
      if (_known.containsKey(note.id) || _asked.contains(note.id)) continue;
      if (_empty[note.id] case final asked?
          when DateTime.now().difference(asked) < _askAgainAfter) {
        continue;
      }
      if (_queue.any((q) => q.$1 == note.id)) continue;
      // A new link has one revision, plus one if a caption was captured
      // with it. Older edited links can still get pictures, but their title
      // (including a title cleared by hand) belongs to the writer.
      final fresh =
          note.title == null && note.rev == (note.caption == null ? 1 : 2);
      _queue.add((note.id, url, fresh ? note.rev : null));
    }
    if (_running || _queue.isEmpty) return;
    _running = true;
    unawaited(() async {
      try {
        // After the screen has settled, never in the way of opening it.
        await Future<void>.delayed(const Duration(seconds: 3));
        while (_queue.isNotEmpty && allowed()) {
          final (id, url, rev) = _queue.removeAt(0);
          if (_asked.contains(id)) continue;
          await fetch(
            id,
            url,
            allowed: allowed,
            onWords: rev == null
                ? null
                : (title, excerpt) => onWords(id, rev, title, excerpt),
          );
        }
      } finally {
        _queue.clear();
        _running = false;
      }
    }());
  }

  /// Lets go of [noteId]'s pictures: the note is gone.
  ///
  /// Never opens the folder for it: deleting a note must not wait on its
  /// pictures. A folder not opened yet this run is swept when it is.
  Future<void> forget(String noteId) async {
    final dir = _dir;
    final had = _known.remove(noteId) != null;
    _empty.remove(noteId);
    if (dir == null) return;
    for (final name in ['cover.jpg', _iconName, 'icon.png', 'none']) {
      try {
        await File('${dir.path}/$noteId.$name').delete();
      } catch (_) {}
    }
    if (had) notifyListeners();
  }

  /// Lets go of the pictures of every note [existsAmong] no longer finds,
  /// asked as one batch: the ids are the sweep's whole question, and one
  /// round trip answers it where one per id used to queue behind every
  /// other command the worker is running at launch.
  Future<void> sweep(
    Future<Set<String>> Function(List<String> noteIds) existsAmong,
  ) async {
    await _folder();
    final ids = {..._known.keys, ..._empty.keys}.toList();
    if (ids.isEmpty) return;
    final existing = await existsAmong(ids);
    for (final id in ids) {
      if (!existing.contains(id)) await forget(id);
    }
  }

  /// Forgets everything: the library was replaced.
  Future<void> clear() async {
    final dir = await _folder();
    _known.clear();
    _empty.clear();
    _asked.clear();
    _queue.clear();
    if (dir != null) {
      try {
        await dir.delete(recursive: true);
        await dir.create(recursive: true);
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Uses [dir], and nothing on disk the app would use (tests).
  @visibleForTesting
  void debugUse(Directory dir) {
    _known.clear();
    _empty.clear();
    _asked.clear();
    _queue.clear();
    _dir = dir;
    _opening = Future.value(dir);
    _load(dir);
  }

  /// [bytes] as the one still frame an icon is kept as (tests).
  @visibleForTesting
  static Uint8List? debugStill(Uint8List bytes) => _stillIcon(bytes);

  /// Puts pictures in place for [noteId], as a fetch would have (tests).
  @visibleForTesting
  void debugRemember(String noteId, {File? cover, File? icon}) {
    _known[noteId] = (cover: cover, icon: icon);
    notifyListeners();
  }
}

/// Whether [picture] comes from [page]'s own site: the same registered
/// name, or the one a known site keeps its pictures on.
bool nexSameSite(Uri page, Uri picture) {
  final a = _siteOf(page.host);
  final b = _siteOf(picture.host);
  if (a.isEmpty || b.isEmpty) return false;
  if (a == b) return true;
  return _pictureHosts[a]?.contains(b) ?? false;
}

const _pictureHosts = <String, Set<String>>{
  'youtube.com': {'ytimg.com', 'ggpht.com'},
  'youtu.be': {'ytimg.com'},
  'github.com': {'githubassets.com', 'githubusercontent.com'},
  'wikipedia.org': {'wikimedia.org'},
  'x.com': {'twimg.com'},
  'twitter.com': {'twimg.com'},
  'instagram.com': {'cdninstagram.com', 'fbcdn.net'},
  't.me': {'telesco.pe'},
  'reddit.com': {'redd.it', 'redditmedia.com', 'redditstatic.com'},
  'aparat.com': {'aparat.cloud', 'aparatcdn.com'},
};

/// The registered part of [host]: `news.bbc.co.uk` → `bbc.co.uk`.
String _siteOf(String host) {
  final parts = host.toLowerCase().split('.')..removeWhere((p) => p.isEmpty);
  if (parts.length < 2) return '';
  final second = parts[parts.length - 2];
  final shared =
      parts.length >= 3 &&
      parts.last.length == 2 &&
      const {
        'co',
        'com',
        'org',
        'net',
        'ac',
        'gov',
        'edu',
        'id',
      }.contains(second);
  return parts.sublist(parts.length - (shared ? 3 : 2)).join('.');
}

/// The pictures re-encoded small, off the main isolate. A cover too small or
/// too oddly shaped to be a picture of the page — a tracking pixel, a
/// banner — is dropped; YouTube's thumbnail loses its letterbox bars.
({Uint8List? cover, Uint8List? icon}) _shrink(
  ({Uint8List? cover, Uint8List? icon, bool youTube}) input,
) {
  Uint8List? cover;
  Uint8List? icon;
  try {
    if (input.cover case final bytes?) {
      // The first frame only: a cover is a still picture.
      var image = img.decodeImage(bytes, frame: 0);
      if (image != null &&
          input.youTube &&
          image.height * 4 >= image.width * 3) {
        // 4:3 with the video's 16:9 between bars.
        final h = (image.width * 9 / 16).round();
        image = img.copyCrop(
          image,
          x: 0,
          y: (image.height - h) ~/ 2,
          width: image.width,
          height: h,
        );
      }
      if (image != null &&
          image.width >= 200 &&
          image.height >= 100 &&
          image.width / image.height <= 3.2 &&
          image.height / image.width <= 2) {
        final small = image.width > NexLinkArt._coverWidth
            ? img.copyResize(image, width: NexLinkArt._coverWidth)
            : image;
        cover = img.encodeJpg(small, quality: 82);
      }
    }
  } catch (_) {}
  try {
    if (input.icon case final bytes?) {
      // The first frame only: a mark that moves reads as one that jumps.
      final image = img.decodeImage(bytes, frame: 0);
      if (image != null && image.width >= 16 && image.height >= 16) {
        final small = image.width > NexLinkArt._iconSize
            ? img.copyResize(
                image,
                width: NexLinkArt._iconSize,
                height: NexLinkArt._iconSize,
              )
            : image;
        icon = img.encodePng(small, singleFrame: true);
      }
    }
  } catch (_) {}
  return (cover: cover, icon: icon);
}

/// [bytes] as one still PNG frame; null when they are not a picture.
Uint8List? _stillIcon(Uint8List bytes) {
  try {
    final image = img.decodeImage(bytes, frame: 0);
    return image == null ? null : img.encodePng(image, singleFrame: true);
  } catch (_) {
    return null;
  }
}
