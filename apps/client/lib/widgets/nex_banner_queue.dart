part of 'nex_banner.dart';

DateTime _bannerNow() => WidgetsBinding.instance.samplingClock.now();

/// Consecutive results of one operation can share a count and an Undo.
class NexBannerGroup {
  const NexBannerGroup({
    required this.key,
    required this.count,
    required this.message,
    this.batch,
  });

  final Object key;
  final int count;
  final String Function(int) message;

  /// Optional identifiers to submit together when the user taps Undo.
  final ({List<String> ids, ValueChanged<List<String>> run})? batch;
}

final _queues = Expando<_BannerQueue>();
_BannerQueue? _lastQueue;

_BannerQueue _queueFor(OverlayState overlay) =>
    _lastQueue = _queues[overlay] ??= _BannerQueue(overlay);

class _BannerRequest {
  _BannerRequest({
    required this.message,
    required this.kind,
    required this.actionLabel,
    required VoidCallback? onAction,
    required this.actionKey,
    required this.duration,
    required this.haptics,
    required this.group,
  }) : actions = [?onAction],
       _ids = group?.batch?.ids.toSet(),
       repetitions = group?.count ?? 1;

  String message;
  final NexBannerKind kind;
  final String? actionLabel;
  final Key? actionKey;
  final Duration? duration;
  final bool haptics;
  final NexBannerGroup? group;
  final List<VoidCallback> actions;
  final Set<String>? _ids;
  final closed = Completer<void>();
  int repetitions;

  bool get important => actionLabel != null || kind != NexBannerKind.done;

  Duration get lifetime {
    final read = (1200 + 45 * message.length).clamp(2200, 6500);
    final reach = actionLabel == null ? 0 : 2000;
    return duration ?? Duration(milliseconds: read + reach);
  }

  bool merge(_BannerRequest next) {
    if (kind != next.kind || actionLabel != next.actionLabel) return false;
    final mergeActions =
        group != null &&
        group!.key == next.group?.key &&
        (_ids == null) == (next._ids == null) &&
        actionKey == next.actionKey;
    if (!mergeActions && (actionLabel != null || message != next.message)) {
      return false;
    }
    repetitions += next.repetitions;
    if (mergeActions) {
      if (_ids case final ids?) {
        ids.addAll(next._ids!);
        repetitions = ids.length;
      } else {
        actions.addAll(next.actions);
      }
      message = group!.message(repetitions);
    }
    return true;
  }

  void act() {
    if (group?.batch case final batch?) {
      batch.run(List.unmodifiable(_ids!));
      return;
    }
    for (final action in actions) {
      action();
    }
  }
}

class _BannerQueue with WidgetsBindingObserver {
  _BannerQueue(this.overlay);

  final OverlayState overlay;
  final _waiting = <_BannerRequest>[];
  final _exiting = <_BannerSession>{};
  _BannerSession? _active;
  DateTime? _backgroundAt;
  // Null means the current action does not expire in accessible navigation.
  Duration? _timeLeft;
  bool _observing = false;

  void _observe() {
    if (_observing) return;
    _observing = true;
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final state = binding.lifecycleState;
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _backgroundAt = _bannerNow();
    }
  }

  void _stopIfIdle() {
    if (!_observing || _active != null || _exiting.isNotEmpty) return;
    WidgetsBinding.instance.removeObserver(this);
    _observing = false;
    _backgroundAt = null;
  }

  Duration? _backgroundLife(_BannerRequest request) {
    final accessible =
        MediaQuery.maybeOf(overlay.context)?.accessibleNavigation == true ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .accessibleNavigation;
    return accessible && request.actionLabel != null ? null : request.lifetime;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!overlay.mounted) {
      clear();
      return;
    }
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        if (_backgroundAt != null) return;
        _backgroundAt = _bannerNow();
        if (_active case final active?) {
          final banner = active.state;
          _timeLeft = active.leaving
              ? Duration.zero
              : banner != null
              ? banner._remainingLife
              : active.resuming
              ? active.restoredLife
              : _backgroundLife(active.request);
          _unmount(active);
        }
        for (final session in _exiting.toList()) {
          _gone(session);
        }
      case AppLifecycleState.resumed:
        if (_backgroundAt == null) return;
        _advanceInBackground();
        _backgroundAt = null;
        if (_active case final active?) {
          active
            ..resuming = true
            ..restoredLife = _timeLeft;
          _mount(active);
        }
      // Losing focus alone (e.g. Android's notification shade) does not hide
      // the app. Wait for hidden/paused before switching clocks.
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// Replay only elapsed reading time, never animations, haptics, or actions.
  /// Works even if the OS suspended Dart for the entire time we were away.
  void _advanceInBackground() {
    final since = _backgroundAt;
    if (since == null) return;
    final now = _bannerNow();
    var elapsed = now.difference(since);
    if (elapsed.isNegative) elapsed = Duration.zero;
    _backgroundAt = now;
    while (true) {
      final active = _active;
      if (active == null) return;
      final left = _timeLeft;
      if (left == null) return;
      if (elapsed < left) {
        _timeLeft = left - elapsed;
        return;
      }
      elapsed -= left;
      _gone(active);
    }
  }

  NexBannerHandle show(_BannerRequest request) {
    _advanceInBackground();
    _observe();
    final active = _active;
    final last =
        _waiting.lastOrNull ??
        (active?.leaving == false ? active?.request : null);
    if (last != null && last.merge(request)) {
      if (_backgroundAt != null && identical(last, active?.request)) {
        _timeLeft = _backgroundLife(last);
      }
      active?.entry?.markNeedsBuild();
      return NexBannerHandle._(this, last);
    }
    if (active == null) {
      _insert(request);
    } else if (active.request.important ||
        active.leaving && _waiting.isNotEmpty) {
      // Keep the order of important results. The latest confirmation only
      // needs one slot after them.
      final receipt = _waiting.indexWhere((item) => !item.important);
      if (request.important) {
        _waiting.insert(receipt < 0 ? _waiting.length : receipt, request);
      } else if (receipt < 0) {
        _waiting.add(request);
      } else {
        _waiting[receipt].closed.complete();
        _waiting[receipt] = request;
      }
      active.entry?.markNeedsBuild();
    } else {
      _active = null;
      _exiting.add(active);
      active.leaving = true;
      final state = active.state;
      // Install before disposing an unpainted receipt so observation stays
      // registered across the replacement.
      if (state == null) {
        _insert(request);
        _gone(active);
      } else {
        unawaited(state._dismiss());
        _insert(request);
      }
    }
    return NexBannerHandle._(this, request);
  }

  void _insert(_BannerRequest request, {bool promoted = false}) {
    final session = _BannerSession(request)..promoted = promoted;
    _active = session;
    if (_backgroundAt != null) {
      _timeLeft = _backgroundLife(request);
    } else {
      _mount(session);
    }
  }

  void _mount(_BannerSession session) {
    final request = session.request;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _NexBanner(
        session: session,
        kind: request.kind,
        actionLabel: request.actionLabel,
        onAction: request.act,
        haptics: request.haptics,
        repetitions: request.repetitions,
        pendingCount: identical(_active, session) ? _waiting.length : 0,
        previews: identical(_active, session)
            ? _waiting.take(2).toList()
            : const [],
        onGone: () {
          if (identical(session.entry, entry)) _gone(session, promoted: true);
        },
      ),
    );
    session.entry = entry;
    overlay.insert(entry);
  }

  void _unmount(_BannerSession session) {
    session.state?._suspend();
    session.state = null;
    final entry = session.entry;
    session.entry = null;
    if (overlay.mounted) entry?.remove();
  }

  void _gone(_BannerSession session, {bool promoted = false}) {
    if (session.request.closed.isCompleted) return;
    _exiting.remove(session);
    _unmount(session);
    session.request.closed.complete();
    if (identical(_active, session)) {
      _active = null;
      if (_waiting.isNotEmpty && overlay.mounted) {
        _insert(_waiting.removeAt(0), promoted: promoted);
      }
    }
    _stopIfIdle();
  }

  void hide(_BannerRequest request) {
    _advanceInBackground();
    if (_waiting.remove(request)) {
      request.closed.complete();
      _active?.entry?.markNeedsBuild();
    } else if (_active case final active?
        when identical(active.request, request)) {
      _gone(active);
    }
  }

  void clear() {
    for (final request in _waiting) {
      request.closed.complete();
    }
    _waiting.clear();
    if (_active case final active?) _gone(active);
    for (final session in _exiting.toList()) {
      _gone(session);
    }
  }
}

class _BannerSession {
  _BannerSession(this.request);

  final _BannerRequest request;
  OverlayEntry? entry;
  bool resuming = false;
  bool promoted = false;
  Duration? restoredLife;

  Duration? takeRestoredLife() {
    final remaining = restoredLife;
    restoredLife = null;
    resuming = false;
    return remaining;
  }

  bool leaving = false;
  _NexBannerState? state;
}

/// Tracks a banner from submission through dismissal, including its time in
/// the queue. Hiding it leaves unrelated requests in place.
class NexBannerHandle {
  NexBannerHandle._(this._queue, this._request);

  final _BannerQueue _queue;
  final _BannerRequest _request;

  Future<void> get closed => _request.closed.future;
  bool get isShowing => identical(_queue._active?.request, _request);

  void hide() => _queue.hide(_request);
}

void nexHideBanner() {
  _lastQueue?.clear();
  _lastQueue = null;
}
