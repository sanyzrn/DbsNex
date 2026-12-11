import 'dart:async';

import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

/// A player that opens slowly, so a second tap can arrive while the first
/// one is still on its way — the race the request token exists for.
class FakeAudioPlayer implements AudioPlayerPlatform {
  FakeAudioPlayer(this.id, this.platform);

  @override
  final String id;
  final FakeAudioPlatform platform;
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

class FakeAudioPlatform extends JustAudioPlatform {
  final players = <FakeAudioPlayer>[];
  final disposed = <String>[];
  bool failPlay = false;

  /// Holds every load open until the test says otherwise.
  Completer<void>? holdLoads;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final player = FakeAudioPlayer(request.id, this);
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
