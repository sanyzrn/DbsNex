import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

/// Per-editor recovery, separate from quick capture's automatic recovery.
/// A draft is removed only by an explicit discard or a successful save.
class EditorDrafts {
  EditorDrafts(this.root);
  final String root;
  File _file(String key) =>
      File(p.join(root, '${sha256.convert(utf8.encode(key))}.json'));
  Map<String, dynamic>? read(String key) {
    if (_soon[key] case final waiting?) return waiting;
    try {
      final value = jsonDecode(_file(key).readAsStringSync());
      return value is Map<String, dynamic> ? value : null;
    } catch (_) {
      return null;
    }
  }

  final _soon = <String, Map<String, dynamic>>{};
  final _textGeneration = <String, int>{};
  Timer? _timer;

  /// [write], at most once per 300 ms, flushed off the UI isolate so typing
  /// and crop-handle drags never block on a synchronous fsync (PERF-03).
  /// [read] sees the waiting value; [flushPending] writes synchronously when
  /// the app moves to the background or a sheet closes.
  void writeSoon(String key, Map<String, dynamic> value) {
    _soon[key] = value;
    _textGeneration[key] = (_textGeneration[key] ?? 0) + 1;
    _timer ??= Timer(const Duration(milliseconds: 300), _flushSoonAsync);
  }

  void _flushSoonAsync() {
    _timer = null;
    final entries = [
      for (final entry in _soon.entries)
        (
          key: entry.key,
          value: entry.value,
          generation: _textGeneration[entry.key] ?? 0,
        ),
    ];
    for (final entry in entries) {
      unawaited(_writeAsync(entry.key, entry.value, entry.generation));
    }
  }

  Future<void> _writeAsync(
    String key,
    Map<String, dynamic> value,
    int generation,
  ) async {
    final file = _file(key);
    final staging = File('${file.path}.$generation.tmp');
    try {
      await file.parent.create(recursive: true);
      await staging.writeAsString(jsonEncode(value), flush: true);
      if (_textGeneration[key] == generation) {
        staging.renameSync(file.path);
        _soon.remove(key);
      }
    } catch (_) {
      // Keep the latest value in memory for the next flush or lifecycle pause.
    } finally {
      try {
        if (staging.existsSync()) staging.deleteSync();
      } catch (_) {}
    }
  }

  /// Writes every draft [writeSoon] is still holding.
  void flushPending() {
    _timer?.cancel();
    _timer = null;
    final soon = Map.of(_soon);
    for (final MapEntry(:key, :value) in soon.entries) {
      try {
        write(key, value);
      } catch (_) {
        // Retain the latest value in memory. A lifecycle flush or a later
        // keystroke can retry after a transient filesystem failure, and read
        // still offers recovery while this process is alive. Do not spin a
        // retry timer against unavailable storage.
      }
    }
  }

  void write(String key, Map<String, dynamic> value) {
    _textGeneration[key] = (_textGeneration[key] ?? 0) + 1;
    final file = _file(key);
    file.parent.createSync(recursive: true);
    final staging = File('${file.path}.tmp');
    staging.writeAsStringSync(jsonEncode(value), flush: true);
    staging.renameSync(file.path);
    // Only a successful publish supersedes a queued value. Otherwise an old
    // debounce could overwrite a newer explicit checkpoint on the next flush.
    _soon.remove(key);
  }

  Uint8List? readImage(String key) {
    try {
      return File('${_file(key).path}.image').readAsBytesSync();
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readImageAsync(String key) async {
    try {
      return await File('${_file(key).path}.image').readAsBytes();
    } catch (_) {
      return null;
    }
  }

  final _imageGeneration = <String, int>{};

  /// Keeps a picture for recovery, off the UI thread (PERF-07).
  ///
  /// A photo is megabytes, and writing and flushing it synchronously froze
  /// the frame between picking it and seeing it. Asynchronous file writes
  /// run on Dart's I/O threads. A [clear] that lands while the write is
  /// still going wins: the finished file is dropped instead of published.
  Future<void> writeImage(String key, Uint8List bytes) async {
    final generation = (_imageGeneration[key] ?? 0) + 1;
    _imageGeneration[key] = generation;
    final target = File('${_file(key).path}.image');
    final staging = File('${target.path}.$generation.tmp');
    try {
      await target.parent.create(recursive: true);
      await staging.writeAsBytes(bytes, flush: true);
      // Only the atomic rename runs synchronously. A clear or a newer write
      // cannot interleave between checking ownership and publishing.
      if (_imageGeneration[key] == generation) staging.renameSync(target.path);
    } finally {
      if (staging.existsSync()) staging.deleteSync();
    }
  }

  void clear(String key) {
    _soon.remove(key);
    _textGeneration[key] = (_textGeneration[key] ?? 0) + 1;
    _imageGeneration[key] = (_imageGeneration[key] ?? 0) + 1;
    final file = _file(key);
    // The staging files a crash or a racing write can leave behind are not
    // drafts, but they are disk the next clear should not keep. The photo
    // writer stages as `.image.<generation>.tmp` — a generation number is
    // what keeps a racing clear from publishing — so the files to sweep are
    // every leftover on that pattern, not one spelling of it.
    final leftoverNames = <String>{
      file.path,
      '${file.path}.tmp',
      '${file.path}.image',
      '${file.path}.image.tmp',
      for (final staging in _leftoverStaging(file)) staging.path,
    };
    for (final path in leftoverNames) {
      final leftover = File(path);
      if (leftover.existsSync()) leftover.deleteSync();
    }
  }

  /// The abandoned photo staging files in [file]'s directory.
  ///
  /// A crash between the async `writeAsBytes` and the atomic rename leaves a
  /// `.image.<generation>.tmp` that nothing else ever removes: the writer's
  /// own `finally` is gone with the process, and the generation the clear
  /// bumps only stops a *future* write from publishing. Found by prefix and
  /// suffix rather than a glob, so the directory is listed once and no
  /// pattern engine runs per file. A listing failure keeps clear working on
  /// the files it knows by name.
  List<File> _leftoverStaging(File file) {
    final prefix = '${file.path}.image.';
    try {
      return file.parent.listSync(followLinks: false).whereType<File>().where((
        staging,
      ) {
        final path = staging.path;
        return path.length > prefix.length + 4 &&
            path.startsWith(prefix) &&
            path.endsWith('.tmp');
      }).toList();
    } on FileSystemException {
      return const <File>[];
    }
  }
}
