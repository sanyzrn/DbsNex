import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show PaintingContextCallback;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/widgets/nex_note_depth.dart' show NexDepthEdgeBlur;

import '../../platform/landscape_options.dart' show Season, Weather;
import 'tilt.dart';

export '../../platform/landscape_options.dart' show Season, Weather;

part 'edges.dart';
part 'sky.dart';
part 'light.dart';
part 'birch.dart';
part 'valley.dart';
part 'water.dart';
part 'wildlife.dart';

// The depth transition exposes <2% on either side. Keep a little real
// offscreen terrain for those gutters and the cached blur's filter footprint.
const homeLandscapeBleed = .04;

double _unit(num v) => v.clamp(0.0, 1.0).toDouble();
double _ease(num v) {
  final u = _unit(v);
  return u * u * (3 - 2 * u);
}

double _mix(double a, double b, double f) => a + (b - a) * f;
Color _c(int c) => Color(0xff000000 | c);
Color _blend(Color a, Color b, double t) => Color.lerp(a, b, _unit(t))!;
Color _fade(Color a, double t) => a.withValues(alpha: _unit(t) * a.a);

/// Local civil hour (decimal, wraps at midnight). Weather and season values
/// are separate from the data source. Changing them blends the layers in place.
class Damavand extends StatefulWidget {
  const Damavand({
    super.key,
    required this.hour,
    required this.season,
    required this.weather,
    this.wind = .24,
    this.parallax = 0,
    this.running = true,
    this.holdFrame = false,
    this.edges,
    this.motionScale = 1,
    this.home = false,
  });
  static const homeInterval = Duration(
    microseconds: Duration.microsecondsPerSecond ~/ 30,
  );
  final double hour, wind, parallax, motionScale;
  final Season season;
  final Weather weather;
  final bool running;

  /// Keep the visible Home scene at its current pose under a route. The
  /// clock can already be current while its covering route is animating out.
  final bool holdFrame;
  final LandscapeEdges? edges;
  final bool home;
  @override
  State<Damavand> createState() => _DamavandState();
}

Future<List<ui.Image>> loadRelief({int? width}) async {
  final plates = <ui.Image>[];
  try {
    for (int i = 0; i < 6; i++) {
      final data = await rootBundle.load('assets/damavand/$i.png');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetWidth: width,
      );
      try {
        plates.add((await codec.getNextFrame()).image);
      } finally {
        codec.dispose();
      }
    }
    return plates;
  } catch (_) {
    for (final image in plates) {
      image.dispose();
    }
    rethrow;
  }
}

// Home and its settings preview use identical relief assets. Each frame
// owns its handles independently, while clones share the decoded pixels.
// Hold the originals only for the lifetime of the mounted scenes.
class _HomeRelief {
  static _HomeRelief? _current;
  final _images = loadRelief(width: 1024);
  int _users = 0;

  static _HomeRelief acquire() {
    final shared = _current ??= _HomeRelief();
    shared._users++;
    return shared;
  }

  Future<List<ui.Image>> clone() async {
    try {
      return [for (final image in await _images) image.clone()];
    } catch (_) {
      if (identical(this, _current)) _current = null;
      rethrow;
    }
  }

  Future<void> release() async {
    if (--_users != 0) return;
    if (identical(this, _current)) _current = null;
    final List<ui.Image> images;
    try {
      images = await _images;
    } catch (_) {
      // The decoder released partial results and the caller logged it.
      return;
    }
    for (final image in images) {
      image.dispose();
    }
  }
}

class _DamavandState extends State<Damavand>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final frame = LandscapeFrame(
    widget.hour,
    widget.season,
    widget.weather,
    wind: widget.wind,
  );
  late final paints = LandscapePainter(
    frame,
    repaint: frame,
    home: widget.home,
    extended: widget.edges != null,
  );
  Timer? ambient;
  Ticker? ticker;
  final _still = SnapshotController();
  final _native = _NativeScenePainter();
  bool _lowMemory = false;

  // New relief arriving or a clock/configuration change invalidates a
  // frozen frame. Live motion never creates a new snapshot on each tick.
  void _changed() {
    if (!_still.allowSnapshotting) return;
    if (widget.holdFrame) {
      _still.clear();
    } else {
      _still.allowSnapshotting = false;
    }
  }

  @override
  void didHaveMemoryPressure() {
    widget.edges?._clear();
    paints.release();
    _lowMemory = true;
    _still.allowSnapshotting = false;
  }

  Duration? last;
  final tilt = LandscapeTilt();
  StreamSubscription<dynamic>? samples;
  Offset pose = Offset.zero;

  void stopTilt() {
    unawaited(samples?.cancel());
    samples = null;
    tilt.reset();
    pose = Offset.zero;
  }

  bool active =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool reduce = false, visible = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    frame.addListener(_changed);
    load();
  }

  _HomeRelief? _relief;

  Future<void> load() async {
    final home = widget.home;
    final List<ui.Image> plates;
    try {
      if (home) _relief = _HomeRelief.acquire();
      plates = await (_relief?.clone() ?? loadRelief());
    } catch (error) {
      // A damaged plate must not prevent the rest of Home from rendering.
      if (!home) rethrow;
      debugPrint('Damavand relief unavailable: $error');
      return;
    }
    if (!mounted) {
      for (final p in plates) {
        p.dispose();
      }
      return;
    }
    if (widget.home && !reduce && ambient != null) frame.reliefOpacity = 0;
    frame.replacePlates(plates);
  }

  @override
  void didUpdateWidget(Damavand old) {
    super.didUpdateWidget(old);
    if (old.edges != widget.edges) old.edges?._clear();
    sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.home) {
      final inset = MediaQuery.paddingOf(context).top;
      if (paints._topInset != inset) {
        paints._topInset = inset;
        frame._insetChanged();
      }
    }
    visible = TickerMode.valuesOf(context).enabled;
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    sync();
  }

  void sync() {
    if (!widget.holdFrame) _lowMemory = false;
    if (widget.home && widget.holdFrame && active && !_lowMemory) {
      _still.allowSnapshotting = true;
    }
    final exposed = active && visible && widget.running;
    final play = exposed && !reduce && widget.motionScale > 0;
    final sameLight =
        frame.hour == widget.hour &&
        frame.seasons[widget.season.index] == 1 &&
        frame.weather[widget.weather.index] == 1 &&
        frame.wind == widget.wind;
    // Apply the same light as the toolbar in this frame. Interpolating a
    // dragged clock would bake a new relief for every intermediate minute.
    if (widget.home && play && !sameLight) {
      frame.update(
        0,
        widget.hour,
        widget.season,
        widget.weather,
        widget.wind,
        frame.pan,
        vertical: frame.pitch,
        snap: true,
      );
    }
    if (!play || widget.holdFrame) {
      stopTilt();
      ambient?.cancel();
      ambient = null;
      if (ticker?.isActive == true) ticker!.stop();
      last = null;
      // Freeze the current pose behind a sheet. On return let the tilt
      // settle from there, avoiding a sudden jump to the centre.
      if (widget.home) {
        if (!exposed || (play && widget.holdFrame)) return;
        // A still scene does not need another full paint just because an
        // ancestor rebuilt or TickerMode changed.
        if (sameLight &&
            frame.pan == (reduce ? 0 : widget.parallax) &&
            frame.pitch == 0 &&
            frame.reliefOpacity == 1) {
          if (!widget.holdFrame) _still.allowSnapshotting = false;
          return;
        }
      }
      frame.update(
        0,
        widget.hour,
        widget.season,
        widget.weather,
        widget.wind,
        reduce ? 0 : widget.parallax,
        snap: true,
      );
    } else if (ticker?.isActive != true && ambient == null) {
      samples = landscapeSamples.listen(
        tilt.sample,
        onError: (Object _) => tilt.reset(),
      );
      if (widget.home) {
        // Home paints only the scene, at most 30 times a second even on a
        // 120 Hz device. Use elapsed ticks so a busy frame never queues work.
        last = Duration.zero;
        ambient = Timer.periodic(
          Damavand.homeInterval,
          (timer) => tick(Damavand.homeInterval * timer.tick),
        );
      } else {
        (ticker ??= createTicker(tick)).start();
      }
    }
  }

  void tick(Duration d) {
    final delta = last == null ? 0.0 : (d - last!).inMicroseconds / 1e6;
    last = d;
    // Keep the response independent of the ambient animation speed.
    final elapsed = min(.07, delta);
    pose = Offset.lerp(pose, tilt.target, 1 - exp(-elapsed * 13))!;
    frame.update(
      elapsed * widget.motionScale,
      widget.hour,
      widget.season,
      widget.weather,
      widget.wind,
      widget.parallax + pose.dx * .76,
      vertical: pose.dy,
      motionDelta: elapsed,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stopTilt();
    ambient?.cancel();
    ticker?.dispose();
    frame.removeListener(_changed);
    widget.edges?._clear();
    _still.dispose();
    _native.dispose();
    paints.release();
    frame.dispose();
    unawaited(_relief?.release());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _native.edges = widget.edges;
    final scene = CustomPaint(
      painter: paints,
      willChange:
          !widget.holdFrame &&
          widget.running &&
          !reduce &&
          widget.motionScale > 0,
      child: const SizedBox.expand(),
    );
    // Cache only the scene, before the live parallax transform, clip,
    // scrim and depth filter. SnapshotWidget keeps native pixel density
    // and recreates the texture on size or pixel-ratio changes.
    return RepaintBoundary(
      child: widget.home
          ? SnapshotWidget(
              controller: _still,
              painter: _native,
              autoresize: true,
              // Reuse the last recorded picture when taking the snapshot.
              // Only the outer boundary switches to the texture.
              child: RepaintBoundary(child: scene),
            )
          : scene,
    );
  }
}

/// The scene already clips itself at the fractional bottom edge. Draw
/// the whole native texture at 1:1, so that last row isn't clipped twice.
class _NativeScenePainter extends SnapshotPainter {
  LandscapeEdges? edges;
  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback paintChild,
  ) {
    // The frozen picture survives a route pop until the first live tick.
    // Reopening before that tick reuses it without calling paintSnapshot.
    edges?._clear();
    paintChild(context, offset);
  }

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    edges?._hold(image, pixelRatio, size.width);
    context.canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..scale(1 / pixelRatio)
      ..drawImage(
        image,
        Offset.zero,
        // Drawn at 1:1 native pixel density; bilinear filtering avoids
        // generating a full GPU mipmap pyramid on the first held frame.
        Paint()..filterQuality = FilterQuality.low,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(covariant _NativeScenePainter oldPainter) => false;
}

/// Also used for deterministic, offline rendering of preview frames.
class LandscapeFrame extends ChangeNotifier {
  LandscapeFrame(this.hour, Season s, Weather w, {this.wind = .24}) {
    seasons[s.index] = 1;
    weather[w.index] = 1;
  }
  List<ui.Image> plates = [];
  double hour, wind, seconds = 0, travel = 0, pan = 0, pitch = 0, rainbow = 0;
  final seasons = List<double>.filled(4, 0),
      weather = List<double>.filled(Weather.values.length, 0);
  double reliefOpacity = 1;
  double wetMemory = 0;
  void _insetChanged() => notifyListeners();

  void replacePlates(List<ui.Image> images) {
    for (final p in plates) {
      p.dispose();
    }
    plates = images;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final p in plates) {
      p.dispose();
    }
    super.dispose();
  }

  void update(
    double dt,
    double target,
    Season s,
    Weather w,
    double breeze,
    double offset, {
    bool snap = false,
    double vertical = 0,
    double? motionDelta,
  }) {
    final f = snap ? 1.0 : 1 - exp(-dt * 2.4);
    void adjust(List<double> a, int to) {
      for (int i = 0; i < a.length; i++) {
        a[i] = _mix(a[i], i == to ? 1 : 0, f);
        if (a[i] < .0001) a[i] = 0;
      }
    }

    adjust(seasons, s.index);
    adjust(weather, w.index);
    hour = snap
        ? target
        : (hour + ((target - hour + 12) % 24 - 12) * (1 - exp(-dt * 11))) % 24;
    wind = _mix(wind, _unit(breeze), f);
    final response = snap ? 1.0 : 1 - exp(-(motionDelta ?? dt) * 9);
    pan = _mix(pan, offset.clamp(-1.0, 1.0), response);
    pitch = _mix(pitch, vertical.clamp(-1.0, 1.0), response);
    reliefOpacity = snap ? 1 : min(1, reliefOpacity + dt / .42);
    seconds += dt;
    travel += dt * (.45 + wind * 1.9 + weather[5] * 1.7 + weather[7] * 1.5);
    final rain = weather[3] + weather[7];
    wetMemory = snap ? rain : max(rain, wetMemory - dt * .063);
    rainbow = _unit((wetMemory - rain) * (weather[0] + weather[1]));
    notifyListeners();
  }
}

class LandscapePainter extends CustomPainter {
  LandscapePainter(
    this.frame, {
    super.repaint,
    this.home = false,
    this.extended = false,
  });
  final bool home, extended;
  final LandscapeFrame frame;
  final _land = _Terrain();
  double _topInset = 0;
  // Only tilt changes the mountain's position. Its six masks and lighting
  // are identical between clock updates, so retain one composited texture.
  ui.Image? _peak;
  (int, int, int)? _lighting;
  List<ui.Image>? _plates;
  void release() {
    _peak?.dispose();
    _peak = null;
    _plates = null;
  }

  ui.Image? _relief() {
    if (!home || frame.plates.isEmpty) return null;
    final lighting = (
      (frame.hour * 60).round(),
      frame.seasons.indexWhere((weight) => weight > .95),
      frame.weather.indexWhere((weight) => weight > .95),
    );
    if (_lighting != lighting || !identical(frame.plates, _plates)) {
      release();
      final recorder = ui.PictureRecorder();
      const bounds = _Sky.bounds;
      final canvas = Canvas(recorder)
        ..scale(1024 / bounds.width, 348 / bounds.height)
        ..translate(-bounds.left, -bounds.top);
      _Scene(canvas, frame, _land, true).rockFace();
      final picture = recorder.endRecording();
      try {
        _peak = picture.toImageSync(1024, 348);
      } finally {
        picture.dispose();
      }
      _plates = frame.plates;
      _lighting = lighting;
    }
    return _peak;
  }

  @override
  bool shouldRepaint(LandscapePainter old) => old.frame != frame;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (home) {
      // Extend the sky through the system inset, keeping the sun and peak
      // below the toolbar without clipping light or stars at the status bar.
      final height = max(1.0, size.height - _topInset);
      final bleed = extended
          ? size.width * homeLandscapeBleed / (1 + 2 * homeLandscapeBleed)
          : 0.0;
      final width = size.width - 2 * bleed;
      final scale = max(width / 900, height / 600);
      final vertical = min(scale, height / 500);
      canvas.translate(
        bleed + (width - 900 * scale) * .5,
        _topInset + height * .29 - 60 * vertical,
      );
      canvas.scale(scale, vertical);
    } else {
      canvas.scale(size.width / 900, size.height / 500);
    }
    final scene = _Scene(canvas, frame, _land, home);
    scene.draw(_relief());
    canvas.restore();
  }
}

/// Sample the same stop colours as the painter, without raster readback or
/// creating a terrain. The toolbar faces the zenith, the greeting faces the
/// lighter band of sky above the foothills.
({Color zenith, Color greeting, Color date}) homeLandscapeLight(
  double hour,
  Season season,
  Weather weather,
) {
  final frame = LandscapeFrame(hour, season, weather);
  final sky = _Sunlight(frame, true).skyColors;
  frame.dispose();
  return (
    zenith: sky.first,
    greeting: _blend(sky[0], sky[1], .75),
    date: _blend(sky[1], sky[2], .32),
  );
}

class _Sunlight {
  _Sunlight(this.f, this.home);
  final LandscapeFrame f;
  final bool home;
  late final spring = f.seasons[0],
      summer = f.seasons[1],
      fall = f.seasons[2],
      winter = f.seasons[3];
  late final rain = f.weather[3] + f.weather[7],
      snow = f.weather[4],
      fog = f.weather[6],
      storm = f.weather[7],
      blow = f.weather[5];
  late final over = _unit(
    f.weather[1] * .1 +
        f.weather[2] * .66 +
        rain * .82 +
        snow * .58 +
        fog * .57 +
        storm * .18,
  );
  late final frost = _unit(winter + snow * .76);
  late final hour =
      12 +
      (f.hour - 12) * (1 - (summer - winter) * .18 - (spring - fall) * .045);
  late final day = _ease((7.2 - (hour - 12).abs()) / 2.3);
  late final gold =
      exp(-pow(((hour - 12).abs() - 5.98) / 1.16, 2)) * (1 - over * .93);
  late final side = _ease((hour - 10) / 4);
  // On Home the right side of the canvas is reserved for the greeting.
  // The entire scene mirrors for left-to-right languages.
  late final sunX =
      (home ? 284 : 380) - (home ? 170 : 292) * sin((hour - 12) * pi / 12);
  late final moonX =
      (home ? 165 : 526) - ((f.hour + 12) % 24 - 12) * (home ? 15 : 48);
  late final sunY = 159 - 110 * cos((hour - 12) * pi / 12);
  late final brightness = _unit(day + gold * .42);
  late final light = _unit(brightness * (1 - over * .57));
  Color tone(int night, int noon, int sunset, {double warmth = 1}) =>
      _blend(_blend(_c(night), _c(noon), light), _c(sunset), gold * warmth);
  Color get horizon => _blend(
    tone(0x44658c, 0xfff2cf, 0xffce92),
    tone(0x384a65, 0xd9e9ee, 0xc7afae),
    over,
  );
  List<Color> get skyColors {
    final morning = _blend(_c(0x428db5), _c(0x352654), side);
    final top = _blend(
      _blend(_c(0x030824), _blend(_c(0x1265a0), _c(0x5285a9), winter), day),
      morning,
      gold,
    );
    final mid = _blend(
      _blend(_c(0x203974), _c(0x77c8e3), day),
      _blend(_c(0xffb3a5), _c(0xff6968), side),
      gold,
    );
    return [
      _blend(top, tone(0x101a30, 0x627e96, 0x575574), over),
      _blend(mid, tone(0x2b3851, 0xaec5cf, 0x9b929e), over),
      horizon,
      _blend(horizon, _c(0xffb681), gold),
    ];
  }
}

class _Scene extends _Sunlight {
  _Scene(this.c, super.f, this.land, super.home);
  final Canvas c;
  final _Terrain land;
  late final t = f.seconds, d = f.travel;
  final p = Paint()..isAntiAlias = true;
  Paint ink(Color x) {
    p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = x
      ..colorFilter = null;
    return p;
  }

  void rect(double x, double y, double w, double h, Color color) {
    if (color.a <= 0.001) return;
    c.drawRect(Rect.fromLTWH(x, y, w, h), ink(color));
  }

  void disc(double x, double y, double r, Color color) {
    if (color.a <= 0.001) return;
    c.drawCircle(Offset(x, y), r, ink(color));
  }

  void ellipse(double x, double y, double rx, double ry, Color color) {
    if (color.a <= 0.001) return;
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
      ink(color),
    );
  }

  void line(double x, double y, double x1, double y1, double w, Color color) {
    if (color.a <= 0.001) return;
    c.drawLine(
      Offset(x, y),
      Offset(x1, y1),
      ink(color)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w,
    );
  }

  void gradient(
    double a,
    double b,
    List<Color> cols, {
    Path? path,
    List<double>? stops,
  }) {
    final paint = ink(Colors.white)
      ..shader = ui.Gradient.linear(
        Offset(0, a),
        Offset(0, b),
        cols,
        stops ?? List.generate(cols.length, (i) => i / (cols.length - 1)),
      );
    if (path != null) {
      c.drawPath(path, paint);
    } else {
      c.drawRect(Rect.fromLTRB(-45, a, 945, b), paint);
    }
  }

  void glow(double x, double y, double radius, Color color) {
    if (color.a <= 0.001) return;
    c.drawCircle(
      Offset(x, y),
      radius,
      ink(Colors.white)
        ..shader = ui.Gradient.radial(
          Offset(x, y),
          radius,
          [color, _fade(color, .36), _fade(color, 0)],
          [0, .47, 1],
        ),
    );
  }

  void poly(List<double> v, Color col) {
    final path = Path()..moveTo(v[0], v[1]);
    for (int i = 2; i < v.length; i += 2) {
      path.lineTo(v[i], v[i + 1]);
    }
    c.drawPath(path..close(), ink(col));
  }

  void depth(double amount) =>
      c.translate(f.pan * amount, f.pitch * amount * .42);

  void draw(ui.Image? relief) {
    sky();
    c.save();
    depth(1.5);
    clouds(false);
    depth(1.5);
    peak(relief);
    c.restore();
    c.save();
    depth(5);
    clouds(true);
    depth(3);
    birds();
    c.restore();
    valley();
    if (!home || rain + snow + blow > .001) atmosphere();
  }
}
