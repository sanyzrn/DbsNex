import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/scheduler.dart' show Ticker, TickerCanceled;
import 'package:nex_ui/nex_ui.dart';

import 'nex_brand.dart';

part 'nex_pull_physics.dart';

enum NexRefreshOutcome { success, failed, cancelled }

/// Pull to refresh, in Nex's own shape (rebuilt in 2.3.3).
///
/// As the list is pulled down it moves with the finger and opens a strip of
/// sky behind it: three dotted clouds at three depths, drifting, and the
/// "nex" wordmark in the middle. The further the pull, the more of the x's
/// blue stroke is written in; past the point where letting go refreshes, the
/// dot after it pops into place with a small bounce. While the work runs the
/// wordmark does what it does at the top of the timeline — a light runs
/// along the stroke and the dot hops — and the clouds drift a little faster.
/// When it is done the dot gives one last hop, the list settles back, and
/// [onSettled] lets the page play its own "fresh" moment.
///
/// Works with clamping (Android) and bouncing (iOS) physics alike: it reads
/// the overscroll notifications a pull at the top produces, not the list's
/// offset alone.
class NexPullRefresh extends StatefulWidget {
  const NexPullRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.onSettled,
    this.semanticsLabel,
    this.controller,
    this.completion,
    this.skyInset = 0,
    this.skyRadius = 0,
    this.enabled = true,
  });

  /// Disable the gesture without replacing the scrollable under it. A mode
  /// switch (search, landscape) must preserve its attached ScrollPosition.
  final bool enabled;
  final Future<void> Function() onRefresh;
  final Widget child;
  final ScrollNotificationPredicate notificationPredicate;

  /// Called once a refresh has finished, as the list settles.
  final VoidCallback? onSettled;
  final String? semanticsLabel;
  final NexPullRefreshController? controller;
  final NexRefreshOutcome Function()? completion;

  /// Appearance of the painted strip only. The scroll view and gesture
  /// use the full viewport and keep their original offset and thresholds.
  final double skyInset;
  final double skyRadius;

  @override
  State<NexPullRefresh> createState() => _NexPullRefreshState();
}

enum _Mode { idle, dragging, armed, refreshing, done }

class _NexPullRefreshState extends State<NexPullRefresh>
    with TickerProviderStateMixin {
  /// How far the list has to come down before letting go refreshes.
  static const _threshold = 104.0;

  /// The strip held open while the refresh runs.
  static const _hold = 96.0;
  static const _max = 168.0;

  _Mode _mode = _Mode.idle;
  NexRefreshOutcome? _outcome;
  final _pointers = <int>{};
  bool _cancelledGesture = false;
  int _gestureGeneration = 0;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) widget.controller?._owner = this;
  }

  @override
  void didUpdateWidget(NexPullRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.enabled != widget.enabled) {
      if (identical(oldWidget.controller?._owner, this)) {
        oldWidget.controller?._owner = null;
      }
      if (widget.enabled) widget.controller?._owner = this;
    }
    if (oldWidget.enabled && !widget.enabled) _resetGesture();
  }

  void _resetGesture() {
    // A provider request already sent can finish, but it no longer owns
    // this gesture or its completion animation after changing modes.
    _gestureGeneration++;
    _mode = _Mode.idle;
    _outcome = null;
    _pointers.clear();
    _cancelledGesture = true;
    _drag = 0;
    _offset.stop();
    _offset.value = 0;
    _loop.stop();
    _loop.value = 0;
    _pop.stop();
    _pop.value = 0;
    _driftClock.stop();
    _drift.value = 0;
  }

  /// The finger's travel, before resistance.
  double _drag = 0;

  /// How far the list is moved down, which is what is drawn.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  );

  /// One turn of the wordmark's movement while the refresh runs.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: NexMotion.receipt * 2,
  );

  /// The dot arriving once letting go will refresh, and its last hop.
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: NexMotion.receipt,
  );

  /// How far the clouds have drifted, in seconds of drift: a clock that only
  /// ever runs forward, so the sky never jumps (2.3.5). It used to be one
  /// repeating lap, and at the end of each lap every cloud snapped back by a
  /// different amount — the scene came apart every few seconds.
  late final Ticker _driftClock = createTicker(_tickDrift);
  final _drift = ValueNotifier<double>(0);
  Duration _lastTick = Duration.zero;

  void _tickDrift(Duration elapsed) {
    final step = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    // A little faster while the refresh runs.
    final working = _mode == _Mode.refreshing || _mode == _Mode.done;
    _drift.value += step * (working ? 1.6 : 1);
  }

  void _startDrift() {
    if (_still || _driftClock.isActive) return;
    _lastTick = Duration.zero;
    unawaited(_driftClock.start());
  }

  @override
  void dispose() {
    if (identical(widget.controller?._owner, this)) {
      widget.controller?._owner = null;
    }
    _offset.dispose();
    _loop.dispose();
    _pop.dispose();
    _driftClock.dispose();
    _drift.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  /// A pull that gets heavier as it goes, like something on a spring.
  double _resist(double drag) => _max * (1 - math.exp(-drag / _max));

  bool _onNotification(ScrollNotification n) {
    if (!widget.enabled || !widget.notificationPredicate(n)) return false;
    if (_cancelledGesture) return false;
    if (_mode == _Mode.refreshing || _mode == _Mode.done) return false;
    if (n is ScrollStartNotification &&
        n.dragDetails != null &&
        n.metrics.extentBefore == 0) {
      _gestureGeneration++;
      _mode = _Mode.dragging;
      _outcome = null;
      _drag = 0;
      _offset.stop();
      _startDrift();
      return false;
    }
    if (_mode == _Mode.idle) return false;
    if (n is OverscrollNotification && n.dragDetails != null) {
      if (n.overscroll < 0) _move(_drag - n.overscroll);
    } else if (n is ScrollUpdateNotification) {
      if (n.metrics.pixels < 0) {
        // Bouncing physics: the list itself went past the top.
        _move(-n.metrics.pixels * 1.6);
      } else if (widget.controller == null &&
          (n.scrollDelta ?? 0) > 0 &&
          _drag > 0) {
        // Pushed back up before letting go.
        _move(math.max(0, _drag - n.scrollDelta!));
      }
    } else if (n is ScrollEndNotification ||
        (n is UserScrollNotification && n.direction == ScrollDirection.idle)) {
      unawaited(_release());
    }
    return false;
  }

  void _move(double drag) {
    _drag = drag;
    _offset.value = _resist(drag);
    final armed = _offset.value >= _threshold;
    if (armed && _mode == _Mode.dragging) {
      nexTick();
      setState(() => _mode = _Mode.armed);
      unawaited(_pop.forward(from: 0));
    } else if (!armed && _mode == _Mode.armed) {
      setState(() => _mode = _Mode.dragging);
      unawaited(_pop.reverse());
    }
  }

  Future<void> _release() async {
    if (!widget.enabled) return;
    final generation = _gestureGeneration;
    bool current() =>
        mounted && widget.enabled && generation == _gestureGeneration;
    if (_mode == _Mode.armed) {
      setState(() => _mode = _Mode.refreshing);
      unawaited(_offset.animateTo(_hold, duration: NexMotion.enter));
      if (!_still) unawaited(_loop.repeat());
      var outcome = NexRefreshOutcome.success;
      try {
        await widget.onRefresh();
        if (!current()) return;
        outcome = widget.completion?.call() ?? NexRefreshOutcome.success;
      } catch (_) {
        outcome = NexRefreshOutcome.failed;
      }
      if (!current()) return;
      _loop.stop();
      _loop.value = 0;
      setState(() {
        _mode = _Mode.done;
        _outcome = outcome;
      });
      if (outcome == NexRefreshOutcome.success) {
        nexBump();
        widget.onSettled?.call();
      }
      // The last hop, then the sky closes.
      if (!_still && outcome == NexRefreshOutcome.success) {
        try {
          await _pop.forward(from: 0).orCancel;
        } on TickerCanceled {
          return;
        }
      } else if (!_still && outcome == NexRefreshOutcome.failed) {
        await Future<void>.delayed(NexMotion.standard);
      }
      if (!current()) return;
    } else if (_mode != _Mode.dragging) {
      return;
    }
    _drag = 0;
    try {
      await _offset
          .animateTo(0, duration: NexMotion.exit, curve: NexMotion.exitCurve)
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!current()) return;
    _driftClock.stop();
    _pop.value = 0;
    setState(() => _mode = _Mode.idle);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Listener(
      onPointerDown: (event) {
        if (!widget.enabled) return;
        if (_pointers.isEmpty) _cancelledGesture = false;
        _pointers.add(event.pointer);
        if (_pointers.length > 1 &&
            (_mode == _Mode.dragging || _mode == _Mode.armed)) {
          _cancelledGesture = true;
          _mode = _Mode.dragging;
          unawaited(_release());
        }
      },
      onPointerUp: (event) => _pointers.remove(event.pointer),
      onPointerCancel: (event) {
        if (!widget.enabled) return;
        _pointers.remove(event.pointer);
        if (_mode == _Mode.dragging || _mode == _Mode.armed) {
          _cancelledGesture = true;
          _mode = _Mode.dragging;
          unawaited(_release());
        }
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: _onNotification,
        child: AnimatedBuilder(
          animation: Listenable.merge([_offset, _loop, _pop, _drift]),
          child: widget.child,
          builder: (context, child) {
            final offset = widget.enabled ? math.max(0.0, _offset.value) : 0.0;
            final working = _mode == _Mode.refreshing || _mode == _Mode.done;
            return Stack(
              children: [
                if (offset > 0.5)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: offset,
                    child: IgnorePointer(
                      key: working
                          ? const ValueKey('nex-pull-refreshing')
                          : null,
                      child: Semantics(
                        label: _mode == _Mode.refreshing
                            ? widget.semanticsLabel
                            : null,
                        liveRegion: _mode == _Mode.refreshing,
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: widget.skyInset,
                          ),
                          child: ClipRRect(
                            key: const ValueKey('nex-pull-surface'),
                            borderRadius: BorderRadius.circular(
                              widget.skyRadius,
                            ),
                            clipBehavior: widget.skyRadius == 0
                                ? Clip.none
                                : Clip.antiAlias,
                            child: CustomPaint(
                              painter: _SkyPainter(
                                height: offset,
                                reach: (offset / _threshold).clamp(0.0, 1.0),
                                armed: _mode != _Mode.dragging,
                                pop: _pop.value,
                                loop: _mode == _Mode.refreshing
                                    ? _loop.value
                                    : 0,
                                finishing:
                                    _mode == _Mode.done &&
                                    _outcome == NexRefreshOutcome.success,
                                drift: _drift.value,
                                sky: Color.alphaBlend(
                                  scheme.onSurface.withValues(alpha: 0.035),
                                  scheme.surfaceContainerLowest,
                                ),
                                cloud: scheme.onSurface,
                                ink: NexBrand.ink(theme.brightness),
                                accent: _outcome == NexRefreshOutcome.failed
                                    ? scheme.error
                                    : scheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(offset: Offset(0, offset), child: child),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The strip of sky a pull opens: dotted clouds drifting at three depths,
/// and the wordmark in the middle.
class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.height,
    required this.reach,
    required this.armed,
    required this.pop,
    required this.loop,
    required this.finishing,
    required this.drift,
    required this.sky,
    required this.cloud,
    required this.ink,
    required this.accent,
  });

  final double height;
  final double reach;
  final bool armed;
  final double pop;
  final double loop;
  final bool finishing;
  final double drift;
  final Color sky;
  final Color cloud;
  final Color ink;
  final Color accent;

  /// Where each cloud sits: across (0–1), how high in the strip, how big,
  /// how faint, and how fast it drifts — the near ones faster.
  /// How fast the slowest cloud crosses, in logical pixels a second.
  static const _pace = 14.0;

  static const _clouds = [
    (x: 0.05, y: 0.16, scale: 0.72, alpha: 0.17, speed: 0.6, seed: 1),
    (x: 0.30, y: 0.04, scale: 0.45, alpha: 0.09, speed: 0.3, seed: 2),
    (x: 0.48, y: 0.22, scale: 0.60, alpha: 0.14, speed: 0.5, seed: 3),
    (x: 0.66, y: 0.08, scale: 0.50, alpha: 0.10, speed: 0.35, seed: 1),
    (x: 0.84, y: 0.18, scale: 0.80, alpha: 0.20, speed: 0.9, seed: 3),
    (x: 0.97, y: 0.02, scale: 0.40, alpha: 0.08, speed: 0.25, seed: 2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    // The clouds come in once there is sky above the wordmark for them, so
    // a short pull shows the wordmark alone rather than the two crowded.
    final open = Curves.easeOut.transform(
      ((size.height - 72) / 36).clamp(0.0, 1.0),
    );
    for (final c in _clouds) {
      if (open <= 0) break;
      final dots = _DottedCloud.of(c.seed, c.scale);
      // Drifting sideways, round and round, the near ones faster.
      final span = size.width + dots.width;
      // Wholly outside the strip at both ends of its way across, so a cloud
      // drifts in from the edge rather than appearing inside it.
      final x =
          (c.x * span + drift * _pace * c.speed * 2.5) % span - dots.width;
      // Settling into place as the strip opens.
      final y = size.height * c.y + (1 - open) * 18;
      canvas.drawRawPoints(
        ui.PointMode.points,
        dots.at(Offset(x, y)),
        Paint()
          ..color = cloud.withValues(alpha: c.alpha * open)
          ..strokeWidth = _DottedCloud.dot
          ..strokeCap = StrokeCap.square,
      );
    }

    // The wordmark, fading and growing in with the pull.
    const wordHeight = 21.0;
    final bounds = NexBrand.wordBounds;
    final wordWidth = wordHeight * bounds.width / bounds.height;
    final show = ((reach - 0.25) / 0.5).clamp(0.0, 1.0);
    if (show <= 0) return;
    final scale = 0.86 + 0.14 * Curves.easeOutBack.transform(show);
    // A fixed distance above the list, so it rises with the pull.
    final center = Offset(size.width / 2, size.height - 30);
    // The dot: arrives with a bounce once letting go will refresh, hops
    // while the work runs, and hops once more when it is done.
    final cycle = loop;
    double hop(double t, double a, double b) =>
        math.sin(math.pi * ((t - a) / (b - a)).clamp(0.0, 1.0));
    final dot = armed
        ? (finishing ? 1.0 : Curves.elasticOut.transform(pop.clamp(0.0, 1.0)))
        : 0.0;
    final lift = finishing ? hop(pop, 0, 0.7) : hop(cycle, 0.35, 0.85);
    final squash = finishing
        ? hop(pop, 0.7, 1) * 0.18
        : hop(cycle, 0.85, 1) * 0.18;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-wordWidth / 2, -wordHeight / 2);
    nexPaintLogotype(
      canvas,
      Size(wordWidth, wordHeight),
      ink: ink,
      accent: accent,
      opacity: show,
      written: armed ? 1 : reach,
      light: Curves.easeInOutCubic.transform(((cycle) / 0.6).clamp(0.0, 1.0)),
      dot: dot,
      lift: lift,
      squash: squash,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.height != height ||
      old.reach != reach ||
      old.armed != armed ||
      old.pop != pop ||
      old.loop != loop ||
      old.finishing != finishing ||
      old.drift != drift ||
      old.sky != sky ||
      old.accent != accent;
}

/// A cloud drawn as a grid of small square dots — solid inside, dithered
/// toward its edge — worked out once per shape and size and kept.
class _DottedCloud {
  _DottedCloud._(this._points, this.width);

  /// The size of a dot, and the step between them.
  static const dot = 2.0;
  static const _step = 3.0;

  final List<Offset> _points;
  final double width;

  static final _cache = <(int, double), _DottedCloud>{};

  static _DottedCloud of(int seed, double scale) =>
      _cache[(seed, scale)] ??= _build(seed, scale);

  /// Puffs of a stepped, low cloud: a flat base and two or three domes.
  static _DottedCloud _build(int seed, double scale) {
    final w = 120.0 * scale;
    final h = 40.0 * scale;
    final puffs = switch (seed) {
      1 => [(0.30, 0.55, 0.30), (0.55, 0.38, 0.34), (0.80, 0.60, 0.24)],
      2 => [(0.25, 0.50, 0.26), (0.50, 0.42, 0.30), (0.75, 0.55, 0.22)],
      _ => [(0.22, 0.60, 0.22), (0.45, 0.35, 0.32), (0.72, 0.48, 0.28)],
    };
    double inside(double x, double y) {
      // How deep into the cloud a point is: above 0 inside, 1 well within.
      var best = -1.0;
      for (final (cx, cy, r) in puffs) {
        final dx = (x / w - cx) / (r * 1.2);
        final dy = (y / h - cy) / r;
        best = math.max(best, 1 - math.sqrt(dx * dx + dy * dy));
      }
      // The flat base.
      if (y / h > 0.62 && y / h < 0.95 && x / w > 0.1 && x / w < 0.92) {
        best = math.max(best, math.min(0.95 - y / h, 0.3) * 2);
      }
      return best;
    }

    final points = <Offset>[];
    var row = 0;
    for (var y = 0.0; y < h; y += _step, row++) {
      var col = 0;
      for (var x = 0.0; x < w; x += _step, col++) {
        final depth = inside(x, y);
        if (depth <= 0) continue;
        // Dithered near the edge: every other dot, then every one.
        if (depth < 0.22 && (row + col).isOdd) continue;
        points.add(Offset(x, y));
      }
    }
    return _DottedCloud._(points, w);
  }

  /// The dots, moved to [origin], ready to draw.
  Float32List at(Offset origin) {
    final out = Float32List(_points.length * 2);
    for (var i = 0; i < _points.length; i++) {
      out[i * 2] = _points[i].dx + origin.dx;
      out[i * 2 + 1] = _points[i].dy + origin.dy;
    }
    return out;
  }
}

/// A one-shot band of light across [child], played whenever [pulse] changes:
/// what a refresh leaves on the thing it refreshed.
class NexRefreshCompletion extends StatefulWidget {
  const NexRefreshCompletion({
    super.key,
    required this.pulse,
    required this.child,
    this.strength = 0.3,
    this.enabled = true,
  });
  final bool enabled;
  final ValueListenable<int> pulse;
  final Widget child;
  final double strength;

  @override
  State<NexRefreshCompletion> createState() => _NexRefreshCompletionState();
}

class _NexRefreshCompletionState extends State<NexRefreshCompletion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _receipt = AnimationController(
    vsync: this,
    duration: NexMotion.receipt,
  );

  @override
  void initState() {
    super.initState();
    widget.pulse.addListener(_play);
  }

  @override
  void didUpdateWidget(NexRefreshCompletion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulse != widget.pulse) {
      oldWidget.pulse.removeListener(_play);
      widget.pulse.addListener(_play);
    }
    if (oldWidget.enabled && !widget.enabled) {
      _receipt.stop();
      _receipt.value = 0;
    }
  }

  void _play() {
    if (!widget.enabled || MediaQuery.disableAnimationsOf(context)) return;
    unawaited(_receipt.forward(from: 0));
  }

  @override
  void dispose() {
    widget.pulse.removeListener(_play);
    _receipt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (widget.enabled)
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: NexSpacing.lg,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CompletionMark(
                    _receipt,
                    Theme.of(context).colorScheme.primary,
                    widget.strength,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Two fine accents gather into Nex's dot, then quietly disappear. Only this
/// small top strip repaints; the child's layout/state never changes on a pulse.
class _CompletionMark extends CustomPainter {
  _CompletionMark(this.progress, this.color, this.strength)
    : super(repaint: progress);
  final Animation<double> progress;
  final Color color;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final gather = NexMotion.curve.transform((t / 0.7).clamp(0, 1));
    final fade = math.sin(math.pi * t);
    final center = Offset(size.width / 2, NexSpacing.sm);
    final span = math.min(40.0, size.width / 8);
    final gap = 4 + span * (1 - gather);
    final length = 14 * (1 - gather);
    final ink = Paint()
      ..color = color.withValues(alpha: (strength * 2 * fade).clamp(0, 1))
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center - Offset(gap + length, 0),
      center - Offset(gap, 0),
      ink,
    );
    canvas.drawLine(
      center + Offset(gap, 0),
      center + Offset(gap + length, 0),
      ink,
    );
    canvas.drawCircle(center, 1.5 + 1.3 * gather, ink);
  }

  @override
  bool shouldRepaint(_CompletionMark oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strength != strength ||
      oldDelegate.progress != progress;
}
