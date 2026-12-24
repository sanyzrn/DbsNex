part of '../timeline_screen.dart';

/// What the list's own movement does to the screen around it: the scroll
/// tick, the window of notes, the day chip, and the dock stepping back.
/// Split out of timeline_screen.dart, which was at the size limit.
mixin _TimelineScrollFields on _TimelineStateBase {
  bool? _diagnosticLandscape;
  bool _diagnosticScrolling = false;

  /// Bumped when a classic Home pull finishes; the completion accent
  /// plays once. The controller does not change physics without an owner.
  final _refreshPulse = ValueNotifier<int>(0);
  final _pullRefresh = NexPullRefreshController();
  bool _lastBriefRefreshFailed = false;
  bool _pullCancelled = false;

  final ValueNotifier<int> _frameReclip = ValueNotifier<int>(0);
  double? _lastClipTagTop;
  double? _recapClipLimit;
  double _lastClipScrollOffset = 0;
  double? _tagPinOffset;

  /// Where the list was when it last buzzed.
  double _lastTickOffset = 0;
  static const _scrollTickDistance = 64.0;
  static const _trimBelow = 1500.0;

  /// The pinch's fingers, while they are down. See `_pinchMove`.
  final _pinchPointers = <int, Offset>{};
  final _pinchNotePointers = <int>{};

  /// More than one finger has touched the list since it was last empty of
  /// fingers. Keep the list still until all fingers lift.
  bool _multiTouch = false;
  double? _pinchDistance;
  bool _pinchApplied = false;
}

extension _TimelineScroll on TimelineScreenState {
  Widget _wrapInRefresh({
    required bool enabled,
    required double cardInset,
    required double cardRadius,
    required Widget child,
  }) {
    child = _trackPinch(child: child);
    // Keep the wrapper and its scrollable mounted across preference changes.
    return NexPullRefresh(
      enabled: enabled,
      skyInset: cardInset,
      skyRadius: cardRadius,
      controller: _pullRefresh,
      completion: () =>
          _pullCancelled ||
              !_aiHeaderAvailable ||
              !widget.preferences.showDaySummary
          ? NexRefreshOutcome.cancelled
          : _lastBriefRefreshFailed
          ? NexRefreshOutcome.failed
          : NexRefreshOutcome.success,
      semanticsLabel: AppLocalizations.of(context).recapRefreshing,
      // Let the end arrive even if a second finger landed during a pull:
      // the gesture is cancelled rather than leaving a half-drawn sky.
      notificationPredicate: (notification) =>
          notification.depth == 0 &&
          (!_multiTouch || notification is ScrollEndNotification),
      onSettled: () => _refreshPulse.value++,
      onRefresh: () async {
        _lastBriefRefreshFailed = false;
        _pullCancelled = false;
        final settings = _briefSettingsSignature();
        // Keep the previous sponsor cool-off and shared recap flight;
        // the manual pull must not start a parallel provider request.
        await Future.wait<void>([
          _sponsor.refresh(manual: true),
          _loadAiSummary(force: true, manual: true),
        ]);
        if (!mounted) return;
        _pullCancelled = settings != _briefSettingsSignature();
        _rebuild(() {});
      },
      child: NexRefreshCompletion(
        enabled: enabled,
        pulse: _refreshPulse,
        strength: 0.14,
        child: child,
      ),
    );
  }

  void _scrollToTop() {
    if (widget.locked || _searching || _claimedByOverlay()) return;
    if (_scroll.positions.length != 1) return;
    final position = _scroll.position;
    if (!position.hasContentDimensions) return;
    final top = position.minScrollExtent;
    if (position.pixels <= top) return;
    final duration = NexMotion.of(context, NexMotion.enter);
    if (duration == Duration.zero) {
      position.jumpTo(top);
      return;
    }
    unawaited(
      position.animateTo(top, duration: duration, curve: NexMotion.curve),
    );
  }

  bool _onScroll(ScrollNotification notification) {
    // The timeline's own scroll only: the tag row's horizontal scroll bubbles
    // through the viewport with a depth above zero, and its metrics are not
    // the list's — a horizontal drag used to tick, trim and re-name the
    // sticky day as though the notes had moved.
    if (notification.depth != 0) return false;
    // A scroll that has come to rest near the top, however it got there.
    if (!_diagnosticScrolling &&
        notification is ScrollEndNotification &&
        notification.metrics.pixels < _TimelineScrollFields._trimBelow &&
        !_searching) {
      _model.trimWindow();
    }
    if (notification is! ScrollUpdateNotification) return false;
    if (notification.dragDetails != null) _deleteDust.clear();
    _queueStickyDay();
    _followDock(notification);
    final offset = notification.metrics.pixels;
    // Back within a few screens of the top: the depth scrolled earlier is no
    // longer needed, so it stops costing every change a full re-read.
    // Only for a finger moving it up: a scroll the app starts itself (to a
    // reminder's note, say) passes through here on its way down.
    if (!_diagnosticScrolling &&
        offset < _TimelineScrollFields._trimBelow &&
        !_searching &&
        notification.dragDetails != null &&
        (notification.scrollDelta ?? 0) < 0) {
      _model.trimWindow();
    }
    final travelled = (offset - _lastTickOffset).abs();
    if (travelled < _TimelineScrollFields._scrollTickDistance) return false;
    // A jump this large is not a finger — it is the list being replaced
    // under one, which happens every time search opens or a filter changes.
    // Re-anchor silently rather than buzzing at a scroll nobody performed.
    final jumped = travelled > _TimelineScrollFields._scrollTickDistance * 8;
    _lastTickOffset = offset;
    if (!jumped && !_diagnosticScrolling) nexTick();
    return false;
  }

  /// Grows the timeline window when the list is close to its end.
  ///
  /// Not while searching — search results are their own query, not
  /// [NexServices.loadMoreTimeline]'s window.
  void _maybeLoadMore() {
    if (_diagnosticScrolling || _searching || !_rowsCache.grows) return;
    _model.loadMore();
  }

  /// Below this the dock is always whole: the top of the home screen is
  /// where its destinations are looked for.
  static const _dockWholeAbove = 120.0;

  /// A finger has to carry the list this far down before the destinations
  /// step back, and this far back up before they return — less, because
  /// turning round is the plainer signal.
  static const _dockAwayAfter = 48.0;
  static const _dockBackAfter = 24.0;

  /// Steps the dock's four destinations back while someone reads down the
  /// list, and brings them back the moment they turn round (2.8.0).
  ///
  /// The bar and the fade behind it cover the bottom fifth of the screen,
  /// which is a fifth of every note being read. Capture stays exactly where
  /// it is — the one thing on this screen that must never move — and the
  /// other four are a short pull away: back up a little, at the top, at the
  /// end of the list.
  ///
  /// Only a person steps them back. A scroll the app starts itself — to a
  /// reminder's note, back to the top for a search — is not reading. A
  /// flick counts as a whole, its glide included (2.8.1): it used to count
  /// only the part under the finger, so a quick flick that sent the list a
  /// screen down often left the dock up while a slow drag hid it, and which
  /// one it would be looked random.
  void _followDock(ScrollUpdateNotification notification) {
    final metrics = notification.metrics;
    if (metrics.pixels < _dockWholeAbove ||
        metrics.extentAfter <= 0 ||
        _selecting ||
        _searching) {
      _dockTravel = 0;
      _setDockAway(false);
      return;
    }
    final delta = notification.scrollDelta ?? 0;
    if (delta == 0) return;
    if (delta.sign != _dockTravel.sign) _dockTravel = 0;
    _dockTravel += delta;
    // Not idle while a finger moves the list and through the glide it
    // leaves; idle under a scroll the app drives itself.
    final byPerson =
        notification.dragDetails != null ||
        (_scroll.hasClients &&
            _scroll.positions.length == 1 &&
            _scroll.position.userScrollDirection != ScrollDirection.idle);
    if (_dockTravel >= _dockAwayAfter && byPerson) {
      _setDockAway(true);
    } else if (_dockTravel <= -_dockBackAfter) {
      _setDockAway(false);
    }
  }

  /// Steps the destinations back, or returns them. Says so once, when it
  /// changes: the scroll that asks does so on every frame.
  void _setDockAway(bool away) {
    if (_dockAway.value == away || !mounted) return;
    // Someone finding their way by touch or by a switch gets a dock that
    // stays where it was found.
    if (away && MediaQuery.accessibleNavigationOf(context)) return;
    _dockAway.value = away;
    _dockRecede
      ..duration = NexMotion.of(context, NexMotion.slow)
      ..reverseDuration = NexMotion.of(context, NexMotion.morph);
    if (away) {
      unawaited(_dockRecede.forward());
    } else {
      unawaited(_dockRecede.reverse());
    }
  }
}
