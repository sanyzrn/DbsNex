part of '../timeline_screen.dart';

class _DepartingRow {
  _DepartingRow({required this.startSize, required this.startOpacity});

  final double startSize;
  final double startOpacity;
  Animation<double>? animation;
  bool listenerAttached = false;
  final cancelled = ValueNotifier<bool>(false);
  bool disposed = false;

  void disposeNotifier() {
    if (disposed) return;
    disposed = true;
    cancelled.dispose();
  }
}

class _ArrivingRow {
  _ArrivingRow({required this.startSize, required this.startOpacity});

  final double startSize;
  final double startOpacity;
  Animation<double>? animation;
  bool listenerAttached = false;
}

/// Keeps the sliver lazy. Only changed rows move; ordinary rebuilds and
/// scrolling do not restart entrances or create a second copy of the list.
class _TimelineList extends StatefulWidget {
  const _TimelineList({
    super.key,
    required this.rows,
    required this.fixedPrefix,
    required this.builder,
    required this.removedBuilder,
    required this.preservePinPosition,
    this.canAnimatePinDeparture,
    required this.paintDeparture,
  });

  final List<_TimelineRow> rows;
  final bool preservePinPosition;
  final bool Function(_TimelineRow)? canAnimatePinDeparture;
  final bool Function(_TimelineRow) paintDeparture;
  final int Function(NexCardDensity) fixedPrefix;
  final Widget Function(BuildContext, _TimelineRow) builder;
  final Widget Function(BuildContext, _TimelineRow) removedBuilder;

  @override
  State<_TimelineList> createState() => _TimelineListState();
}

class _TimelineListState extends State<_TimelineList> {
  static const _departFade = Interval(0.50, 1.0, curve: Curves.easeInCubic);
  static const _departSize = Interval(0.0, 0.90, curve: NexMotion.moveCurve);
  static const _arriveSize = Interval(0.0, 0.82, curve: NexMotion.moveCurve);
  static const _arriveFade = Interval(0.18, 1.0, curve: NexMotion.curve);
  static const _resumedArrive = Interval(0.0, 0.85, curve: NexMotion.curve);
  static const _tuckScale = 0.97;

  final _list = GlobalKey<SliverAnimatedListState>();
  late List<_TimelineRow> _rows = List.of(widget.rows);
  final _mountedRows = <String, int>{};
  final _departing = <String, _DepartingRow>{};
  final _arriving = <String, _ArrivingRow>{};
  late Map<String, int> _indices = _indexRows();
  Map<String, int> _indexRows() => {
    for (var i = 0; i < _rows.length; i++) _rows[i].key: i,
  };

  void _track(String key, int delta) {
    final count = (_mountedRows[key] ?? 0) + delta;
    if (count <= 0) {
      _mountedRows.remove(key);
    } else {
      _mountedRows[key] = count;
    }
  }

  ({double size, double opacity}) _departState(_DepartingRow row) {
    final t = (row.animation?.value ?? 1.0).clamp(0.0, 1.0);
    return (
      size: (row.startSize * _departSize.transform(t)).clamp(0.01, 1.0),
      opacity: (row.startOpacity * _departFade.transform(t)).clamp(0.0, 1.0),
    );
  }

  ({double size, double opacity}) _arriveState(_ArrivingRow row) {
    final t = (row.animation?.value ?? 1.0).clamp(0.0, 1.0);
    final resumed = row.startSize > 0.01 || row.startOpacity > 0;
    if (resumed) {
      final eased = _resumedArrive.transform(t);
      return (
        size: ui.lerpDouble(row.startSize, 1.0, eased)!.clamp(0.01, 1.0),
        opacity: ui.lerpDouble(row.startOpacity, 1.0, eased)!.clamp(0.0, 1.0),
      );
    }
    final sizeT = _arriveSize.transform(t);
    final fadeT = _arriveFade.transform(t);
    return (
      size: ui.lerpDouble(0.01, 1.0, sizeT)!.clamp(0.01, 1.0),
      opacity: fadeT.clamp(0.0, 1.0),
    );
  }

  @override
  void dispose() {
    for (final dep in _departing.values) {
      dep.disposeNotifier();
    }
    _departing.clear();
    _arriving.clear();
    super.dispose();
  }

  bool _appending() {
    if (_rows.isEmpty ||
        widget.rows.length <= _rows.length ||
        _departing.isNotEmpty ||
        _arriving.isNotEmpty) {
      return false;
    }
    for (var i = 0; i < _rows.length; i++) {
      if (_rows[i].key != widget.rows[i].key) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(_TimelineList old) {
    super.didUpdateWidget(old);
    final list = _list.currentState;
    if (list == null) {
      _rows = List.of(widget.rows);
      _indices = _indexRows();
      return;
    }
    // The same rows, by identity, in the same order: nothing was inserted,
    // nothing was removed, and the mounted bookkeeping and indices are still
    // the truth. The cache upstream hands the same list back for every
    // rebuild that changed no note, so the diff — the key map, the stable
    // subsequence, the splices — is skipped for all of those.
    if (identical(widget.rows, old.rows)) return;
    // Paging preserves every existing key and has no entrance animation.
    // Avoid building a second index and computing a common subsequence.
    if (_appending()) {
      final start = _rows.length;
      for (var i = start; i < widget.rows.length; i++) {
        _indices[widget.rows[i].key] = i;
        list.insertItem(i, duration: Duration.zero);
      }
      _rows = widget.rows;
      return;
    }
    // Put the new pinned row in place before anchor correction. Below
    // that anchor, the source row can shrink just like an ordinary delete.
    final motion = !MediaQuery.disableAnimationsOf(context);
    final animate = motion && !widget.preservePinPosition;
    final next = {
      for (var i = 0; i < widget.rows.length; i++) widget.rows[i].key: i,
    };
    final stable = _stableKeys(next);
    // Limit entrances to a viewport-sized neighbourhood, even when a filter
    // changes hundreds of rows. Unbuilt departures have zero duration too.
    final firstBuilt = _rows.indexWhere(
      (row) => _mountedRows.containsKey(row.key),
    );
    final first = math.min(
      math.max(0, firstBuilt),
      math.max(0, widget.rows.length - 1),
    );
    for (var i = _rows.length - 1; i >= 0; i--) {
      final row = _rows[i];
      if (stable.contains(row.key)) continue;
      final arriving = _arriving.remove(row.key);
      final visible =
          _mountedRows.containsKey(row.key) &&
          (animate ||
              (motion && widget.canAnimatePinDeparture?.call(row) == true));
      _DepartingRow? dep;
      if (visible) {
        final initial =
            arriving != null && (arriving.animation?.value ?? 1.0) < 1.0
            ? _arriveState(arriving)
            : (size: 1.0, opacity: 1.0);
        final previous = _departing.remove(row.key);
        if (previous != null) {
          previous.cancelled.value = true;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => previous.disposeNotifier(),
          );
        }
        dep = _departing[row.key] = _DepartingRow(
          startSize: initial.size,
          startOpacity: initial.opacity,
        );
      }
      final paintDeparture = widget.paintDeparture(row);
      list.removeItem(i, (context, animation) {
        final contents = widget.removedBuilder(context, row);
        // Keep the old vertical reflow, but let the overlay be the only
        // visible copy of the deleted card.
        final child = paintDeparture
            ? contents
            : Opacity(opacity: 0, child: contents);
        if (dep == null) {
          return ExcludeSemantics(
            child: IgnorePointer(
              child: _departTransition(
                animation,
                child,
                startSize: 1.0,
                startOpacity: 1.0,
              ),
            ),
          );
        }
        dep.animation = animation;
        if (!dep.listenerAttached) {
          dep.listenerAttached = true;
          final tracked = dep;
          animation.addStatusListener((status) {
            if (status == AnimationStatus.dismissed) {
              if (identical(_departing[row.key], tracked)) {
                _departing.remove(row.key);
              }
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => tracked.disposeNotifier(),
              );
            }
          });
        }
        return ValueListenableBuilder<bool>(
          valueListenable: dep.cancelled,
          builder: (context, cancelled, child) =>
              cancelled ? const SizedBox.shrink() : child!,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: _departTransition(
                animation,
                child,
                startSize: dep.startSize,
                startOpacity: dep.startOpacity,
              ),
            ),
          ),
        );
      }, duration: visible ? NexMotion.slow : Duration.zero);
    }
    // Rows only added after the last one, with every row there before still
    // in place, are the next window arriving under a scroll — older notes,
    // not new ones. They take their place without an entrance: sliding in
    // at the bottom of a list someone is dragging through was a stutter, and
    // it is not news (2.4.0).
    final paging =
        stable.length == _rows.length &&
        _rows.isNotEmpty &&
        widget.rows.length > _rows.length &&
        widget.rows[_rows.length - 1].key == _rows.last.key;
    for (var i = 0; i < widget.rows.length; i++) {
      final row = widget.rows[i];
      if (!stable.contains(row.key)) {
        final dep = _departing.remove(row.key);
        if (dep != null) {
          final current = _departState(dep);
          dep.cancelled.value = true;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => dep.disposeNotifier(),
          );
          _arriving[row.key] = _ArrivingRow(
            startSize: current.size,
            startOpacity: current.opacity,
          );
        } else if (animate && !paging && i >= first && i < first + 24) {
          _arriving[row.key] = _ArrivingRow(startSize: 0.01, startOpacity: 0);
        } else {
          _arriving.remove(row.key);
        }
        final shouldAnimate =
            dep != null || (animate && !paging && i >= first && i < first + 24);
        list.insertItem(
          i,
          duration: shouldAnimate && animate ? NexMotion.enter : Duration.zero,
        );
      }
    }
    // Sliver mutations schedule the next build. Replace the data snapshot
    // once, avoiding a list splice for every filtered or reordered row.
    _rows = List.of(widget.rows);
    _indices = _indexRows();
  }

  /// Longest increasing subsequence in O(n log n): keep the largest set of
  /// unchanged rows in place, including their swipe, fold and selection state.
  Set<String> _stableKeys(Map<String, int> next) {
    final keys = <String>[];
    var last = -1;
    var ordered = true;
    for (final row in _rows) {
      final index = next[row.key];
      if (index == null) continue;
      keys.add(row.key);
      if (index <= last) ordered = false;
      last = index;
    }
    // Paging, captures, ordinary deletions and most filters preserve the
    // relative order of every surviving note. Their full intersection is
    // already the longest subsequence, so skip the binary searches.
    if (ordered) return keys.toSet();
    final tails = <int>[];
    final previous = List.filled(keys.length, -1);
    for (var i = 0; i < keys.length; i++) {
      var lo = 0;
      var hi = tails.length;
      while (lo < hi) {
        final mid = (lo + hi) ~/ 2;
        if (next[keys[tails[mid]]]! < next[keys[i]]!) {
          lo = mid + 1;
        } else {
          hi = mid;
        }
      }
      if (lo > 0) previous[i] = tails[lo - 1];
      if (lo == tails.length) {
        tails.add(i);
      } else {
        tails[lo] = i;
      }
    }
    final stable = <String>{};
    for (var i = tails.isEmpty ? -1 : tails.last; i >= 0; i = previous[i]) {
      stable.add(keys[i]);
    }
    return stable;
  }

  Widget _departTransition(
    Animation<double> animation,
    Widget child, {
    required double startSize,
    required double startOpacity,
  }) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }
    final fade = animation.drive(CurveTween(curve: _departFade));
    final size = animation.drive(CurveTween(curve: _departSize));
    return SizeTransition(
      sizeFactor: startSize < 1.0
          ? size.drive(Tween(begin: 0.0, end: startSize))
          : size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: startOpacity < 1.0
            ? fade.drive(Tween(begin: 0.0, end: startOpacity))
            : fade,
        child: ScaleTransition(
          scale: fade.drive(Tween(begin: _tuckScale, end: 1.0)),
          child: SlideTransition(
            textDirection: Directionality.of(context),
            position: fade.drive(
              Tween(begin: const Offset(-0.02, 0), end: Offset.zero),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _arriveTransition(
    String key,
    Animation<double> animation,
    Widget child,
  ) {
    // A steady row needs no entrance clip. Leaving it there would crop a
    // card travelling here from a different row or column.
    if (identical(animation, kAlwaysCompleteAnimation) ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final arriving = _arriving[key];
    if (arriving != null) {
      arriving.animation = animation;
      if (!arriving.listenerAttached) {
        arriving.listenerAttached = true;
        animation.addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            if (identical(_arriving[key], arriving)) {
              _arriving.remove(key);
            }
          }
        });
      }
    }
    final startSize = arriving?.startSize ?? 0.01;
    final startOpacity = arriving?.startOpacity ?? 0.0;
    final resumed = startSize > 0.01 || startOpacity > 0;
    final sizeCurve = animation.drive(
      CurveTween(curve: resumed ? _resumedArrive : _arriveSize),
    );
    final fadeCurve = animation.drive(
      CurveTween(curve: resumed ? _resumedArrive : _arriveFade),
    );
    return SizeTransition(
      // Keep a leading arrival measurable on its first frame, so the
      // group's sliver does not discard a zero-height first row.
      sizeFactor: sizeCurve.drive(Tween(begin: startSize, end: 1.0)),
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: fadeCurve.drive(Tween(begin: startOpacity, end: 1.0)),
        child: ScaleTransition(
          scale: fadeCurve.drive(
            Tween(
              begin: ui.lerpDouble(_tuckScale, 1.0, startOpacity)!,
              end: 1.0,
            ),
          ),
          child: SlideTransition(
            textDirection: Directionality.of(context),
            position: fadeCurve.drive(
              Tween(
                begin: Offset(0, 0.025 * (1 - startOpacity)),
                end: Offset.zero,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _ReadingList(
    key: _list,
    initialItemCount: _rows.length,
    fixedPrefix: widget.fixedPrefix,
    findChildIndexCallback: (key) =>
        key is ValueKey<String> ? _indices[key.value] : null,
    itemBuilder: (context, index, animation) {
      final row = _rows[index];
      return _LiveTimelineRow(
        key: ValueKey(row.key),
        onMount: () => _track(row.key, 1),
        onUnmount: () => _track(row.key, -1),
        child: _arriveTransition(
          row.key,
          animation,
          widget.builder(context, row),
        ),
      );
    },
  );
}

class _LiveTimelineRow extends StatefulWidget {
  const _LiveTimelineRow({
    super.key,
    required this.onMount,
    required this.onUnmount,
    required this.child,
  });
  final VoidCallback onMount;
  final VoidCallback onUnmount;
  final Widget child;

  @override
  State<_LiveTimelineRow> createState() => _LiveTimelineRowState();
}

class _LiveTimelineRowState extends State<_LiveTimelineRow> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void dispose() {
    widget.onUnmount();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
