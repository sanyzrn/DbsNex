import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/card_audio.dart';

/// The app's one route observer.
///
/// A screen that needs to know it has been covered and then uncovered again
/// subscribes to this. There is exactly one because a `RouteObserver` only
/// reports routes pushed onto the navigator it is installed on, and a second
/// one installed elsewhere would silently report nothing.
///
/// Typed on `ModalRoute` rather than `PageRoute` so a bottom sheet counts:
/// opening Settings over the timeline and coming back is leaving and
/// returning by any reading a person would give those words.
///
/// It also stops a recording played from a card when a page is pushed over
/// the list (2.8.2) — see [NexCardAudio]; a sheet over it leaves it playing.
final nexRouteObserver = _NexRouteObserver();

class _NexRouteObserver extends RouteObserver<ModalRoute<void>> {
  // isCurrent becomes true at pop start. A PageRoute's secondary
  // animation can stay dismissed for a PopupRoute or a custom page.
  // Only collect exits for routes that have requested them.
  final _exits = Expando<Set<Future<void>>>();

  Future<void>? exitAbove(ModalRoute<dynamic> route) {
    final pending = _exits[route] ??= <Future<void>>{};
    if (pending.isEmpty) return null;
    if (pending.length == 1) return pending.single;
    return Future.wait(pending).then<void>((_) {});
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final pending = previousRoute == null ? null : _exits[previousRoute];
    if (pending != null && route is TransitionRoute<dynamic>) {
      final done = route.completed.then<void>((_) {});
      pending.add(done);
      unawaited(done.then<void>((_) => pending.remove(done)));
    }
    super.didPop(route, previousRoute);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    nexCardAudioObserver.didPush(route, previousRoute);
  }
}
