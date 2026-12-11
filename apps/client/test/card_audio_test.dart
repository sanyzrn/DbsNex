import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/card_audio.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'support/nex_harness.dart';

/// A player that opens slowly, so a second tap can arrive while the first
/// one is still on its way — the race the request token exists for.
class _FakePlayer implements AudioPlayerPlatform {
  _FakePlayer(this.id, this.platform);

  @override
  final String id;
  final _FakeAudioPlatform platform;
  final _events = StreamController<PlaybackEventMessage>.broadcast();

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream =>
      const Stream<PlayerDataMessage>.empty();

  // Activated before a source is loaded, each with its own response type:
  // a bare Future fails the forwarder's cast and aborts the load.
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();

  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async => SetSkipSilenceResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();

  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
    SetShuffleOrderRequest request,
  ) async => SetShuffleOrderResponse();

  @override
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
  setAutomaticallyWaitsToMinimizeStalling(
    SetAutomaticallyWaitsToMinimizeStallingRequest request,
  ) async => SetAutomaticallyWaitsToMinimizeStallingResponse();

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    if (platform.failPlay) throw StateError('Playback refused');
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async =>
      DisposeResponse();

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    await platform.holdLoads?.future;
    _events.add(
      PlaybackEventMessage(
        processingState: ProcessingStateMessage.ready,
        updateTime: DateTime.now(),
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        duration: const Duration(seconds: 30),
        icyMetadata: null,
        currentIndex: 0,
        androidAudioSessionId: null,
      ),
    );
    return LoadResponse(duration: const Duration(seconds: 30));
  }

  /// Everything this test never reaches — playlists, effects, web sinks.
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();

  void close() => unawaited(_events.close());
}

class _FakeAudioPlatform extends JustAudioPlatform {
  final players = <_FakePlayer>[];
  final disposed = <String>[];
  bool failPlay = false;

  /// Holds every load open until the test says otherwise.
  Completer<void>? holdLoads;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final player = _FakePlayer(request.id, this);
    players.add(player);
    return player;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async {
    disposed.add(request.id);
    for (final player in players) {
      if (player.id == request.id) player.close();
    }
    return DisposePlayerResponse();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late _FakeAudioPlatform platform;
  late JustAudioPlatform original;

  setUp(() {
    original = JustAudioPlatform.instance;
    platform = _FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    tmp = Directory.systemTemp.createTempSync('nex_card_audio_');
  });

  tearDown(() async {
    await NexCardAudio.instance.stop();
    JustAudioPlatform.instance = original;
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  for (final (locale, available) in [
    ('en', false),
    ('en', true),
    ('fa', true),
  ]) {
    testWidgets('recording hint follows Nex AI ($locale, $available)', (
      tester,
    ) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      if (available) {
        await h.preferences.setAiEnabled(true);
        await h.preferences.setAiProvider(
          const AiProviderConfig(provider: AiProvider.gemini, apiKey: 'test'),
        );
      }
      expect(h.services.audioTranscriptionAvailable, available);
      final file = File(p.join(h.mediaDir, 'voice-hint.m4a'))
        ..writeAsBytesSync(const [1, 2, 3]);
      final note = await h.services.captureVoice(
        mediaUri: file.path,
        mediaHash: 'voice-hint',
        durationMs: 4000,
      );
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(l10n.voiceSearchHint, contains(l10n.aiSection));
      expect(l10n.voiceSearchHint, contains(l10n.aiTranscribeAudio));
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.mediaUnavailable), findsNothing);
      expect(
        find.text(l10n.voiceSearchHint),
        available ? findsOneWidget : findsNothing,
      );
      final tool = find.descendant(
        of: find.byKey(const ValueKey('note-ai-workspace')),
        matching: find.byTooltip(l10n.aiTranscribeAudio),
      );
      expect(tool, available ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  Note recording(String path) => Note(
    id: 'recording',
    type: NoteType.voice,
    mediaUri: path,
    mediaHash: 'hash',
    durationMs: 30000,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.synced,
  );

  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 500 && !ready(); i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('a second tap while the first is opening leaves one player', () async {
    final file = File(p.join(tmp.path, 'memo.m4a'))
      ..writeAsBytesSync(const [1, 2, 3]);
    final note = recording(file.path);
    final audio = NexCardAudio.instance;
    platform.holdLoads = Completer<void>();

    final first = audio.toggle(note);
    await until(() => platform.players.isNotEmpty);
    expect(platform.players, hasLength(1), reason: 'the first load is open');

    // The same tap again, before the first player can say it is ready.
    final second = audio.toggle(note);
    await until(() => platform.players.length >= 2);
    expect(platform.players, hasLength(2), reason: 'both opened');

    platform.holdLoads!.complete();
    await Future.wait([first, second]);

    // The player the second tap superseded is let go, not left playing under
    // an unreachable reference.
    expect(platform.disposed, [platform.players.first.id]);
    expect(audio.noteId, note.id);
    expect(audio.loading, isFalse);
    expect(audio.isPlaying(note.id), isTrue);
  });

  test(
    'failed playback clears the released player and allows a retry',
    () async {
      final file = File(p.join(tmp.path, 'memo.m4a'))
        ..writeAsBytesSync(const [1, 2, 3]);
      final note = recording(file.path);
      final audio = NexCardAudio.instance;
      platform.failPlay = true;

      await audio.toggle(note);
      expect(platform.disposed, [platform.players.single.id]);
      expect(audio.player, isNull);
      expect(audio.steady, isNull);
      expect(audio.noteId, isNull);
      expect(audio.loading, isFalse);

      platform.failPlay = false;
      await audio.toggle(note);
      expect(audio.isPlaying(note.id), isTrue);
    },
  );
}
