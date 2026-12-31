part of '../nex_services.dart';

final _autoSyncFailures = Expando<int>();

enum TextSyncPhase { idle, syncing, offline, pairingRequired, failed }

extension NexAutoSyncServices on NexServices {
  static const autoSyncDelay = Duration(seconds: 5);
  static const autoSyncInterval = Duration(seconds: 20);
  static const autoSyncRetryDelay = Duration(minutes: 5);
  static const autoSyncMaxRetryDelay = Duration(minutes: 60);

  @visibleForTesting
  static Duration autoSyncRetryDelayAfter(int consecutiveFailures) {
    if (consecutiveFailures <= 1) return autoSyncRetryDelay;
    final minutes = 5 << (consecutiveFailures - 1).clamp(0, 30);
    return minutes >= autoSyncMaxRetryDelay.inMinutes
        ? autoSyncMaxRetryDelay
        : Duration(minutes: minutes);
  }

  bool get textSyncConnected =>
      nexTextSyncBetaAvailable &&
      (_preferences.textSyncPairing?.connected ?? false);

  bool get _canBackgroundSync =>
      !_closed &&
      !_restoring &&
      _textSyncForeground &&
      !_disconnectingTextSync &&
      textSyncConnected;

  bool get _canManualSync =>
      !_closed && !_restoring && !_disconnectingTextSync && textSyncConnected;

  void setTextSyncForeground(bool foreground) {
    if (_textSyncForeground == foreground) return;
    _textSyncForeground = foreground;
    if (!foreground) {
      _stopTextSyncTimers();
      return;
    }
    _armAutoSyncRhythm();
    if (_canBackgroundSync) {
      final phase = textSyncStatus.value.phase;
      unawaited(
        _autoSync(
          pullToo: true,
          manual:
              phase == TextSyncPhase.offline || phase == TextSyncPhase.failed,
        ),
      );
    }
  }

  void _stopTextSyncTimers() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
    _autoSyncPeriodicTimer?.cancel();
    _autoSyncPeriodicTimer = null;
  }

  void _scheduleAutoSync() {
    if (!_canBackgroundSync) return;
    _armAutoSyncRhythm();
    // Start the timer on the first refresh in a burst so continuous writes
    // cannot postpone delivery until the periodic pull.
    _autoSyncTimer ??= Timer(autoSyncDelay, () {
      _autoSyncTimer = null;
      unawaited(_autoSync(pullToo: false));
    });
  }

  void _armAutoSyncRhythm() {
    if (!_canBackgroundSync) return;
    _autoSyncPeriodicTimer ??= Timer.periodic(
      autoSyncInterval,
      (_) => unawaited(_autoSync(pullToo: true)),
    );
  }

  Future<void> syncTextNow() async {
    if (!_canManualSync) return;
    if (_textSyncFlight != null) {
      _manualTextSyncQueued = true;
      await _textSyncFlight;
      if (!_canManualSync) return;
      if (!_manualTextSyncQueued) {
        await _textSyncFlight;
        return;
      }
    }
    _manualTextSyncQueued = false;
    await (_textSyncFlight ??= _runTextSync(
      pullToo: true,
      manual: true,
    ).whenComplete(() => _textSyncFlight = null));
  }

  Future<void> refreshTextSyncStatus() async {
    if (_closed) return;
    if (!textSyncConnected) {
      textSyncStatus.value = (
        phase: TextSyncPhase.idle,
        pending: false,
        conflictCopies: 0,
      );
      return;
    }
    try {
      final pending = await worker.pendingSyncWork(textOnly: true);
      if (_closed) return;
      final current = textSyncStatus.value;
      textSyncStatus.value = (
        phase: current.phase,
        pending: pending,
        conflictCopies: current.conflictCopies,
      );
    } catch (_) {
      // Best-effort UI refresh.
    }
  }

  void dismissTextSyncConflicts() {
    final current = textSyncStatus.value;
    if (current.conflictCopies == 0) return;
    textSyncStatus.value = (
      phase: current.phase,
      pending: current.pending,
      conflictCopies: 0,
    );
  }

  Future<void> _autoSync({required bool pullToo, bool manual = false}) {
    final allowed = manual ? _canManualSync : _canBackgroundSync;
    if (!allowed) return Future<void>.value();
    return _textSyncFlight ??= _runTextSync(
      pullToo: pullToo,
      manual: manual,
    ).whenComplete(() => _textSyncFlight = null);
  }

  Future<void> _runTextSync({
    required bool pullToo,
    required bool manual,
  }) async {
    if (manual) _manualTextSyncQueued = false;
    var pending = textSyncStatus.value.pending;
    try {
      pending = await worker.pendingSyncWork(textOnly: true);
      if (!(manual ? _canManualSync : _canBackgroundSync)) return;
      final phase = textSyncStatus.value.phase;
      textSyncStatus.value = (
        phase: phase,
        pending: pending,
        conflictCopies: textSyncStatus.value.conflictCopies,
      );
      if (!manual &&
          (phase == TextSyncPhase.pairingRequired ||
              DateTime.now().isBefore(_autoSyncQuietUntil))) {
        return;
      }
      if (!pullToo && !pending) return;
      textSyncStatus.value = (
        phase: TextSyncPhase.syncing,
        pending: pending,
        conflictCopies: textSyncStatus.value.conflictCopies,
      );
      final pairing = _preferences.textSyncPairing!;
      final result = await worker.sync(
        baseUrl: pairing.server.toString(),
        bearerToken: pairing.token!,
        pairedDeviceId: pairing.deviceId!,
      );
      if (_closed || _disconnectingTextSync) return;
      pending = await worker.pendingSyncWork(textOnly: true);
      if (_closed || _disconnectingTextSync) return;
      if (result.rejected.isEmpty) {
        _autoSyncQuietUntil = DateTime.fromMillisecondsSinceEpoch(0);
        _autoSyncFailures[this] = 0;
        // Save this before publishing the phase so a rebuilt screen sees both.
        await _preferences.markTextSyncSuccess();
      } else {
        // Rejected items stay pending locally; back off instead of retrying
        // every 5 seconds after refreshTimeline() schedules another pass.
        final rung = (_autoSyncFailures[this] ?? 0) + 1;
        _autoSyncFailures[this] = rung;
        _autoSyncQuietUntil = DateTime.now().add(autoSyncRetryDelayAfter(rung));
      }
      if (_closed || _disconnectingTextSync) return;
      final conflicts =
          textSyncStatus.value.conflictCopies + result.conflictCopies;
      textSyncStatus.value = (
        phase: result.rejected.isEmpty
            ? TextSyncPhase.idle
            : TextSyncPhase.failed,
        pending: pending,
        conflictCopies: conflicts,
      );
      if (result.pulled > 0 ||
          result.pushed > 0 ||
          result.conflictCopies > 0 ||
          result.rejected.isNotEmpty) {
        await refreshTimeline();
      }
    } catch (error) {
      if (_closed || _disconnectingTextSync) return;
      final rung = (_autoSyncFailures[this] ?? 0) + 1;
      _autoSyncFailures[this] = rung;
      _autoSyncQuietUntil = DateTime.now().add(autoSyncRetryDelayAfter(rung));
      final status = error is DbWorkerException
          ? error.syncStatus
          : error is TextSyncHttpException
          ? error.statusCode
          : null;
      final source = error is DbWorkerException
          ? error.sourceType
          : error.runtimeType.toString();
      if (status != 401) {
        // SyncClient may have committed a pull page or push acknowledgements
        // before surfacing an HTTP or transport failure. Show those changes
        // immediately while keeping the failed/offline status visible.
        try {
          pending = await worker.pendingSyncWork(textOnly: true);
          if (!_closed && !_disconnectingTextSync) await refreshTimeline();
        } catch (_) {
          // A failed local refresh should not replace the sync error.
        }
      }
      if (_closed || _disconnectingTextSync) return;
      textSyncStatus.value = (
        phase: status == 401
            ? TextSyncPhase.pairingRequired
            : source.contains('TimeoutException') ||
                  source.contains('SocketException') ||
                  source.contains('ClientException')
            ? TextSyncPhase.offline
            : TextSyncPhase.failed,
        pending: pending,
        conflictCopies: textSyncStatus.value.conflictCopies,
      );
    }
  }

  Future<void> pairTextSync(String address, String code) async {
    if (!nexTextSyncBetaAvailable ||
        _closed ||
        _restoring ||
        _preferences.textSyncPairingUnavailable ||
        _pairingTextSync ||
        _disconnectingTextSync ||
        textSyncConnected) {
      throw StateError('Pairing unavailable');
    }
    final server = TextSyncPairing.parseServer(address);
    final previous = _preferences.textSyncPairing;
    if (previous != null && previous.server != server) {
      throw StateError('This library is linked to a different sync server');
    }
    _pairingTextSync = true;
    try {
      final pairing = await TextSyncPairing.redeem(server, code);
      try {
        if (_closed ||
            (previous != null && previous.libraryId != pairing.libraryId)) {
          throw StateError('This device cannot join that library');
        }
        await _preferences.saveTextSyncPairing(pairing);
      } catch (_) {
        await pairing.revoke();
        rethrow;
      }
    } finally {
      _pairingTextSync = false;
    }
    if (_closed) return;
    _autoSyncQuietUntil = DateTime.fromMillisecondsSinceEpoch(0);
    _autoSyncFailures[this] = 0;
    textSyncStatus.value = (
      phase: TextSyncPhase.idle,
      pending: false,
      conflictCopies: 0,
    );
    _armAutoSyncRhythm();
    unawaited(syncTextNow());
  }

  Future<({String code, DateTime expiresAt})> inviteTextSyncDevice() {
    if (!textSyncConnected || _disconnectingTextSync) {
      throw StateError('Pairing required');
    }
    return _preferences.textSyncPairing!.invite();
  }

  Future<void> unlinkTextSyncServer() async {
    if (!nexTextSyncBetaAvailable ||
        _closed ||
        textSyncConnected ||
        _pairingTextSync ||
        _disconnectingTextSync) {
      throw StateError('Disconnect active sync before changing servers');
    }
    await _preferences.clearTextSyncPairing();
    textSyncStatus.value = (
      phase: TextSyncPhase.idle,
      pending: false,
      conflictCopies: 0,
    );
  }

  Future<bool> disconnectTextSync() async {
    if (!textSyncConnected || _disconnectingTextSync) return false;
    _disconnectingTextSync = true;
    _manualTextSyncQueued = false;
    _stopTextSyncTimers();
    final pairing = _preferences.textSyncPairing!;
    final revokeTimeout = textSyncStatus.value.phase == TextSyncPhase.offline
        ? const Duration(seconds: 2)
        : const Duration(seconds: 4);
    try {
      await _textSyncFlight;
      final revoked = await pairing.revoke(timeout: revokeTimeout);
      await _preferences.saveTextSyncPairing(pairing.disconnect());
      textSyncStatus.value = (
        phase: TextSyncPhase.idle,
        pending: false,
        conflictCopies: 0,
      );
      return revoked;
    } finally {
      _disconnectingTextSync = false;
      _armAutoSyncRhythm();
    }
  }
}
