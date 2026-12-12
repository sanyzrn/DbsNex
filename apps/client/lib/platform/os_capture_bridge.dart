import 'crash_reporter.dart';

import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
// `hide Summary`: nex_core exports one too, and nex_services already
// carries the same guard for the same reason.
import 'package:flutter/foundation.dart' hide Summary;
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'link_capture_preview.dart';
import 'nex_services.dart';

part 'os_capture/os_capture_requests.dart';

/// Bridges Android widget + share-intent into the same capture path as in-app
/// Quick Capture (FR-8 / ADR-027) — zero mandatory fields, auto-save.
class OsCaptureBridge {
  OsCaptureBridge(
    this.services, {
    this.maxAttachmentBytes = defaultMaxAttachmentBytes,
  });

  final NexServices services;
  static const _channel = MethodChannel('nex/os_capture');
  final _events = StreamController<Map<Object?, Object?>>.broadcast();

  /// Ordinary attachments are streamed to disk, up to 500 MiB.
  static const defaultMaxAttachmentBytes = 500 * 1024 * 1024;

  /// Injectable so size checks can be exercised with small files.
  final int maxAttachmentBytes;

  /// Called when something was shared in that Nex will not keep.
  ///
  /// A callback plus [takeRejection] rather than one or the other, because a
  /// share arrives in two different worlds: into a running app, where a
  /// screen is listening, and as the intent that launched it, where the
  /// refusal happens during bootstrap and there is nothing on screen yet.
  /// The reminder launch path already has this exact shape for the same
  /// reason — `onOpenNote` beside `takeLaunchNoteId`.
  void Function(RejectedShare rejection)? onRejected;

  /// Called when the Capture widget's tap asks for the capture sheet.
  ///
  /// Set by the timeline, and null until then — which is most of a cold
  /// start, since a widget tap is what launched the app. Requests arriving
  /// in that window queue for [takeRequest].
  void Function()? onCaptureRequested;

  /// Called when a quick-capture notification button names the kind of
  /// capture. Without it, such a request opens the capture sheet instead.
  void Function(OsCaptureMode mode)? onCaptureModeRequested;

  /// Called when a Timeline widget row asks to open the note it shows.
  void Function(String noteId)? onOpenNoteRequested;

  /// Called when the Recap widget's refresh button asks for a new brief.
  void Function()? onRecapRefreshRequested;

  /// Called when a plain tap on a widget asks for the timeline itself.
  void Function()? onOpenTimelineRequested;

  /// Called when a Cycle widget asks for «Cycle».
  void Function()? onOpenCycleRequested;

  PendingOsRequest? _request;

  /// The request that arrived before anything was listening, once.
  PendingOsRequest? takeRequest() {
    final value = _request;
    _request = null;
    return value;
  }

  /// Hands [request] to a listening screen, or keeps it for one.
  ///
  /// The newest wins, as with [_rejection]: only one payload is ever drained
  /// at launch, so this decides nothing in practice — but two slots on the
  /// same object that disagree about which one they keep is a difference
  /// somebody would eventually have to work out from the source.
  void _dispatch(PendingOsRequest request) {
    final handled = switch (request.kind) {
      PendingOsRequestKind.capture => switch ((
        request.captureMode,
        onCaptureModeRequested,
      )) {
        (final mode?, final open?) => _run(() => open(mode)),
        _ => _call(onCaptureRequested),
      },
      PendingOsRequestKind.refreshRecap => _call(onRecapRefreshRequested),
      PendingOsRequestKind.openTimeline => _call(onOpenTimelineRequested),
      PendingOsRequestKind.openCycle => _call(onOpenCycleRequested),
      PendingOsRequestKind.openNote => switch (onOpenNoteRequested) {
        final open? => _run(() => open(request.noteId!)),
        null => false,
      },
    };
    if (!handled) _request = request;
  }

  /// Runs [handler] if there is one, and says whether it ran.
  static bool _call(void Function()? handler) => switch (handler) {
    final handler? => _run(handler),
    null => false,
  };

  static bool _run(void Function() body) {
    body();
    return true;
  }

  RejectedShare? _rejection;

  /// The refusal without taking it.
  ///
  /// For the one caller that has to decide *how* to say it before it knows
  /// whether it is the one saying it: the silent share window reads this to
  /// build its toast, and only calls [takeRejection] once the platform has
  /// confirmed the window really did close. Where it did not, this is still
  /// the ordinary app, and the timeline's banner is still owed the message.
  RejectedShare? get pendingRejection => _rejection;

  /// Whether [start] drained a share, as opposed to a widget tap or nothing.
  ///
  /// What the silent share window keys off: it exists to receive one thing,
  /// and if that thing never arrived there is nothing to say and nothing to
  /// close for.
  bool get handledLaunchShare => _handledLaunchShare;
  bool _handledLaunchShare = false;

  /// The refusal that happened before anything was listening, once.
  RejectedShare? takeRejection() {
    final value = _rejection;
    _rejection = null;
    return value;
  }

  void _reject(RejectedShare rejection) {
    _rejection = rejection;
    onRejected?.call(rejection);
  }

  Stream<Map<Object?, Object?>> get events => _events.stream;

  /// Whether this platform has the native half of the bridge.
  ///
  /// Only Android registers `nex/os_capture`; the widget, the share target and
  /// the pending-intent queue are all Android concepts. Windows has no
  /// equivalent surface yet.
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Registers the handler and drains anything the native side queued while
  /// Dart was not listening.
  ///
  /// No `isSupported` check any more. The channel is the authority on whether
  /// it exists — the `MissingPluginException` catch below already says so —
  /// and a `Platform.isAndroid` check up here made this method unreachable
  /// from any test, since a widget test runs on the host. That is the same
  /// trade [NexVideoPreview.poster] states in its own doc comment, and the
  /// reason the reminder scheduling path had to be pulled apart before it
  /// could be covered at all.
  String? get duplicateLinkNoteId => _duplicateLink?.noteId;
  ({String requestId, String noteId, String url, String? caption})?
  _duplicateLink;
  void Function()? onDuplicateLink;
  bool openedExistingLink = false;

  /// A duplicate pauses the durable inbox at its current request. Only a
  /// choice to save a copy or open the match acknowledges that request.
  /// Later leaves it in the inbox for a later visit.
  Future<void> resolveDuplicateLink({
    required bool saveCopy,
    required bool openExisting,
  }) async {
    final pending = _duplicateLink;
    if (pending == null) return;
    if (saveCopy) {
      await _captureSharedLink(
        pending.requestId,
        pending.url,
        pending.caption,
        allowDuplicate: true,
      );
      _handledLaunchShare = true;
    }
    await _channel.invokeMethod<void>(
      saveCopy || openExisting ? 'ackPending' : 'holdPending',
      {'requestId': pending.requestId},
    );
    openedExistingLink |= openExisting;
    _duplicateLink = null;
    await _notifySettled();
  }

  bool shareFailed = false;
  Future<void> Function()? onSettled;
  Future<void>? _draining;
  bool _disposed = false;

  Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOsCapture') await _notifySettled();
    });
    await drain();
  }

  Future<void> drain() => _draining ??= _pump().whenComplete(() {
    _draining = null;
  });

  Future<void> _pump() async {
    try {
      while (!_disposed && _duplicateLink == null) {
        final pending = await _channel.invokeMethod<dynamic>('peekPending');
        if (pending is! Map) break;
        final payload = Map<Object?, Object?>.from(pending);
        final id = payload['requestId'] as String;
        final share = _isShare(payload['type'] as String?);
        final retry = _isRetry(payload);
        bool saved;
        try {
          saved = await handle(payload);
        } catch (error) {
          unawaited(NexCrashLog.handled('share.store', error));
          // A share whose note is already in the library was saved, whatever
          // went wrong after: the toast said "could not be stored" over a
          // video that was sitting in the timeline.
          saved = share && await _committed(id);
          if (!saved) {
            // Only this window's own share is this window's to report. An
            // older one left in the inbox — a file whose provider no longer
            // lets Nex read it — used to fail again under every new share,
            // so each share said "could not be stored" while its note sat in
            // the timeline.
            if (!retry) shareFailed = true;
            final giveUp = _exhausted(payload);
            // Keep the request for the next launch, but do not retry forever
            // on a full disk or an expired provider permission.
            await _channel.invokeMethod<void>(
              giveUp ? 'ackPending' : 'deferPending',
              {'requestId': id},
            );
            await NexServices.noteDiagnostic(
              '${giveUp ? 'shared capture abandoned' : 'shared capture failed'}'
              ': ${error.runtimeType}'
              '${error is StateError ? ' (${error.message})' : ''}',
            );
            continue;
          }
        }
        if (_duplicateLink != null) break;
        if (share) {
          _handledLaunchShare |= saved;
          if (!saved && _rejection == null && !retry) shareFailed = true;
        }
        try {
          await _channel.invokeMethod<void>('ackPending', {'requestId': id});
        } on PlatformException catch (error) {
          // The note is committed with its receipt; a delivery that comes
          // back is answered by that receipt, not stored twice.
          await NexServices.noteDiagnostic(
            'share acknowledgement failed: ${error.code}',
          );
        }
        if (!_disposed) _events.add(payload);
      }
    } on MissingPluginException {
      // Desktop has no Android share inbox.
    }
  }

  /// How many times a share is tried before it is let go.
  static const maxAttempts = 3;

  /// Past this, a share still in the inbox is a leftover rather than the one
  /// that opened this window.
  static const _retryAfter = Duration(minutes: 10);

  /// And past this, nothing is going to bring its file back.
  static const _abandonAfter = Duration(days: 7);

  static int _attempts(Map<Object?, Object?> payload) =>
      int.tryParse('${payload['attempts'] ?? ''}') ?? 0;

  static Duration? _age(Map<Object?, Object?> payload) {
    final received = int.tryParse('${payload['receivedAt'] ?? ''}');
    if (received == null) return null;
    return DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(received),
    );
  }

  /// A request tried before, or one that has sat in the inbox since well
  /// before this window opened: not the share the person just made.
  static bool _isRetry(Map<Object?, Object?> payload) =>
      _attempts(payload) > 0 || (_age(payload) ?? Duration.zero) > _retryAfter;

  /// Whether this failure is the last one this request gets.
  static bool _exhausted(Map<Object?, Object?> payload) =>
      _attempts(payload) + 1 >= maxAttempts ||
      (_age(payload) ?? Duration.zero) > _abandonAfter;

  /// Whether share [requestId] already has its note in the library.
  Future<bool> _committed(String requestId) async {
    try {
      return await services.worker.capturedFor(requestId) != null;
    } catch (_) {
      return false;
    }
  }

  Future<void>? _notifications;
  bool _deliveryRequested = false;

  /// Coalesce wake-ups while a batch is running. One hundred native signals
  /// must not become one hundred success toasts or competing finish calls.
  Future<void> _notifySettled() {
    _deliveryRequested = true;
    return _notifications ??= _consumeNotifications().whenComplete(
      () => _notifications = null,
    );
  }

  Future<void> _consumeNotifications() async {
    while (_deliveryRequested && !_disposed) {
      _deliveryRequested = false;
      await drain();
      if (!_disposed) await onSettled?.call();
    }
  }

  /// The payload types that came from another app, rather than from Nex's own
  /// widget. `text_capture` is the widget asking for the capture sheet, which
  /// is the one launch that does want the app on screen.
  static bool _isShare(String? type) =>
      type == 'shared_text' || type == 'shared_photo' || type == 'shared_file';

  Future<bool> handle(Map<Object?, Object?> payload) async {
    final type = payload['type'] as String?;
    switch (type) {
      case 'text_capture':
        _dispatch(
          PendingOsRequest.capture(OsCaptureMode.fromWire(payload['mode'])),
        );
        return false;
      case 'open_note':
        final id = (payload['id'] as String?)?.trim() ?? '';
        if (id.isNotEmpty) _dispatch(PendingOsRequest.openNote(id));
        return false;
      case 'refresh_recap':
        _dispatch(const PendingOsRequest.refreshRecap());
        return false;
      case 'open_timeline':
        _dispatch(const PendingOsRequest.openTimeline());
        return false;
      case 'open_cycle':
        _dispatch(const PendingOsRequest.openCycle());
        return false;
      case 'shared_text':
        final text = (payload['text'] as String?)?.trim() ?? '';
        if (text.isEmpty) throw StateError('The shared text is empty');
        final requestId = payload['requestId'] as String? ?? newUuidV7();
        if (sharedLink(text) case final link?) {
          return _captureSharedLink(requestId, link.url, link.words);
        }
        final note = await services.worker.captureShared({
          'requestId': payload['requestId'] as String? ?? newUuidV7(),
          'type': type!,
          'text': text,
        });
        // Read like a note typed in (AI-11): a shared note was found by
        // meaning only after the next launch's backfill. Never a reason for
        // a committed share to report failure.
        try {
          if (note != null) services.scheduleEnrichment(note.id);
        } catch (_) {}
      case 'shared_photo':
      case 'shared_file':
        final file = await _fetch(payload);
        if (file == null) return false; // Explicit size refusal.
        final name = _resolveOriginalFilename(
          payload['filename'] as String?,
          file.path,
        );
        final dest = await _copyIntoMedia(file, preferredName: name);
        // One of several files shared together, after the first: it joins
        // the note the first became, as an attachment.
        if (await _attachToGroup(payload, type!, dest, name)) {
          return true;
        }
        // Keep the staged file if the database response is lost: the commit
        // may already reference it. An unreferenced file is safer than a
        // successful note pointing at bytes we deleted on an uncertain error.
        final caption = (payload['text'] as String?)?.trim() ?? '';
        final note = await services.worker.captureShared({
          'requestId': payload['requestId'] as String? ?? newUuidV7(),
          'type': type,
          'mediaUri': dest,
          'mediaHash': await _hashOf(dest),
          'filename': name,
          if (payload['mimeType'] is String)
            'mimeType': payload['mimeType'] as String,
          // Telegram and WhatsApp send the words under a video or a photo
          // along with the file; they become its caption.
          if (caption.isNotEmpty) 'caption': caption,
        });
        // Committed. Nothing below may turn a saved share into a failed one.
        try {
          if (note?.mediaUri != dest) await File(dest).delete();
          if (note != null) services.scheduleEnrichment(note.id);
          // A desktop picker hands us the original, not a disposable cache
          // copy. Durable share-inbox files belong to native ackPending, which
          // runs only after the committed receipt. Picker/cache files are
          // disposable.
          if (payload['requestId'] == null &&
              (payload['uri'] != null || isSupported)) {
            await _discardIncoming(file);
          }
        } catch (error) {
          unawaited(
            NexServices.noteDiagnostic(
              'after shared capture: ${error.runtimeType}',
            ),
          );
        }
      default:
        return false;
    }
    // The receipt is durable already. A failed timeline refresh must not
    // turn a successful commit into a failed share or repeat it.
    try {
      await services.refreshTimeline();
    } catch (_) {}
    return true;
  }

  /// Attaches [dest] to the note the first of its group became, when it is
  /// one of several files shared at once and not the first. False when it
  /// should be a note of its own: not in a group, the first of one, or a
  /// group whose first never became a note — refused as too large, or
  /// deleted since — so the file is kept either way.
  ///
  /// The same file arriving twice (a delivery repeated before it was
  /// acknowledged) is attached once.
  Future<bool> _attachToGroup(
    Map<Object?, Object?> payload,
    String type,
    String dest,
    String name,
  ) async {
    final first = payload['groupFirst'] as String?;
    final requestId = payload['requestId'] as String?;
    if (first == null || requestId == null || first == requestId) {
      return false;
    }
    final host = await services.worker.capturedFor(first);
    if (host == null || host.deletedAt != null) return false;
    final hash = await _hashOf(dest);
    final already = await services.attachmentsFor(host.id);
    if (already.any((attachment) => attachment.mediaHash == hash)) {
      if (!already.any((attachment) => attachment.mediaUri == dest)) {
        await File(dest).delete();
      }
      return true;
    }
    final attached = await services.attachStored(
      host.id,
      mediaUri: dest,
      mediaHash: hash,
      kind: type == 'shared_photo' ? AttachmentKind.photo : AttachmentKind.file,
      name: name,
      mimeType: payload['mimeType'] as String?,
      // The share that carries this attachment refreshes the timeline once
      // when all of its files have landed; one read per file bought nothing
      // the last one did not have.
      refresh: false,
    );
    return attached != null;
  }

  Future<bool> _captureSharedLink(
    String requestId,
    String url,
    String? caption, {
    bool allowDuplicate = false,
  }) async {
    final result = await services.captureLinkRequest(
      requestId,
      url,
      caption: caption,
      allowDuplicate: allowDuplicate,
    );
    if (result.duplicateId case final noteId?) {
      _duplicateLink = (
        requestId: requestId,
        noteId: noteId,
        url: url,
        caption: caption,
      );
      onDuplicateLink?.call();
      return false;
    }
    if (result.note case final Note note when result.created) {
      unawaited(nexReadCapturedLink(services, note));
      try {
        services.scheduleEnrichment(note.id);
      } catch (_) {}
    }
    try {
      await services.refreshTimeline();
    } catch (_) {
      // The share has already committed.
    }
    return true;
  }

  /// The file a share refers to, in hand and inside the limit — or null,
  /// meaning it was refused, or there was nothing to fetch.
  ///
  /// A payload arrives in one of two shapes, and both are legitimate. A share
  /// intent carries a `uri` and the provider's own account of the file: the
  /// bytes have not moved yet, so a file over the limit is refused here for
  /// the cost of a cursor query. The in-app file picker carries a `path`,
  /// because `ACTION_OPEN_DOCUMENT` has already produced a copy by the time
  /// its result comes back.
  ///
  /// This is the fix for a refusal that took as long as an acceptance. The
  /// native side used to copy every shared file into the cache before Dart
  /// was told the first thing about it, so refusing a two-gigabyte video
  /// meant writing two gigabytes to disk, measuring them, deleting them, and
  /// only then saying the file was too big — with the app apparently frozen
  /// throughout, and on a cold start with the splash screen still up.
  Future<File?> _fetch(Map<Object?, Object?> payload) async {
    final name = payload['filename'] as String?;
    // What the provider says before anything is copied. -1, or absent, means
    // it would not say — then the only way to know is to fetch and measure,
    // which is what happened to every file before this.
    final declared = int.tryParse('${payload['size'] ?? ''}') ?? -1;
    if (declared > maxAttachmentBytes) {
      _reject(
        RejectedShare(
          filename: _refusedName(name, payload['uri'] as String?),
          bytes: declared,
          limit: maxAttachmentBytes,
        ),
      );
      // Nothing was copied, so there is nothing to take back.
      return null;
    }
    final path =
        payload['path'] as String? ??
        await _copyShared(
          payload['uri'] as String?,
          payload['requestId'] as String?,
        );
    if (path == null) throw StateError('Could not read the shared attachment');
    final file = File(path);
    if (!file.existsSync()) throw StateError('Shared attachment is missing');
    // The backstop, for a provider that would not name a size and for the
    // picker's already-copied path. Same rule, later and more expensively.
    if (await _refuseIfTooLarge(
      file,
      name,
      disposable: payload['uri'] != null || isSupported,
    )) {
      return null;
    }
    return file;
  }

  /// Asks the native side to copy the shared file out of its provider.
  ///
  /// Null on every failure, including a platform with no native half: the
  /// caller does the same thing about all of them, which is to capture
  /// nothing and leave the library alone.
  Future<String?> _copyShared(String? uri, String? requestId) async {
    if (uri == null) return null;
    try {
      return await _channel.invokeMethod<String>('copyShared', <String, Object>{
        'uri': uri,
        'requestId': ?requestId,
      });
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// What to call a file in the refusal message when there is no copy of it
  /// on disk to fall back on.
  static String _refusedName(String? provided, String? uri) {
    final name = provided?.trim();
    if (name != null && name.isNotEmpty) return p.basename(name);
    final segments = uri == null
        ? const <String>[]
        : Uri.tryParse(uri)?.pathSegments ?? const <String>[];
    final last = segments.isEmpty ? '' : segments.last;
    return last.isEmpty ? 'file' : last;
  }

  /// Pick a file: the platform channel on Android, the system dialog elsewhere.
  ///
  /// This was channel-only, so the File capture option threw
  /// MissingPluginException on Windows — the one capture type that had no
  /// working path there. `file_selector` is already a dependency and has an
  /// endorsed Windows implementation; the media picker has been using it for
  /// images all along.
  static Future<PickedOsFile?> pickFile({
    Future<XFile?> Function()? selectFile,
    bool backup = false,
  }) async {
    // BackupScreen calls this only on Android. A backup uses the same picker
    // but can be much larger than the attachment limit.
    if (!backup && !isSupported) {
      final file = await (selectFile ?? openFile)();
      if (file == null) return null;
      final bytes = await file.length();
      if (bytes > defaultMaxAttachmentBytes) {
        throw AttachmentSizeException(
          RejectedShare(
            filename: file.name,
            bytes: bytes,
            limit: defaultMaxAttachmentBytes,
          ),
        );
      }
      return PickedOsFile(
        path: file.path,
        filename: file.name,
        mimeType: file.mimeType,
      );
    }
    final result = await _channel.invokeMethod<dynamic>(
      'pickFile',
      backup ? {'backup': true} : null,
    );
    if (result == null) return null;
    if (result is String) {
      // Legacy string path — basename may be a cache placeholder.
      return PickedOsFile(
        path: result,
        filename: _humanizeBasename(p.basename(result)),
        mimeType: null,
      );
    }
    if (result is Map) {
      if (result['error'] == 'too_large') {
        throw AttachmentSizeException(
          RejectedShare(
            filename: result['filename'] as String? ?? 'file',
            bytes:
                int.tryParse('${result['size']}') ??
                defaultMaxAttachmentBytes + 1,
            limit: defaultMaxAttachmentBytes,
          ),
        );
      }
      if (result['error'] == 'storage') {
        throw PlatformException(code: 'backup_storage');
      }
      if (result['error'] != null) {
        throw PlatformException(code: 'attachment_unreadable');
      }
      final path = result['path'] as String?;
      if (path == null) return null;
      return PickedOsFile(
        path: path,
        filename: _resolveOriginalFilename(result['filename'] as String?, path),
        mimeType: result['mimeType'] as String?,
      );
    }
    return null;
  }

  /// Whether [file] is too heavy to keep, refusing it if so.
  ///
  /// Checked here rather than on the Android side, where the size is also
  /// available. This is the one place both ways in meet — a share intent and
  /// the in-app file picker both arrive at [handle] — so it is the one place
  /// the rule can be stated once, and the only one a test on a host can
  /// reach.
  ///
  /// The expensive half of the rule, and no longer the usual one. It applies
  /// to a file already on disk: the picker's copy, or a share whose provider
  /// would not name a size. When the size is known, [_fetch] refuses before
  /// anything is copied and this is never reached. [_discardIncoming] takes
  /// back the copy in the cases where one was made.
  Future<bool> _refuseIfTooLarge(
    File file,
    String? name, {
    required bool disposable,
  }) async {
    final bytes = await file.length();
    if (bytes <= maxAttachmentBytes) return false;
    _reject(
      RejectedShare(
        filename: name?.trim().isNotEmpty == true
            ? p.basename(name!.trim())
            : p.basename(file.path),
        bytes: bytes,
        limit: maxAttachmentBytes,
      ),
    );
    if (disposable) await _discardIncoming(file);
    return true;
  }

  /// Removes the copy the native side left in the cache.
  ///
  /// `copyUri` writes every shared file into `cacheDir/shared` before Dart
  /// ever sees it, and nothing deleted it afterwards — so each share cost
  /// twice what it kept, and the second copy stayed until Android decided to
  /// reclaim the cache. Called once the file is safely in the media
  /// directory, and also when it was refused, which is the case where keeping
  /// it would be pure waste.
  ///
  /// Deliberately silent about failure. This is the copy, never the original:
  /// the app is handed a content URI it cannot write through, so what it
  /// deletes here is always something it made itself. Nothing the person
  /// shared is at risk, and a cache file that will not delete is Android's to
  /// sweep, not a reason to fail a capture that already succeeded.
  Future<void> _discardIncoming(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Left for the OS.
    }
  }

  /// The content hash of the file just written, or a failure.
  ///
  /// Not `?? ''`. The hash is what tells two copies of the same attachment
  /// apart from two different ones, so an empty string is not a missing
  /// value — it is a value that every un-hashable attachment would share,
  /// which is the one answer that makes them look identical to each other.
  /// The file was created a moment ago by [_copyIntoMedia]; if it cannot be
  /// read now, the capture should fail loudly rather than store a note whose
  /// identity is a lie.
  Future<String> _hashOf(String path) async {
    final hash = await sha256OfFile(path);
    if (hash == null) {
      throw StateError('the media copy could not be read back');
    }
    return hash;
  }

  /// Puts the shared file where the library keeps its media, and answers where.
  ///
  /// `source.copy` rather than reading the bytes and writing them back. What
  /// arrives here is whatever somebody shared into the app, and a two-gigabyte
  /// video is an ordinary thing to share: the old shape read the whole file
  /// into the heap, handed the same list to `writeAsBytes`, and then made a
  /// second full copy of it for the hash. Four gigabytes of peak for a
  /// two-gigabyte file, on a phone — reported as an out-of-memory error on
  /// the launch that tried to finish the share. `copy` streams it and holds
  /// none of it.
  Future<String> _copyIntoMedia(File source, {String? preferredName}) async {
    final base = preferredName?.trim().isNotEmpty == true
        ? p.basename(preferredName!.trim())
        : _humanizeBasename(p.basename(source.path));
    final extension = p.extension(base);
    final safeExtension = RegExp(r'^\.[a-zA-Z0-9]{1,10}$').hasMatch(extension)
        ? extension
        : '';
    final name = 'media-${newUuidV7()}$safeExtension';
    final dest = File('${services.mediaDir}/$name');
    await source.copy(dest.path);
    return dest.path;
  }

  static String _resolveOriginalFilename(String? provided, String path) {
    if (provided != null && provided.trim().isNotEmpty) {
      return p.basename(provided.trim());
    }
    return _humanizeBasename(p.basename(path));
  }

  /// Strip leading `timestamp-` prefixes from cache copies when no better name.
  static String _humanizeBasename(String name) {
    final stripped = name.replaceFirst(RegExp(r'^\d{10,}-'), '');
    if (stripped.isNotEmpty && !stripped.endsWith('.bin')) return stripped;
    return name;
  }

  void dispose() {
    _disposed = true;
    _channel.setMethodCallHandler(null);
    _events.close();
  }
}

class PickedOsFile {
  const PickedOsFile({
    required this.path,
    required this.filename,
    this.mimeType,
  });

  final String path;
  final String filename;
  final String? mimeType;
}

/// The optional quick-capture notification, on or off (W5.2).
///
/// Kept natively too, so it survives a reboot with no engine running; this
/// only tells the platform what the setting now is.
class QuickCaptureNotification {
  static const _channel = MethodChannel('nex/os_capture');

  static Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setQuickCaptureNotification', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Tests, and any host without the Android side.
    } on PlatformException {
      // A notification that could not be posted is not worth a crash.
    }
  }
}

/// A refused file, distinct from cancelling the system picker.
class AttachmentSizeException implements Exception {
  const AttachmentSizeException(this.rejection);
  final RejectedShare rejection;
}
