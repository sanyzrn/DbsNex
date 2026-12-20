part of 'landscape.dart';

extension _Sky on _Scene {
  Color get horizon => _blend(
    tone(0x44658c, 0xfff2cf, 0xffce92),
    tone(0x384a65, 0xd9e9ee, 0xc7afae),
    over,
  );
  void sky() {
    final morning = _blend(_c(0x629dbe), _c(0x484974), side);
    final top = _blend(
      _blend(_c(0x09122f), _blend(_c(0x257dae), _c(0x5285a9), winter), day),
      morning,
      gold,
    );
    final mid = _blend(
      _blend(_c(0x223963), _c(0x87cee2), day),
      _blend(_c(0xffada1), _c(0xff7769), side),
      gold,
    );
    gradient(
      0,
      323,
      [
        _blend(top, tone(0x101a30, 0x627e96, 0x575574), over),
        _blend(mid, tone(0x2b3851, 0xaec5cf, 0x9b929e), over),
        horizon,
        _blend(horizon, _c(0xffb681), gold),
      ],
      stops: [0, .52, .8, 1],
    );
    final night = (1 - day) * (1 - over) * (1 - gold);
    if (night > .01) {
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
          mx = 526 - a * 48,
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
    if (day + gold > .02) {
      final power = _unit(brightness + gold * .4) * (1 - .98 * over);
      glow(sunX, sunY, 322, _fade(_c(0xffab5c), power * .59 * gold));
      glow(sunX, sunY, 181, _fade(_c(0xffe190), power * .77));
      glow(sunX, sunY, 92, _fade(_c(0xffef9e), power * .68));
      glow(sunX, sunY, 49, _fade(_c(0xfffef2), power * .92));
      disc(sunX, sunY, 21 + gold * 10, _fade(_c(0xfffdec), power));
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
      final opacity = (near ? .23 : .41) * (i % 3 == 0 ? 1 : mass * mass);
      c.save();
      c.translate(x, y);
      c.scale(w / 140, h / 24);
      // Backlit ribbons of vapour, with horizontal shearing at the trailing edge.
      final path = Path()
        ..moveTo(-148, 0)
        ..quadraticBezierTo(-130, -4, -85, -5)
        ..quadraticBezierTo(-66, -16, -33, -12)
        ..cubicTo(-20, -30, 7, -32, 22, -17)
        ..quadraticBezierTo(44, -22, 57, -10)
        ..cubicTo(79, -12, 84, -4, 108, -4)
        ..lineTo(143, 0)
        ..quadraticBezierTo(3, 6, -148, 0)
        ..close();
      gradient(
        -27,
        4,
        [
          _fade(_blend(cotton, shadow, over * .8), opacity),
          _fade(_blend(shadow, _c(0x273a54), over * .52), opacity * .94),
          _fade(cotton, opacity),
        ],
        path: path,
        stops: [0, .75, 1],
      );
      ellipse(32, 6, 88, 1.6, _fade(cotton, opacity * .74));
      ellipse(-64, 10, 61, .85, _fade(cotton, opacity * .63));
      c.restore();
    }
  }

  void peak() {
    if (f.plates.length != 6) return;
    const dst = Rect.fromLTWH(-84, 82, 800, 272);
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

    final rock = tone(0x162445, 0x364c68, 0x3c3455);
    final mist = tone(0x486689, 0xb8d8dc, 0xf0a297);
    final cold = tone(0x6685ad, 0xb1d2e4, 0xada1c5);
    final sunlit = tone(0xb5d2ea, 0xfffcf2, 0xffdb93);
    layer(0, rock);
    lighting(tone(0x425d86, 0x959fac, 0xe17452), .82);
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
    gradient(
      103,
      318,
      [_fade(mist, 0), _fade(mist, .16 + fog * .29), _fade(mist, .95)],
      stops: [0, .5, 1],
    );
    glow(sunX, sunY, 165, _fade(_c(0xffbd70), gold * .51));
  }
}
