import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../app_version.dart';
import 'db_worker_error.dart';

/// A local-only crash log: no network call, no third-party SDK, ever.
///
/// A ring buffer of the last few crashes in one small text file the person
/// can look at or hand over themselves — see AboutScreen's "Share
/// diagnostics" — rather than a service silently deciding a stack trace
/// belongs on someone else's server. Nothing here runs unless [install] is
/// called, and nothing it writes ever leaves the device on its own.
class NexCrashLog {
  const NexCrashLog(this.file);

  final File file;
  static Future<void> _handledTail = Future<void>.value();
  static final _writes = <String, Future<void>>{};

  /// This isolate's last known entries for each log file, as they sit on
  /// disk after a write through [_append].
  ///
  /// The note path used to re-read the whole file, re-run the redaction
  /// passes over every old entry, and rewrite the whole file for each new
  /// line — the launch reminder sweep writes a diagnostic per re-armed
  /// reminder, so a phone with a hundred of them read, regexed and rewrote
  /// the capped file a hundred times in its first seconds. The entries are
  /// kept in memory instead: a new distinct line appends to the file in one
  /// small write, and only a line that collapses into an earlier one (the
  /// counted repeat) or crosses a bound pays for the full rewrite. The
  /// worker isolate keeps its own cache for its own log, exactly as it
  /// keeps its own `_writes` chain today.
  static final _entriesCache = <String, List<String>>{};

  /// Wait for this file's queued diagnostics before reading/exporting it.
  Future<void> flush() => _writes[file.absolute.path] ?? Future<void>.value();

  /// Only a stable code location and exception type: never SQL, note content,
  /// credentials or provider response bodies. Existing bounds/dedup apply.
  ///
  /// [detail] is for a short, fixed word the caller chose — a failure kind or
  /// a status code — never text that came from a person, a note or a reply.
  static Future<void> handled(String where, Object error, {String? detail}) {
    final type = error is DbWorkerException
        ? '${error.kind.name}/${error.sourceType}'
        : error.runtimeType.toString();
    final next = _handledTail.then((_) async {
      try {
        await (await open()).note(
          'Handled $where: $type${detail == null ? '' : ' ($detail)'}',
        );
      } catch (_) {
        // Diagnostics must never break the original recovery path.
      }
    });
    return _handledTail = next;
  }

  /// Bounds on what the file keeps, so it never grows forever.
  ///
  /// Crashes and the plain notes the app writes alongside them are kept
  /// apart. When one shared limit of twenty held both, a reminder
  /// rescheduled on every launch filled it with twenty copies of the same
  /// line and pushed every real crash out (1.93.5).
  static const maxCrashes = 100;
  static const maxNotes = 50;

  /// The whole file, in characters. Oldest notes go first, then the oldest
  /// crashes.
  static const maxChars = 256 * 1024;

  /// What one diagnostics report attached to feedback may carry: the newest
  /// entries that fit.
  static const maxShareChars = 16 * 1024;

  static const _separator = '\n\x1e\n';

  /// The log in [directory], for an isolate that cannot ask the platform for
  /// the application support folder (the database worker).
  factory NexCrashLog.inDirectory(String directory) =>
      NexCrashLog(File(p.join(directory, 'crash_log.txt')));

  /// Records a fact without a thrown error: a failure the app handled by
  /// itself, such as a provider's refusal or an analysis that came back empty.
  static Future<void> failed(String where, String detail) {
    final next = _handledTail.then((_) async {
      try {
        await (await open()).note('Failed $where ($detail)');
      } catch (_) {
        // Diagnostics must never break the original recovery path.
      }
    });
    return _handledTail = next;
  }

  static Future<NexCrashLog> open() async {
    final dir = await getApplicationSupportDirectory();
    return NexCrashLog(File(p.join(dir.path, 'crash_log.txt')));
  }

  /// Wires both of Flutter's global error surfaces into this log.
  ///
  /// [FlutterError.onError] catches build/layout/paint errors the framework
  /// reports on its own; [PlatformDispatcher.onError] catches everything
  /// else — a throw outside a widget build, in a microtask, in a platform
  /// channel callback. Neither existed before this: an uncaught error simply
  /// vanished unless a debugger happened to be attached at the time.
  ///
  /// Chains onto whatever handler was already installed rather than
  /// replacing it, so `FlutterError.presentError`'s red screen in debug
  /// builds keeps working exactly as before.
  void install() {
    final previousFlutterOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      _record(
        details.exception,
        details.stack ?? StackTrace.current,
        context: details.context?.toString(),
      );
      previousFlutterOnError?.call(details);
    };

    final dispatcher = PlatformDispatcher.instance;
    final previousPlatformOnError = dispatcher.onError;
    dispatcher.onError = (error, stack) {
      _record(error, stack);
      // Preserves whatever happened before this existed: nothing was
      // registered, so the engine's own default handling — printing to the
      // console — still runs. This only ever adds a side effect, never
      // removes one.
      return previousPlatformOnError?.call(error, stack) ?? false;
    };
  }

  /// Records something that is not a crash.
  ///
  /// The same file, because it is the file "Share diagnostics" sends: a fact
  /// that only matters when something has already gone wrong belongs where
  /// someone will actually find it. Best-effort and capped like everything
  /// else here.
  Future<void> note(String message) =>
      _append('${DateTime.now().toUtc().toIso8601String()}\n$message');

  void _record(Object error, StackTrace stack, {String? context}) {
    // A logging failure must never become the crash it was trying to record.
    try {
      final entry = StringBuffer()
        ..writeln(DateTime.now().toUtc().toIso8601String())
        ..writeln('Nex $nexAppVersion on ${Platform.operatingSystem}')
        // Exception text can carry SQL values, note text or provider replies.
        // Published builds retain the exception type and stack only.
        ..writeln(
          kReleaseMode ? error.runtimeType.toString() : error.toString(),
        );
      if (!kReleaseMode && context != null) entry.writeln('while: $context');
      entry.write(stack);
      unawaited(_append(entry.toString()));
    } catch (_) {
      // Nothing to do: the log is best-effort, not the point of the app.
    }
  }

  Future<void> _append(String entry) {
    final path = file.absolute.path;
    final previous = _writes[path] ?? Future<void>.value();
    final next = previous.then((_) async {
      try {
        var entries = _entriesCache[path];
        if (entries == null) {
          final existing = await file.exists() ? await file.readAsString() : '';
          _entriesCache[path] = entries = existing
              .split(_separator)
              .where((value) => value.trim().isNotEmpty)
              .toList();
        }
        // Work on a copy: dedupe and bounds below rewrite the list, and the
        // cache must keep the last state they left, not an in-progress one.
        final before = entries.length;
        final working = [...entries, entry];
        _dedupeNote(working);
        final kept = _bounded(working);
        _entriesCache[path] = kept;
        await file.parent.create(recursive: true);
        // The fast path: a new line unlike any old one, with room to spare.
        // It appends the one redacted entry rather than re-reading,
        // re-redacting and rewriting every entry the log already holds —
        // each of those was redacted on the way in (see [redact], which is
        // idempotent), so appending the newcomer produces byte-for-byte the
        // same file the full rewrite would. `before > 0` keeps the first
        // entry of a fresh log on the rewriting path, where a rewrite is a
        // plain write anyway and no separator is needed.
        final appendedCleanly =
            kept.length == before + 1 && kept.last == entry && before > 0;
        if (appendedCleanly) {
          await file.writeAsString(
            _separator + redact(entry),
            mode: FileMode.append,
          );
        } else {
          await file.writeAsString(kept.map(redact).join(_separator));
        }
      } catch (_) {
        // A failed diagnostics write cannot poison the queue or recovery.
      }
    });
    _writes[path] = next;
    unawaited(
      next.then((_) {
        if (identical(_writes[path], next)) _writes.remove(path);
      }),
    );
    return next;
  }

  List<String> _entries() {
    final existing = file.existsSync() ? file.readAsStringSync() : '';
    return existing
        .split(_separator)
        .where((e) => e.trim().isNotEmpty)
        .toList();
  }

  /// A crash names the app version on its second line; anything else is a
  /// note.
  static bool isCrash(String entry) {
    final lines = entry.split('\n');
    return lines.length > 1 && lines[1].startsWith('Nex ');
  }

  static final _repeat = RegExp(r'^(\S+) · ×(\d+) since (\S+)$');

  /// A note identical to an earlier one replaces it, counted, at the end:
  /// "the same thing happened again" is one line, not one line per launch.
  static void _dedupeNote(List<String> entries) {
    final latest = entries.last;
    if (isCrash(latest)) return;
    final split = latest.indexOf('\n');
    if (split < 0) return;
    final stamp = latest.substring(0, split);
    final body = latest.substring(split + 1);
    for (var i = entries.length - 2; i >= 0; i--) {
      final old = entries[i];
      if (isCrash(old)) continue;
      final at = old.indexOf('\n');
      if (at < 0 || old.substring(at + 1) != body) continue;
      final head = old.substring(0, at);
      final match = _repeat.firstMatch(head);
      final count = match == null ? 2 : int.parse(match.group(2)!) + 1;
      final first = match == null ? head : match.group(3)!;
      entries
        ..removeAt(i)
        ..removeLast()
        ..add('$stamp · ×$count since $first\n$body');
      return;
    }
  }

  static List<String> _bounded(List<String> entries) {
    var crashes = entries.where(isCrash).length;
    var notes = entries.length - crashes;
    final kept = <String>[];
    // Oldest first: drop from the front until each kind is within its limit.
    for (final entry in entries) {
      if (isCrash(entry) ? crashes > maxCrashes : notes > maxNotes) {
        if (isCrash(entry)) {
          crashes--;
        } else {
          notes--;
        }
        continue;
      }
      kept.add(entry);
    }
    var size = kept.fold<int>(0, (n, e) => n + e.length + _separator.length);
    for (final crashPass in [false, true]) {
      for (var i = 0; i < kept.length && size > maxChars;) {
        if (isCrash(kept[i]) == crashPass) {
          size -= kept[i].length + _separator.length;
          kept.removeAt(i);
        } else {
          i++;
        }
      }
    }
    return kept;
  }

  /// The newest entries, redacted, up to [maxShareChars]: what "Attach the
  /// diagnostics report" in the feedback sheet shows and sends. Null when
  /// there is nothing to attach.
  String? shareable() {
    final entries = _entries();
    if (entries.isEmpty) return null;
    final picked = <String>[];
    var size = 0;
    for (final entry in entries.reversed) {
      final clean = redact(entry);
      if (size + clean.length > maxShareChars) break;
      picked.insert(0, clean);
      size += clean.length + 2;
    }
    if (picked.isEmpty) {
      final newest = redact(entries.last);
      return newest.substring(newest.length - maxShareChars);
    }
    return picked.join('\n\n');
  }

  static String redact(String text) => text
      .replaceAll(_urlPattern, '[url]')
      .replaceAll(_credentialPattern, '[credential]')
      .replaceAllMapped(_secretPattern, (m) => '${m[1]}=[redacted]');

  /// Compiled once. These ran per entry per append — three fresh `RegExp`
  /// objects for every old line of the log, every time a new line arrived.
  static final _urlPattern = RegExp(r'https?://[^\s<>]+', caseSensitive: false);
  static final _credentialPattern = RegExp(
    // Bearer tokens, OpenAI `sk-…` keys, and Google `AIza…` keys — which
    // carry no prefix a pattern could otherwise hang off, so their own
    // lead-in is the tell. The character class runs on past the key's own
    // length rather than stopping short of it.
    r'(?:Bearer\s+|\bsk-|AIza)[A-Za-z0-9_.\-]+',
    caseSensitive: false,
  );
  static final _secretPattern = RegExp(
    r'(api[_-]?key|token|authorization|password)\s*[:=]\s*[^\s,;]+',
    caseSensitive: false,
  );
}
