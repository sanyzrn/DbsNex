import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';

import 'support/in_process_db.dart';

/// Models the native inbox and its request-specific acknowledgements.
class _FakeNativeSide {
  _FakeNativeSide(this.cacheDir) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'peekPending':
              return queue.values
                  .where((p) => !deferred.contains(p['requestId']))
                  .firstOrNull;
            case 'ackPending':
              queue.remove((call.arguments as Map)['requestId']);
              return null;
            case 'holdPending':
            case 'deferPending':
              deferred.add((call.arguments as Map)['requestId'] as String);
              return null;
            case 'copyShared':
              // What `copyUri` does: read the provider's stream through to a
              // file in the cache and answer where it landed. Modelled rather
              // than stubbed, because the point of the split is *when* this
              // runs — a payload refused on its declared size must never
              // reach it at all.
              final uri =
                  (call.arguments as Map<Object?, Object?>)['uri'] as String?;
              final parsed = uri == null ? null : Uri.parse(uri);
              // `File.fromUri`, not `File(parsed.path)`: the path component of
              // `file:///C:/Users/...` is `/C:/Users/...`, which Windows cannot
              // open, so on a Windows host every share looked like a missing
              // file and the tests asserting a captured note failed there.
              // `fromUri` is the exact inverse of the `Uri.file` the tests
              // build these with, on every platform.
              final source = parsed == null || parsed.scheme != 'file'
                  ? null
                  : File.fromUri(parsed);
              if (source == null || !source.existsSync()) return null;
              final copy = File(
                p.join(
                  cacheDir.path,
                  '${DateTime.now().microsecondsSinceEpoch}-'
                  '${p.basename(source.path)}',
                ),
              );
              await source.copy(copy.path);
              copied.add(copy.path);
              return copy.path;
            default:
              return null;
          }
        });
  }

  /// Where the copies land, standing in for `cacheDir/shared`.
  final Directory cacheDir;

  /// Every file this side has been asked to copy out, in order.
  final copied = <String>[];

  static const _channel = MethodChannel('nex/os_capture');

  /// Exactly the field `MainActivity.enqueue` writes.
  final queue = <String, Map<String, String>>{};
  final deferred = <String>{};
  set pending(Map<String, String>? value) {
    if (value == null) return;
    final id = value['requestId'] ?? newUuidV7();
    queue[id] = {...value, 'requestId': id};
  }

  final calls = <String>[];

  /// What `enqueue(value, live = true)` does: queue it *and* push it.
  Future<void> shareLive(Map<String, String> payload) async {
    pending = payload;
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          _channel.name,
          _channel.codec.encodeMethodCall(MethodCall('onOsCapture', payload)),
          // No reply wanted. `setMockMethodCallHandler` (outbound) and this
          // (inbound) are separate maps on the same channel, which is what
          // lets one fake stand in for both halves of the native side.
          null,
        );
  }

  void dispose() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  }
}

/// Commits the share and then loses the answer, the way a closing window or
/// a failed step after the commit does.
class _LostAnswerDb extends InProcessDb {
  _LostAnswerDb({required super.dbPath, required super.deviceId});

  @override
  Future<Note?> captureShared(Map<String, String> payload) async {
    await super.captureShared(payload);
    throw StateError('the answer was lost');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late InProcessDb db;
  late NexServices services;
  late _FakeNativeSide native;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('nex_os_capture_');
    final dbPath = p.join(tmp.path, 'nex.sqlite');
    final mediaDir = p.join(tmp.path, 'media');
    final backupDir = p.join(tmp.path, 'backups');
    Directory(mediaDir).createSync(recursive: true);
    Directory(backupDir).createSync(recursive: true);
    db = InProcessDb(dbPath: dbPath, deviceId: 'test');
    services = NexServices.forTest(
      worker: db,
      deviceId: 'test',
      preferences: await NexPreferences.load(),
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: dbPath,
      mediaDir: mediaDir,
      backupDir: backupDir,
    );
    native = _FakeNativeSide(
      Directory(p.join(tmp.path, 'cache'))..createSync(),
    );
  });

  tearDown(() async {
    native.dispose();
    await services.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  const sharedUrl = 'https://example.com:443/A?b=2&a=1#section';
  const sharedLink = {
    'type': 'shared_text',
    'text': 'پیوند خواندنی\n$sharedUrl',
    'requestId': 'pending-link',
  };

  testWidgets(
    'a cold Android Share opens a matching note from a Persian prompt',
    (tester) async {
      native.pending = sharedLink;
      final preferences = await NexPreferences.load();
      await preferences.setLocale('fa');
      await preferences.completeOnboarding();
      await preferences.completeTour();
      final original = (await services.captureLink(sharedUrl))!;
      final bridge = OsCaptureBridge(services);
      addTearDown(bridge.dispose);
      // Android can deliver the share while the app is still bootstrapping.
      await bridge.start();
      expect(bridge.duplicateLinkNoteId, original.id);
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences, osCapture: bridge),
      );
      await tester.pumpAndSettle();
      final title = find.text('این پیوند قبلاً ذخیره شده');
      expect(title, findsOneWidget);
      expect(Directionality.of(tester.element(title)), TextDirection.rtl);
      expect(native.calls, isNot(contains('ackPending')));
      expect((await db.timeline(limit: 5)).single.id, original.id);
      final l10n = AppLocalizations.of(tester.element(title));
      await tester.tap(find.text(l10n.duplicateLinkOpen));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
        original.id,
      );
      expect(native.queue, isEmpty);
      expect((await db.timeline(limit: 5)).single.rev, original.rev);
    },
  );

  testWidgets('discard acknowledges just the duplicate Android Share', (
    tester,
  ) async {
    native.pending = sharedLink;
    final preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    await preferences.completeOnboarding();
    await preferences.completeTour();
    final original = (await services.captureLink(sharedUrl))!;
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences, osCapture: bridge),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard share'));
    await tester.pumpAndSettle();
    expect(
      native.calls.where((method) => method == 'ackPending'),
      hasLength(1),
    );
    expect(native.calls, isNot(contains('holdPending')));
    expect(native.queue, isEmpty);
    expect(bridge.handledLaunchShare, isFalse);
    final note = (await db.timeline(limit: 5)).single;
    expect((note.id, note.rev), (original.id, original.rev));
  });

  testWidgets('a warm Share can save a copy with the original payload', (
    tester,
  ) async {
    final preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    await preferences.completeOnboarding();
    await preferences.completeTour();
    final original = (await services.captureLink(sharedUrl))!;
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences, osCapture: bridge),
    );
    await tester.pumpAndSettle();
    await native.shareLive(sharedLink);
    await tester.pumpAndSettle();
    expect(find.text('Link already saved'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(native.calls, contains('holdPending'));
    expect(native.calls, isNot(contains('ackPending')));
    expect(native.queue.values.single, sharedLink);
    expect((await db.timeline(limit: 5)).single.id, original.id);

    // A new activity can read the held request from the same durable inbox.
    native.deferred.clear();
    await bridge.drain();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save another copy'));
    await tester.pumpAndSettle();
    expect(native.queue, isEmpty);
    final notes = await db.timeline(limit: 5);
    expect(notes, hasLength(2));
    final copy = notes.singleWhere((note) => note.id != original.id);
    expect(copy.linkUrl, sharedUrl);
    expect(copy.caption, 'پیوند خواندنی');
    expect((await db.getById(original.id))?.caption, isNull);
  });

  test('150 simultaneous shares are all committed exactly once', () async {
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    await Future.wait(
      List.generate(
        150,
        (i) => native.shareLive({
          'type': 'shared_text',
          'text': 'share $i',
          'requestId': 'burst-$i',
        }),
      ),
    );
    final notes = await db.timeline(limit: 200);
    expect(notes, hasLength(150));
    expect(notes.map((n) => n.content).toSet(), hasLength(150));
    expect(native.queue, isEmpty);
    await native.shareLive({
      'type': 'shared_text',
      'text': 'share 0',
      'requestId': 'burst-0',
    });
    expect(await db.timeline(limit: 200), hasLength(150));
  });

  test(
    'failed provider read is not reported as saved and remains retryable',
    () async {
      native.pending = {'type': 'shared_file', 'uri': 'content://missing/file'};
      final bridge = OsCaptureBridge(services);
      addTearDown(bridge.dispose);
      await bridge.start();
      expect(bridge.handledLaunchShare, isFalse);
      expect(bridge.shareFailed, isTrue);
      expect(native.queue, hasLength(1));
      expect(await db.timeline(), isEmpty);
    },
  );

  test(
    'several files shared at once become one note with the rest attached',
    () async {
      Future<Map<String, Object?>> shared(
        String name,
        int index, {
        String type = 'shared_photo',
        String mime = 'image/jpeg',
      }) async {
        final file = File(p.join(tmp.path, name));
        await file.writeAsBytes(
          List<int>.generate(64, (i) => (i + index) % 256),
        );
        return {
          'type': type,
          'uri': Uri.file(file.path).toString(),
          'filename': name,
          'mimeType': mime,
          'size': '64',
          'requestId': 'group-$index',
          'groupFirst': 'group-0',
        };
      }

      final bridge = OsCaptureBridge(services);
      addTearDown(bridge.dispose);
      await bridge.start();

      final second = await shared('b.jpg', 1);
      await bridge.handle(await shared('a.jpg', 0));
      await bridge.handle(second);
      await bridge.handle(
        await shared('c.pdf', 2, type: 'shared_file', mime: 'application/pdf'),
      );
      // Delivered again before it was acknowledged: attached once.
      await bridge.handle(second);

      final notes = await db.timeline(limit: 50);
      expect(notes, hasLength(1));
      final attached = await services.attachmentsFor(notes.single.id);
      expect(attached.map((a) => a.name), ['b.jpg', 'c.pdf']);
      expect(attached.map((a) => a.kind), [
        AttachmentKind.photo,
        AttachmentKind.file,
      ]);
    },
  );

  test(
    'when the first of a group never became a note, the rest still do',
    () async {
      final bridge = OsCaptureBridge(services);
      addTearDown(bridge.dispose);
      await bridge.start();
      final file = File(p.join(tmp.path, 'lonely.jpg'));
      await file.writeAsBytes(List<int>.filled(64, 3));
      await bridge.handle({
        'type': 'shared_photo',
        'uri': Uri.file(file.path).toString(),
        'filename': 'lonely.jpg',
        'mimeType': 'image/jpeg',
        'size': '64',
        'requestId': 'refused-1',
        'groupFirst': 'refused-0',
      });
      final notes = await db.timeline(limit: 50);
      expect(notes, hasLength(1));
      expect(notes.single.type, NoteType.photo);
    },
  );

  test('a live share is captured once, not once per restart', () async {
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    await native.shareLive({'type': 'shared_text', 'text': 'from another app'});
    expect(await db.timeline(limit: 50), hasLength(1));

    // What a backup restore does: dispose the graph and start a new bridge,
    // same process. Before the acknowledgement this replayed the payload the
    // native side was still holding and made a second, identical note.
    final second = OsCaptureBridge(services);
    addTearDown(second.dispose);
    await second.start();

    final notes = await db.timeline(limit: 50);
    expect(notes, hasLength(1), reason: 'one share, one note');
    expect(notes.single.content, 'from another app');
  });

  test('a share queued before Dart was listening is still captured', () async {
    // The other direction, and the reason the slot exists at all: a cold
    // start from a share intent queues without pushing, and `start()` has to
    // pick it up. Acknowledging a live push must not break this.
    native.pending = {'type': 'shared_text', 'text': 'queued before launch'};

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    final notes = await db.timeline(limit: 50);
    expect(notes, hasLength(1));
    expect(notes.single.content, 'queued before launch');
  });

  test('starting where there is no native half does not throw', () async {
    // `start()` no longer checks `Platform.isAndroid` — the channel is the
    // authority, which is what makes every case above reachable on a host.
    // The Windows failure that check was standing in for has to stay fixed:
    // an unguarded `takePending` threw out of `NexServices.bootstrap` and the
    // app opened an error screen instead of a timeline.
    native.dispose();

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await expectLater(bridge.start(), completes);
    expect(await db.timeline(limit: 50), isEmpty);
  });

  test('a shared file is never read into memory to be captured', () async {
    // The report: a 2 GB video shared into Nex, and the next launch showed
    // "Nex could not open your local library … Out of Memory".
    //
    // `handle` read the whole file with `readAsBytes`, handed that same list
    // to `writeAsBytes`, then made a second full copy with
    // `Uint8List.fromList` for the hash — four gigabytes of peak for a
    // two-gigabyte share, and the bytes existed only to be hashed.
    //
    // Allocating a real 2 GB file here would reproduce the bug by causing it,
    // which is no use in a suite.
    //
    // Be clear about what this test does and does not prove. It proves the
    // streamed path is *correct*: the note's hash matches the file's and the
    // copy matches byte for byte, with content that would expose a truncated
    // stream. It does **not** prove the path is streamed — a whole-file
    // `readAsBytes` then `writeAsBytes` would pass every assertion below, and
    // this comment used to claim otherwise until an independent audit pointed
    // that out. Bounded memory is held by the implementation itself:
    // `OsCaptureBridge._copyIntoMedia` copies with `File.copy` and hashes with
    // `sha256OfFile`, neither of which buffers the file. Keep it that way.
    final source = File(p.join(tmp.path, 'clip.mp4'));
    // Not uniform: a hash over a run of identical bytes would match a
    // different-length run of them too, so it could not tell a truncated
    // stream from a complete one.
    final content = Uint8List.fromList(
      List<int>.generate(512 * 1024, (i) => (i * 31 + 7) % 256),
    );
    await source.writeAsBytes(content, flush: true);

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    await bridge.handle({
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'clip.mp4',
      'mimeType': 'video/mp4',
      'size': '${content.length}',
    });

    final notes = await db.timeline(limit: 50);
    expect(notes, hasLength(1));
    final note = notes.single;
    expect(note.type, NoteType.video);
    expect(note.content, 'clip.mp4');

    // The hash is the note's identity for dedup, so a wrong one is worse than
    // none — and an empty one would make every unreadable attachment look
    // like the same attachment.
    expect(note.mediaHash, isNotNull);
    expect(note.mediaHash, isNotEmpty);
    expect(note.mediaHash, sha256OfBytes(content));

    // And the copy really is the file, not a truncated stream.
    final stored = File(note.mediaUri!);
    expect(stored.existsSync(), isTrue);
    expect(stored.lengthSync(), content.length);
    expect(stored.readAsBytesSync(), content);
  });

  test('a file over the limit is refused, by name and size', () async {
    // Nex is a notes app. An attachment is not stored once: the automatic
    // backup zips the whole media directory and keeps five of them, so a
    // file costs its own size plus up to five times again, and every backup
    // after it is larger for good. A shared 2 GB video came to roughly
    // fourteen gigabytes by that arithmetic.
    // A small limit rather than a hundred-megabyte file: what is being
    // tested is the rule, and a case that writes 100 MB to prove it is a case
    // people stop running.
    const limit = 4096;
    final source = File(p.join(tmp.path, 'huge.mp4'));
    await source.writeAsBytes(Uint8List(limit + 1), flush: true);

    final bridge = OsCaptureBridge(services, maxAttachmentBytes: limit);
    addTearDown(bridge.dispose);
    RejectedShare? seen;
    bridge.onRejected = (r) => seen = r;
    await bridge.start();

    await bridge.handle({
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'huge.mp4',
      'mimeType': 'video/mp4',
      'size': '${limit + 1}',
    });

    expect(await db.timeline(limit: 50), isEmpty, reason: 'nothing captured');

    // The message names the file and its size, so the refusal reads as a
    // rule rather than as the app being broken.
    expect(seen, isNotNull);
    expect(seen!.filename, 'huge.mp4');
    expect(seen!.bytes, greaterThan(limit));
    expect(seen!.limit, limit, reason: 'the message names the rule in force');

    // The point of the whole split, and what the report was about: the file
    // is refused on what the provider said about it, before a byte moves.
    // Copying first and measuring after was correct and unusable — refusing
    // a two-gigabyte video took as long as accepting one, with the app
    // apparently frozen for all of it.
    expect(native.copied, isEmpty, reason: 'refused without being fetched');
    expect(native.calls, isNot(contains('copyShared')));

    // And nothing happened to what the person actually shared. Nex only ever
    // deletes copies it made itself, and here it made none.
    expect(source.existsSync(), isTrue);
  });

  test('a refusal during launch waits for someone to tell', () async {
    // A share can be the intent that launched the app, in which case `start`
    // drains it during bootstrap with nothing on screen yet. `takeRejection`
    // is how the timeline collects what it missed — the same shape as the
    // reminder launch path's `takeLaunchNoteId`.
    const limit = 4096;
    final source = File(p.join(tmp.path, 'huge.bin'));
    await source.writeAsBytes(Uint8List(limit + 1), flush: true);
    native.pending = {
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'huge.bin',
      'size': '${limit + 1}',
    };

    final bridge = OsCaptureBridge(services, maxAttachmentBytes: limit);
    addTearDown(bridge.dispose);
    // Nobody listening, exactly as during bootstrap.
    await bridge.start();

    expect(await db.timeline(limit: 50), isEmpty);
    final refused = bridge.takeRejection();
    expect(refused, isNotNull);
    expect(refused!.filename, 'huge.bin');
    // Once. A second screen must not repeat a message the first one showed.
    expect(bridge.takeRejection(), isNull);
  });

  test('a file inside the limit is kept, and its cache copy is not', () async {
    // The boundary from the other side, and the cache cleanup on the success
    // path: `copyUri` writes every share into `cacheDir/shared` before Dart
    // sees it, and nothing deleted it — so each share cost twice what it
    // kept until Android reclaimed the cache.
    final source = File(p.join(tmp.path, 'small.pdf'));
    final content = Uint8List.fromList(
      List<int>.generate(4096, (i) => (i * 7 + 3) % 256),
    );
    await source.writeAsBytes(content, flush: true);

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    RejectedShare? seen;
    bridge.onRejected = (r) => seen = r;
    await bridge.start();

    await bridge.handle({
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'small.pdf',
      'mimeType': 'application/pdf',
      'size': '${content.length}',
    });

    expect(seen, isNull, reason: 'well inside the limit');
    final notes = await db.timeline(limit: 50);
    expect(notes, hasLength(1));
    expect(notes.single.content, 'small.pdf');

    // Kept where the library keeps media, and gone from the cache.
    expect(File(notes.single.mediaUri!).readAsBytesSync(), content);
    expect(native.copied, hasLength(1), reason: 'inside the limit, so fetched');
    expect(File(native.copied.single).existsSync(), isFalse);

    // The original is the user's own file behind a content URI. It is not
    // Nex's to delete, and it never was.
    expect(source.existsSync(), isTrue);
  });

  test(
    'a shared video with words under it keeps them as its caption',
    () async {
      // Telegram and WhatsApp send the caption beside the file as EXTRA_TEXT.
      final source = File(p.join(tmp.path, 'clip.mp4'));
      await source.writeAsBytes(Uint8List(2048), flush: true);
      native.pending = {
        'type': 'shared_file',
        'uri': Uri.file(source.path).toString(),
        'filename': 'clip.mp4',
        'mimeType': 'video/mp4',
        'size': '2048',
        'text': '  The talk from Thursday  ',
      };
      final bridge = OsCaptureBridge(services);
      addTearDown(bridge.dispose);
      await bridge.start();

      expect(bridge.shareFailed, isFalse);
      expect(bridge.handledLaunchShare, isTrue);
      final note = (await db.timeline(limit: 5)).single;
      expect(note.mimeType, 'video/mp4');
      expect(note.caption, 'The talk from Thursday');
    },
  );

  test('a share already in the library is never reported as failed', () async {
    // The owner's report: "Capture could not be stored" over a video that
    // was in the timeline. Whatever fails after the commit, the receipt says
    // the share was kept.
    final lost = _LostAnswerDb(
      dbPath: p.join(tmp.path, 'lost.sqlite'),
      deviceId: 'test',
    );
    final lostServices = NexServices.forTest(
      worker: lost,
      deviceId: 'test',
      preferences: await NexPreferences.load(),
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: p.join(tmp.path, 'lost.sqlite'),
      mediaDir: p.join(tmp.path, 'media'),
      backupDir: p.join(tmp.path, 'backups'),
    );
    addTearDown(lostServices.dispose);
    final source = File(p.join(tmp.path, 'clip.mp4'));
    await source.writeAsBytes(Uint8List(2048), flush: true);
    native.pending = {
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'clip.mp4',
      'mimeType': 'video/mp4',
      'size': '2048',
    };
    final bridge = OsCaptureBridge(lostServices);
    addTearDown(bridge.dispose);
    await bridge.start();

    expect(bridge.shareFailed, isFalse);
    expect(bridge.handledLaunchShare, isTrue);
    expect(native.calls, contains('ackPending'));
    expect(native.calls, isNot(contains('deferPending')));
    expect(await lost.timeline(limit: 5), hasLength(1));
  });

  test('a leftover share failing again does not fail the new one', () async {
    // An old share whose file can no longer be read stays in the inbox. It
    // used to be retried under every new share and turn each one's toast into
    // "could not be stored" while its note sat in the timeline.
    native.pending = {
      'type': 'shared_file',
      'uri': 'content://gone/file',
      'requestId': 'old',
      'attempts': '1',
    };
    native.pending = {
      'type': 'shared_text',
      'text': 'the new one',
      'requestId': 'new',
    };
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    expect(bridge.shareFailed, isFalse);
    expect(bridge.handledLaunchShare, isTrue);
    expect(await db.timeline(), hasLength(1));
  });

  test('a share long in the inbox counts as a leftover too', () async {
    final hourAgo = DateTime.now()
        .subtract(const Duration(hours: 1))
        .millisecondsSinceEpoch;
    native.pending = {
      'type': 'shared_file',
      'uri': 'content://gone/file',
      'receivedAt': '$hourAgo',
    };
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    expect(bridge.shareFailed, isFalse);
    expect(native.calls, contains('deferPending'));
  });

  test('a share that keeps failing is let go', () async {
    native.pending = {
      'type': 'shared_file',
      'uri': 'content://gone/file',
      'attempts': '${OsCaptureBridge.maxAttempts - 1}',
    };
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    expect(native.calls, contains('ackPending'));
    expect(native.calls, isNot(contains('deferPending')));
    expect(native.queue, isEmpty);
  });

  test('a share that never committed is still reported as failed', () async {
    native.pending = {'type': 'shared_file', 'uri': 'content://missing/file'};
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    expect(bridge.shareFailed, isTrue);
    expect(native.calls, contains('deferPending'));
  });

  test('a widget tap reaches whoever is listening for it', () async {
    // The Capture widget's entire job, and it was not being done. `handle`
    // met `text_capture` with a bare `return`: the payload arrived, the app
    // opened on the timeline, and the capture sheet the tile exists to open
    // never did — for as long as the widget has shipped.
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    var captures = 0;
    String? opened;
    bridge.onCaptureRequested = () => captures++;
    bridge.onOpenNoteRequested = (id) => opened = id;
    await bridge.start();

    await bridge.handle({'type': 'text_capture'});
    expect(captures, 1);
    expect(
      await db.timeline(limit: 50),
      isEmpty,
      reason: 'no note until typed',
    );

    await bridge.handle({'type': 'open_note', 'id': 'note-7'});
    expect(opened, 'note-7');
  });

  test('a notification button names its capture; the tile does not', () async {
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    var sheets = 0;
    final modes = <OsCaptureMode>[];
    bridge.onCaptureRequested = () => sheets++;
    bridge.onCaptureModeRequested = modes.add;
    await bridge.start();

    await bridge.handle({'type': 'text_capture', 'mode': 'voice'});
    await bridge.handle({'type': 'text_capture', 'mode': 'photo'});
    await bridge.handle({'type': 'text_capture'});
    await bridge.handle({'type': 'text_capture', 'mode': 'fax'});
    expect(modes, [OsCaptureMode.voice, OsCaptureMode.photo]);
    // The tile, the widget and anything unrecognised open the sheet.
    expect(sheets, 2);
  });

  test('the Timeline widget\'s capture row reaches the gallery and a '
      'checklist too', () async {
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    final modes = <OsCaptureMode>[];
    bridge.onCaptureModeRequested = modes.add;
    await bridge.start();

    for (final mode in ['text', 'voice', 'photo', 'gallery', 'checklist']) {
      await bridge.handle({'type': 'text_capture', 'mode': mode});
    }
    expect(modes, OsCaptureMode.values);
  });

  test('a notification tap that launched the app keeps its mode', () async {
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();
    await bridge.handle({'type': 'text_capture', 'mode': 'photo'});
    final queued = bridge.takeRequest();
    expect(queued?.isCapture, isTrue);
    expect(queued?.captureMode, OsCaptureMode.photo);
  });

  test('the Recap widget asks the app for a new brief', () async {
    // The refresh button on a home screen cannot write a brief — nothing in
    // that process can ask a model anything — so what it actually does is
    // open Nex and ask the timeline. This is that request arriving.
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    var refreshes = 0;
    var captures = 0;
    String? opened;
    bridge.onRecapRefreshRequested = () => refreshes++;
    bridge.onCaptureRequested = () => captures++;
    bridge.onOpenNoteRequested = (id) => opened = id;
    await bridge.start();

    await bridge.handle({'type': 'refresh_recap'});
    expect(refreshes, 1);
    // And it is not any of the other two. A refresh that opened the capture
    // sheet would be the widget doing something nobody pressed.
    expect(captures, 0);
    expect(opened, isNull);
    expect(await db.timeline(limit: 50), isEmpty);
  });

  test('a refresh that launched the app waits for a screen', () async {
    // The common case, in fact: there is nothing to refresh a brief with
    // until the timeline exists, and tapping the button is usually what
    // starts the app.
    native.pending = {'type': 'refresh_recap'};

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    final waiting = bridge.takeRequest();
    expect(waiting, isNotNull);
    expect(waiting!.isRecapRefresh, isTrue);
    // Not a capture. Both carry no note id, and reading "no id" as "open the
    // capture sheet" is exactly the confusion `isCapture` has to rule out.
    expect(waiting.isCapture, isFalse);
    expect(bridge.takeRequest(), isNull);
  });

  test('a plain widget tap asks for the timeline and nothing else', () async {
    // A tap on a widget's header or background. It used to carry no action
    // at all, so Dart was never told it had happened, and Android resumed the
    // task exactly as it was left — somebody whose last act in Nex was
    // opening Settings tapped the brief and arrived in Settings.
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    var timelines = 0;
    var refreshes = 0;
    var captures = 0;
    String? opened;
    bridge.onOpenTimelineRequested = () => timelines++;
    bridge.onRecapRefreshRequested = () => refreshes++;
    bridge.onCaptureRequested = () => captures++;
    bridge.onOpenNoteRequested = (id) => opened = id;
    await bridge.start();

    await bridge.handle({'type': 'open_timeline'});
    expect(timelines, 1);
    // And it is none of the other three. This is the request that carries no
    // errand, so every way of mistaking it for one that does — writing a
    // brief nobody asked for, opening a capture sheet — is a widget acting
    // on its own.
    expect(refreshes, 0);
    expect(captures, 0);
    expect(opened, isNull);
    expect(await db.timeline(limit: 50), isEmpty);
  });

  test('a plain widget tap that launched the app waits for a screen', () async {
    // Cold start: there is no timeline to bring forward yet, so the request
    // waits in the bridge exactly as the other three do.
    native.pending = {'type': 'open_timeline'};

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    final waiting = bridge.takeRequest();
    expect(waiting, isNotNull);
    expect(waiting!.kind, PendingOsRequestKind.openTimeline);
    // The two booleans that used to be the whole type. Neither is true here,
    // and reading "not a capture and not a refresh" as "open a note" is what
    // the enum exists to stop: `noteId` is null and the old chain ended in
    // `request.noteId!`.
    expect(waiting.isCapture, isFalse);
    expect(waiting.isRecapRefresh, isFalse);
    expect(waiting.noteId, isNull);
    expect(bridge.takeRequest(), isNull);
  });

  test('a widget tap that launched the app waits for a screen', () async {
    // The other world, and the common one: tapping the tile is what starts
    // the app, so the request is drained during bootstrap with no timeline
    // built yet. Same shape as the reminder launch path and the refusal
    // above — it queues, and the screen collects it when there is one.
    native.pending = {'type': 'text_capture'};

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    final waiting = bridge.takeRequest();
    expect(waiting, isNotNull);
    expect(waiting!.isCapture, isTrue);
    // Once. A second screen must not reopen a sheet the first one showed.
    expect(bridge.takeRequest(), isNull);
  });

  test('a row tap with no id asks for nothing', () async {
    // A fill-in intent that lost its extra. Opening the capture sheet
    // instead would be the widget inventing an action nobody asked for.
    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    var captures = 0;
    bridge.onCaptureRequested = () => captures++;
    await bridge.start();

    await bridge.handle({'type': 'open_note', 'id': '  '});
    expect(captures, 0);
    expect(bridge.takeRequest(), isNull);
  });

  test('a launch share is reported as one; a widget tap is not', () async {
    // What the silent share window keys off. It exists to receive one thing,
    // and it has to tell "a share arrived and was kept" apart from "the
    // widget asked for the capture sheet" — which is the one launch that does
    // want the app on screen — and from nothing having arrived at all.
    final quiet = OsCaptureBridge(services);
    addTearDown(quiet.dispose);
    await quiet.start();
    expect(quiet.handledLaunchShare, isFalse, reason: 'nothing was queued');

    native.pending = {'type': 'text_capture'};
    final tapped = OsCaptureBridge(services);
    addTearDown(tapped.dispose);
    await tapped.start();
    expect(
      tapped.handledLaunchShare,
      isFalse,
      reason: 'the widget, not a share',
    );

    native.pending = {'type': 'shared_text', 'text': 'from another app'};
    final shared = OsCaptureBridge(services);
    addTearDown(shared.dispose);
    await shared.start();
    expect(shared.handledLaunchShare, isTrue);
  });

  test('a refusal can be read without being taken', () async {
    // The silent window has to build its message before it knows whether it
    // is the one delivering it: the platform decides that, and only when the
    // window really closed is the refusal spent. Where it did not, this is
    // the ordinary app and the timeline is still owed the banner.
    const limit = 4096;
    final source = File(p.join(tmp.path, 'huge.bin'));
    await source.writeAsBytes(Uint8List(limit + 1), flush: true);
    native.pending = {
      'type': 'shared_file',
      'uri': Uri.file(source.path).toString(),
      'filename': 'huge.bin',
      'size': '${limit + 1}',
    };

    final bridge = OsCaptureBridge(services, maxAttachmentBytes: limit);
    addTearDown(bridge.dispose);
    await bridge.start();

    expect(bridge.pendingRejection?.filename, 'huge.bin');
    // Twice, because peeking is not taking.
    expect(bridge.pendingRejection?.filename, 'huge.bin');
    expect(bridge.takeRejection()?.filename, 'huge.bin');
    expect(bridge.pendingRejection, isNull, reason: 'and taking is');
  });

  test('a file the picker already copied is handled by its path', () async {
    // The other shape a payload arrives in, and the reason `path` is still
    // read. `ACTION_OPEN_DOCUMENT` hands back a copy in the cache before its
    // result ever reaches Dart, so there is no URI left to defer and nothing
    // to gain by asking for one. The same limit applies, measured off the
    // copy instead of off what a provider claimed.
    final picked = File(p.join(tmp.path, 'from-picker.pdf'));
    final content = Uint8List.fromList(
      List<int>.generate(2048, (i) => (i * 11 + 5) % 256),
    );
    await picked.writeAsBytes(content, flush: true);

    final bridge = OsCaptureBridge(services);
    addTearDown(bridge.dispose);
    await bridge.start();

    await bridge.handle({
      'type': 'shared_file',
      'path': picked.path,
      'filename': 'from-picker.pdf',
      'mimeType': 'application/pdf',
    });

    final notes = await db.timeline(limit: 50);
    expect(notes, hasLength(1));
    expect(notes.single.content, 'from-picker.pdf');
    expect(File(notes.single.mediaUri!).readAsBytesSync(), content);
    // Nothing was fetched — there was nothing to fetch — and the picker's own
    // cache copy is cleared up, which is the case it always covered.
    expect(native.calls, isNot(contains('copyShared')));
    expect(
      picked.existsSync(),
      isTrue,
      reason: 'desktop picker returns the original',
    );
  });
}
