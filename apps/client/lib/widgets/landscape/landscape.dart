import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'tilt.dart';

part 'sky.dart';
part 'light.dart';
part 'birch.dart';
part 'valley.dart';
part 'water.dart';
part 'wildlife.dart';

enum Season { spring, summer, autumn, winter }

enum Weather { clear, scattered, cloudy, rain, snow, windy, fog, storm }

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
    this.motionScale = 1,
  });
  final double hour, wind, parallax, motionScale;
  final Season season;
  final Weather weather;
  final bool running;
  @override
  State<Damavand> createState() => _DamavandState();
}

Future<List<ui.Image>> loadRelief() async {
  final plates = <ui.Image>[];
  try {
    for (int i = 0; i < 6; i++) {
      final data = await rootBundle.load('assets/damavand/$i.png');
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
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

class _DamavandState extends State<Damavand>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final frame = LandscapeFrame(
    widget.hour,
    widget.season,
    widget.weather,
    wind: widget.wind,
  );
  late final paints = LandscapePainter(frame, repaint: frame);
  late final Ticker ticker = createTicker(tick);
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
    load();
  }

  Future<void> load() async {
    final plates = await loadRelief();
    if (!mounted) {
      for (final p in plates) {
        p.dispose();
      }
      return;
    }
    frame.replacePlates(plates);
  }

  @override
  void didUpdateWidget(Damavand old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduce = MediaQuery.disableAnimationsOf(context);
    visible = TickerMode.valuesOf(context).enabled;
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    sync();
  }

  void sync() {
    final play =
        active &&
        visible &&
        widget.running &&
        !reduce &&
        widget.motionScale > 0;
    if (!play) {
      stopTilt();
      if (ticker.isActive) ticker.stop();
      last = null;
      frame.update(
        0,
        widget.hour,
        widget.season,
        widget.weather,
        widget.wind,
        reduce ? 0 : widget.parallax,
        snap: true,
      );
    } else if (!ticker.isActive) {
      samples = landscapeSamples.listen(
        tilt.sample,
        onError: (Object _) => tilt.reset(),
      );
      ticker.start();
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
    ticker.dispose();
    frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: paints,
      willChange: true,
      child: const SizedBox.expand(),
    ),
  );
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
  double wetMemory = 0;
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
    hour =
        (hour +
            ((target - hour + 12) % 24 - 12) * (snap ? 1 : 1 - exp(-dt * 11))) %
        24;
    wind = _mix(wind, _unit(breeze), f);
    final response = snap ? 1.0 : 1 - exp(-(motionDelta ?? dt) * 9);
    pan = _mix(pan, offset.clamp(-1.0, 1.0), response);
    pitch = _mix(pitch, vertical.clamp(-1.0, 1.0), response);
    seconds += dt;
    travel += dt * (.45 + wind * 1.9 + weather[5] * 1.7 + weather[7] * 1.5);
    final rain = weather[3] + weather[7];
    wetMemory = snap ? rain : max(rain, wetMemory - dt * .063);
    rainbow = _unit((wetMemory - rain) * (weather[0] + weather[1]));
    notifyListeners();
  }
}

class LandscapePainter extends CustomPainter {
  LandscapePainter(this.frame, {super.repaint});
  final LandscapeFrame frame;
  final _land = _Terrain();
  @override
  bool shouldRepaint(LandscapePainter old) => old.frame != frame;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 900, size.height / 500);
    final scene = _Scene(canvas, frame, _land);
    scene.draw();
    canvas.restore();
  }
}

class _Scene {
  _Scene(this.c, this.f, this.land);
  final Canvas c;
  final LandscapeFrame f;
  final _Terrain land;
  late final t = f.seconds, d = f.travel;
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
  late final sunX = 380 + 292 * sin((hour - 12) * pi / 12) * -1;
  late final sunY = 159 - 110 * cos((hour - 12) * pi / 12);
  late final brightness = _unit(day + gold * .42);
  late final light = _unit(brightness * (1 - over * .57));
  final p = Paint()..isAntiAlias = true;
  Paint ink(Color x) {
    p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = x
      ..colorFilter = null;
    return p;
  }

  void rect(double x, double y, double w, double h, Color color) =>
      c.drawRect(Rect.fromLTWH(x, y, w, h), ink(color));
  void disc(double x, double y, double r, Color color) =>
      c.drawCircle(Offset(x, y), r, ink(color));
  void ellipse(double x, double y, double rx, double ry, Color color) =>
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
        ink(color),
      );
  void line(double x, double y, double x1, double y1, double w, Color color) =>
      c.drawLine(
        Offset(x, y),
        Offset(x1, y1),
        ink(color)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w,
      );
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

  Color tone(int night, int noon, int sunset, {double warmth = 1}) =>
      _blend(_blend(_c(night), _c(noon), light), _c(sunset), gold * warmth);
  void depth(double amount) =>
      c.translate(f.pan * amount, f.pitch * amount * .42);

  void draw() {
    sky();
    c.save();
    depth(1.5);
    clouds(false);
    depth(1.5);
    peak();
    c.restore();
    c.save();
    depth(5);
    clouds(true);
    depth(3);
    birds();
    c.restore();
    valley();
    atmosphere();
  }
}
