import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient, lerpDouble;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// The constellation behind the profile's name: Nex's "one mind, a thousand
/// connections", drawn from the name itself.
///
/// Every letter is a star, so a longer name is a larger sky, and the same
/// name always draws the same one. Each star is joined to its nearest
/// neighbours. The sky is alive but quiet: the stars drift a few pixels and
/// twinkle out of step, and every few seconds a spark of light runs along a
/// path of connections — a thought passing through — and lights each star it
/// reaches. Typing the name re-forms it: the old sky fades as the new one
/// gathers.
///
/// It stays out of the middle, where the photo and the name are, and holds
/// still when animations are off.
class ProfileConstellation extends StatefulWidget {
  const ProfileConstellation({
    super.key,
    required this.name,
    required this.color,
  });

  final String name;
  final Color color;

  /// One turn of the sky: drift, twinkle and sparks all repeat on it.
  static const cycle = Duration(seconds: 12);

  /// Whether the sky moves at all.
  ///
  /// Off under `flutter test`, where the clock is fake and a repeating
  /// animation would keep a test that waits for the screen to settle waiting
  /// for ever — as [NexLivingLogotype] does. Not `const`, so a test can turn
  /// it back on.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  /// A seed that is the same for the same name on every run — unlike
  /// [String.hashCode], which is free to change between them.
  static int seedOf(String name) {
    var seed = 17;
    for (final unit in name.codeUnits) {
      seed = (seed * 31 + unit) & 0x7fffffff;
    }
    return seed;
  }

  /// How many stars a name draws: one a letter, within a sky that is never
  /// empty and never crowded.
  static int starsFor(String name) =>
      (name.replaceAll(RegExp(r'\s'), '').runes.length + 8).clamp(10, 24);

  @override
  State<ProfileConstellation> createState() => _ProfileConstellationState();
}

class _ProfileConstellationState extends State<ProfileConstellation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sky = AnimationController(
    vsync: this,
    duration: ProfileConstellation.cycle,
  );

  (int, int)? _geometryKey;
  _ConstellationGeometry? _geometry;
  ModalRoute<dynamic>? _route;
  Animation<double>? _primary;
  Animation<double>? _secondary;
  bool _disableAnimations = false;

  _ConstellationGeometry _geometryFor(int seed, int stars) {
    final key = (seed, stars);
    if (_geometryKey == key && _geometry != null) return _geometry!;
    _geometryKey = key;
    return _geometry = _ConstellationGeometry.build(seed, stars);
  }

  static bool _inFlight(Animation<double>? animation) =>
      animation != null &&
      (animation.status == AnimationStatus.forward ||
          animation.status == AnimationStatus.reverse);

  void _syncSky() {
    if (!ProfileConstellation.enabled || _disableAnimations) {
      _sky
        ..stop()
        ..value = 0;
      return;
    }
    // Pause ambient constellation motion while the route is offstage or
    // sliding in or out so it does not repaint transition frames at 120 Hz.
    // Read `offstage` live on the route: ModalRoute flips it without always
    // triggering didChangeDependencies.
    if ((_route?.offstage ?? false) ||
        _inFlight(_primary) ||
        _inFlight(_secondary)) {
      _sky.stop(canceled: false);
      return;
    }
    if (!_sky.isAnimating) _sky.repeat();
  }

  void _onRouteStatus(AnimationStatus _) {
    if (mounted) _syncSky();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    final route = ModalRoute.of(context);
    _route = route;
    final nextPrimary = route?.animation;
    final nextSecondary = route?.secondaryAnimation;
    if (!identical(nextPrimary, _primary)) {
      _primary?.removeStatusListener(_onRouteStatus);
      _primary = nextPrimary;
      _primary?.addStatusListener(_onRouteStatus);
    }
    if (!identical(nextSecondary, _secondary)) {
      _secondary?.removeStatusListener(_onRouteStatus);
      _secondary = nextSecondary;
      _secondary?.addStatusListener(_onRouteStatus);
    }
    _syncSky();
  }

  @override
  void dispose() {
    _primary?.removeStatusListener(_onRouteStatus);
    _secondary?.removeStatusListener(_onRouteStatus);
    _sky.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name.trim();
    final seed = ProfileConstellation.seedOf(name);
    final stars = ProfileConstellation.starsFor(name);
    return AnimatedSwitcher(
      duration: NexMotion.of(context, NexMotion.morph),
      switchInCurve: NexMotion.curve,
      switchOutCurve: NexMotion.exitCurve,
      // Filled, not centred: a painter with no child of its own has no size,
      // and every star would be drawn at one point in the middle.
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 1.06, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: RepaintBoundary(
        key: ValueKey(name),
        child: CustomPaint(
          size: Size.infinite,
          painter: ConstellationPainter._cached(
            seed: seed,
            stars: stars,
            color: widget.color,
            sky: _sky,
            geometry: _geometryFor(seed, stars),
          ),
        ),
      ),
    );
  }
}

class _ConstellationGeometry {
  const _ConstellationGeometry({
    required this.rest,
    required this.edges,
    required this.paths,
  });

  final List<_Star> rest;
  final Set<(int, int)> edges;
  final List<List<int>> paths;

  static _ConstellationGeometry build(int seed, int stars) {
    final random = math.Random(seed);
    final rest = [
      for (var i = 0; i < stars; i++)
        () {
          // Pushed away from the middle, where the photo and the name are:
          // a star there would sit behind the words.
          var x = random.nextDouble();
          var y = random.nextDouble();
          final dx = x - 0.5;
          final dy = y - 0.45;
          final reach = math.sqrt(dx * dx + dy * dy);
          if (reach < 0.32) {
            final push = 0.32 / math.max(reach, 0.01);
            x = (0.5 + dx * push).clamp(0.04, 0.96);
            y = (0.45 + dy * push).clamp(0.04, 0.96);
          }
          return _Star(
            at: Offset(x, y),
            radius: 1.2 + random.nextDouble() * 1.8,
            drift: 2 + random.nextDouble() * 4,
            phase: random.nextDouble(),
            turns: 1 + random.nextInt(2),
          );
        }(),
    ];
    final edges = <(int, int)>{};
    final neighbours = List.generate(stars, (_) => <int>[]);
    for (var a = 0; a < stars; a++) {
      final order = List.generate(stars, (i) => i)
        ..sort(
          (x, y) => (rest[x].at - rest[a].at).distance.compareTo(
            (rest[y].at - rest[a].at).distance,
          ),
        );
      for (final b in order.skip(1).take(2)) {
        edges.add(a < b ? (a, b) : (b, a));
        neighbours[a].add(b);
        neighbours[b].add(a);
      }
    }
    final paths = [
      for (var s = 0; s < ConstellationPainter._sparks; s++)
        ConstellationPainter._walk(neighbours, (seed + s * 7) % stars, 4),
    ];
    return _ConstellationGeometry(rest: rest, edges: edges, paths: paths);
  }
}

/// Paints one sky at the moment [sky] is at.
class ConstellationPainter extends CustomPainter {
  ConstellationPainter({
    required this.seed,
    required this.stars,
    required this.color,
    required this.sky,
  }) : _geometry = null,
       super(repaint: sky);

  ConstellationPainter._cached({
    required this.seed,
    required this.stars,
    required this.color,
    required this.sky,
    required _ConstellationGeometry this._geometry,
  }) : super(repaint: sky);

  final int seed;
  final int stars;
  final Color color;
  final Animation<double> sky;
  final _ConstellationGeometry? _geometry;

  /// Sparks per turn of the sky, and how much of a turn each one takes.
  static const _sparks = 3;
  static const _sparkSpan = 0.22;

  late final _ConstellationGeometry _resolved =
      _geometry ?? _ConstellationGeometry.build(seed, stars);

  final Paint _linePaint = Paint()
    ..strokeWidth = 1
    ..strokeCap = StrokeCap.round;
  final Paint _sparkLinePaint = Paint()
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;
  final Paint _dotPaint = Paint();
  final Paint _glowPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || stars == 0) return;
    final t = sky.value;
    final geometry = _resolved;
    final rest = geometry.rest;
    final points = [
      for (final star in rest)
        Offset(star.at.dx * size.width, star.at.dy * size.height) +
            Offset.fromDirection(
              2 * math.pi * (t * star.turns + star.phase),
              star.drift,
            ),
    ];

    final longest = size.shortestSide * 0.6;
    for (final (a, b) in geometry.edges) {
      final length = (points[a] - points[b]).distance;
      final near = (1 - length / longest).clamp(0.25, 1.0);
      _linePaint.color = color.withValues(alpha: 0.26 * near);
      canvas.drawLine(points[a], points[b], _linePaint);
    }

    // The sparks: each walks four stars from a start the seed chooses, so
    // every name has its own three paths.
    final lit = List<double>.filled(stars, 0);
    for (var s = 0; s < _sparks; s++) {
      final start = s / _sparks;
      final u = (t - start) / _sparkSpan;
      if (u <= 0 || u >= 1) continue;
      final path = geometry.paths[s];
      if (path.length < 2) continue;
      final along = Curves.easeInOutSine.transform(u) * (path.length - 1);
      final leg = along.floor().clamp(0, path.length - 2);
      final within = along - leg;
      final from = points[path[leg]];
      final to = points[path[leg + 1]];
      final at = Offset.lerp(from, to, within)!;
      final fade = math.sin(u * math.pi);
      // The leg it is on brightens behind it.
      _sparkLinePaint.color = color.withValues(alpha: 0.6 * fade);
      canvas.drawLine(from, at, _sparkLinePaint);
      const sparkGlowRadius = 11.0;
      _glowPaint.shader = ui.Gradient.radial(at, sparkGlowRadius, [
        color.withValues(alpha: 0.34 * fade),
        color.withValues(alpha: 0.0),
      ]);
      canvas.drawCircle(at, sparkGlowRadius, _glowPaint);
      _dotPaint.color = color.withValues(alpha: 0.9 * fade);
      canvas.drawCircle(at, 1.8, _dotPaint);
      for (var i = 0; i <= leg; i++) {
        lit[path[i]] = math.max(lit[path[i]], fade);
      }
      lit[path[leg + 1]] = math.max(lit[path[leg + 1]], fade * within);
    }

    for (var i = 0; i < stars; i++) {
      final star = rest[i];
      final twinkle =
          0.5 + 0.5 * math.sin(2 * math.pi * (t * 3 * star.turns + star.phase));
      final glow = math.max(lit[i], 0.0);
      final alpha = ui.lerpDouble(0.34, 0.66, twinkle)! + 0.34 * glow;
      if (glow > 0.05) {
        final haloRadius = star.radius + 9;
        _glowPaint.shader = ui.Gradient.radial(points[i], haloRadius, [
          color.withValues(alpha: 0.25 * glow),
          color.withValues(alpha: 0.0),
        ]);
        canvas.drawCircle(points[i], haloRadius, _glowPaint);
      }
      _dotPaint.color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(points[i], star.radius + glow, _dotPaint);
    }
  }

  /// A path of [length] stars from [start], never going back on itself.
  static List<int> _walk(List<List<int>> neighbours, int start, int length) {
    final path = [start];
    while (path.length < length) {
      final next = neighbours[path.last].where((n) => !path.contains(n));
      if (next.isEmpty) break;
      path.add(next.first);
    }
    return path;
  }

  @override
  bool shouldRepaint(ConstellationPainter old) =>
      old.seed != seed ||
      old.stars != stars ||
      old.color != color ||
      old.sky != sky;
}

class _Star {
  const _Star({
    required this.at,
    required this.radius,
    required this.drift,
    required this.phase,
    required this.turns,
  });

  final Offset at;
  final double radius;
  final double drift;
  final double phase;
  final int turns;
}
