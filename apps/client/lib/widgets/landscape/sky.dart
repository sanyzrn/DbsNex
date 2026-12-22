part of 'landscape.dart';

extension _Sky on _Scene {
  Color get horizon => _blend(
    tone(0x44658c, 0xfff2cf, 0xffce92),
    tone(0x384a65, 0xd9e9ee, 0xc7afae),
    over,
  );
  void sky() {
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
    if (home) {
      rect(
        -45,
        -250,
        990,
        251,
        _blend(top, tone(0x101a30, 0x627e96, 0x575574), over),
      );
    }
    gradient(
      0,
      323,
      [
        _blend(top, tone(0x101a30, 0x627e96, 0x575574), over),
        _blend(mid, tone(0x2b3851, 0xaec5cf, 0x9b929e), over),
        horizon,
        _blend(horizon, _c(0xffb681), gold),
      ],
      stops: [0, .47, .76, 1],
    );
    final night = (1 - day) * (1 - over) * (1 - gold);
    if (night > .01) {
      galaxy(night);
      final r = Random(256);
      for (int i = 0; i < 232; i++) {
        final x = r.nextDouble() * 900, y = r.nextDouble() * 246;
        final power =
            (.48 + .3 * sin(t * (.7 + i % 3 * .27) + i)) *
            (1 - y / 340) *
            night;
        final radius = .34 + r.nextDouble() * .95;
        disc(x, y, radius, _fade(_c(0xf1f5ff), power));
        if (i % 23 == 0) {
          glow(x, y, 9, _fade(_c(0x9dc3ff), power * .53));
          line(x - 3, y, x + 3, y, .72, _fade(Colors.white, power));
          line(x, y - 4, x, y + 4, .67, _fade(Colors.white, power));
        }
      }
      final u = (t + 9) % 19;
      if (u < 1.45) {
        final x = 590 - u * 147, y = 24 + u * 76;
        c.drawLine(
          Offset(x, y),
          Offset(x + 98, y - 50),
          ink(Colors.white)
            ..strokeWidth = 1.65
            ..shader = ui.Gradient.linear(
              Offset(x, y),
              Offset(x + 98, y - 50),
              [
                _fade(Colors.white, sin(u * pi / 1.45) * night),
                Colors.transparent,
              ],
            ),
        );
      }
    }
    if (day < 1) {
      final a = (f.hour % 24 + 12) % 24 - 12,
          mx = home ? 165 - a * 15 : 526 - a * 48,
          my = 74 + a * a * 3;
      final strength = (1 - day) * (1 - over * .91) * (1 - _ease(gold * 1.55));
      glow(mx, my, 139, _fade(_c(0xabcfff), .28 * strength));
      glow(mx, my, 59, _fade(_c(0xfafeff), .31 * strength));
      disc(mx, my, 23, _fade(_c(0xfff5da), strength));
      for (final b in [
        (11.0, 6.0, 4.0),
        (-9.0, -13.0, 3.0),
        (-13.0, -5.0, 6.0),
        (6.0, 9.0, 2.0),
      ]) {
        disc(mx + b.$1, my + b.$2, b.$3, _fade(_c(0xb5bbd9), .19 * strength));
      }
    }
    highLight();
    if (day + gold > .02) {
      final power = _unit(brightness + gold * .4) * (1 - .98 * over);
      glow(sunX, sunY, 322, _fade(_c(0xffab5c), power * .59 * gold));
      glow(sunX, sunY, 181, _fade(_c(0xffe190), power * .77));
      glow(sunX, sunY, 92, _fade(_c(0xffef9e), power * .68));
      glow(sunX, sunY, 49, _fade(_c(0xfffef2), power * .92));
      disc(
        sunX,
        sunY,
        21 + gold * 10,
        _fade(_c(0xfffdec), _unit(power + gold * .4)),
      );
    }
    if (f.rainbow > .005) {
      for (int i = 0; i < 6; i++) {
        c.drawArc(
          Rect.fromCircle(center: const Offset(584, 331), radius: 230 - i * 4),
          pi,
          pi,
          false,
          ink(
              _fade(
                _c(
                  [
                    0xff7555,
                    0xffac55,
                    0xffeb77,
                    0x62dd99,
                    0x7aa0ff,
                    0xa194ff,
                  ][i],
                ),
                day * f.rainbow * .31,
              ),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.2,
        );
      }
    }
  }

  void clouds(bool near) {
    final r = Random(near ? 772 : 44);
    final cotton = tone(0x6580aa, 0xfffdf1, 0xffdfad);
    final shadow = tone(0x162444, 0x9bb7ce, 0xbe7583);
    final mass = _unit(over * 1.3 + f.weather[1] * .74 + blow * .3);
    for (int i = 0; i < (near ? 6 : 18); i++) {
      final speed = (near ? 4 : 1.7) + r.nextDouble() * 2;
      final x = (r.nextDouble() * 1630 + d * speed) % 1630 - 360;
      final y = near ? 172 + r.nextDouble() * 91 : 10 + r.nextDouble() * 188;
      final w = 93 + r.nextDouble() * 172;
      final h =
          (near ? 3 : 5) +
          r.nextDouble() * 13 +
          mass * (near ? 8 : 25 + i % 4 * 7);
      final opacity =
          (near ? .19 : .62) * (i % 3 == 0 ? .55 + mass * .45 : mass * mass);
      if (opacity < .005) continue;
      c.save();
      c.translate(x, y + (near ? 0 : 14 * sin(i * 3.75)));
      c.scale(w / 140, h / 24);
      final path = land.air.clouds[i % land.air.clouds.length];
      final rim = _blend(cotton, _c(0xffad59), gold * .54);
      c.save();
      c.translate(0, -1.6);
      c.drawPath(
        path,
        ink(_fade(rim, opacity * (.43 + gold * .4) * (1 - over * .76))),
      );
      c.restore();
      gradient(
        -27,
        4,
        [
          _fade(_blend(cotton, shadow, over * .8), opacity),
          _fade(_blend(shadow, _c(0x273a54), over * .52), opacity * .94),
          _fade(rim, opacity),
        ],
        path: path,
        stops: [0, .79, 1],
      );
      ellipse(32, 6, 88, 1.6, _fade(cotton, opacity * .74));
      ellipse(-64, 10, 61, .85, _fade(cotton, opacity * .63));
      c.restore();
    }
  }

  static const bounds = Rect.fromLTWH(-128, 49, 894, 303.96);
  // Sampled from the outline of mask zero, in the same scene coordinates.
  static final _outline = Path()
    ..moveTo(-128, 314)
    ..lineTo(-44, 268)
    ..lineTo(40, 229)
    ..lineTo(96, 191)
    ..lineTo(151, 163)
    ..lineTo(179, 138)
    ..lineTo(263, 102)
    ..lineTo(291, 85)
    ..lineTo(319, 65)
    ..lineTo(347, 85)
    ..lineTo(403, 113)
    ..lineTo(459, 138)
    ..lineTo(487, 162)
    ..lineTo(515, 178)
    ..lineTo(598, 211)
    ..lineTo(626, 229)
    ..lineTo(682, 251)
    ..lineTo(766, 300)
    ..lineTo(766, 353)
    ..lineTo(-128, 353)
    ..close();

  void peak(ui.Image? relief) {
    final ready = f.plates.length == 6;
    if (home && (!ready || f.reliefOpacity < 1)) {
      gradient(65, 305, [
        tone(0x506295, 0xb7d2ea, 0xe8c5b8),
        tone(0x101c41, 0x405e79, 0x473553),
      ], path: _outline);
    }
    if (!ready) return;
    if (relief == null) {
      rockFace();
    } else {
      c.drawImageRect(
        relief,
        Rect.fromLTWH(0, 0, relief.width.toDouble(), relief.height.toDouble()),
        bounds,
        ink(_fade(Colors.white, _ease(f.reliefOpacity)))
          ..filterQuality = FilterQuality.low,
      );
    }
    final mist = tone(0x486689, 0xb8d8dc, 0xf0a297);
    gradient(
      78,
      322,
      [_fade(mist, 0), _fade(mist, .11 + fog * .32), _fade(mist, .95)],
      stops: [0, .5, 1],
    );
    glow(sunX, sunY, 165, _fade(_c(0xffbd70), gold * .51));
  }

  void rockFace() {
    const dst = bounds;
    void layer(int i, Color color) {
      final image = f.plates[i];
      c.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        dst,
        ink(Colors.white)
          ..filterQuality = FilterQuality.low
          ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
      );
    }

    void lighting(Color color, double opacity) {
      if (side > .001) layer(1, _fade(color, opacity * side));
      if (side < .999) layer(2, _fade(color, opacity * (1 - side)));
    }

    final rock = tone(0x101c41, 0x243b59, 0x332448);

    final cold = tone(0x638dcb, 0x96bee0, 0x93799f);
    final sunlit = tone(0xc0e2ff, 0xfffef9, 0xffe6a3);
    layer(0, rock);
    lighting(tone(0x486598, 0x9ca9b1, 0xf47645), .82);
    // Straight-alpha mask for the shifting snow line. The relief's two side
    // plates shade both the rock and the snow as the sun crosses the summit.
    layer(5, cold);
    layer(3, _fade(cold, 1 - summer * .93));
    if (frost > .001) layer(4, _fade(cold, frost));
    for (final i in [1, 2]) {
      final opacity = (i == 1 ? side : 1 - side);
      if (opacity < .001) continue;
      c.saveLayer(
        dst,
        Paint()..color = _fade(Colors.white, opacity * (1 - over * .4)),
      );
      layer(5, sunlit);
      layer(3, _fade(sunlit, 1 - summer * .93));
      if (frost > .001) layer(4, _fade(sunlit, frost));
      final image = f.plates[i];
      c.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        dst,
        ink(Colors.white)..blendMode = BlendMode.dstIn,
      );
      p.blendMode = BlendMode.srcOver;
      c.restore();
    }
  }
}
