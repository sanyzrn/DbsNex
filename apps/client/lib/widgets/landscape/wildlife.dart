part of 'landscape.dart';

extension _Wildlife on _Scene {
  void birds() {
    if (day <= .001) return;
    // Keep silhouettes in the open sky, clear of the Home lettering.
    double visibility(double x) => home ? _ease((590 - x) / 130) : 1;

    final u = (t + 8) % 33 / 16;
    if (u < 1) {
      for (int i = 0; i < 5; i++) {
        final x = u * 1160 - 70 - i * 26,
            y =
                130 -
                51 * sin(u * pi) +
                [0, 9, -6, 16, 22][i] +
                7 * sin(3 * u + i);
        if (visibility(x) == 0) continue;
        final wing = sin(t * 5 + i * 1.8) * .54 - .17;
        final w = (8 + i % 3 * 2) * (1 - u * .3);
        final path = Path()
          ..moveTo(x - w, y + w * wing)
          ..quadraticBezierTo(x - w * .33, y - 4, x, y + 1)
          ..quadraticBezierTo(x + w * .42, y - 4, x + w, y + w * wing);
        c.drawPath(
          path,
          ink(_fade(_c(0x162441), day * (1 - storm) * .9 * visibility(x)))
            ..strokeWidth = 1.9
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    final v = (t + 22) % 43 / 21;
    if (v < 1) {
      c.save();
      final x = 955 - v * 1040;
      c.translate(x, 91 + 26 * sin(v * 8));
      c.rotate(.2 * cos(10 * v));
      poly([
        -20,
        -2,
        -15,
        -4,
        -7,
        -4,
        -1,
        -1,
        0,
        -4,
        2,
        -4,
        3,
        -1,
        11,
        -5,
        22,
        -3,
        12,
        -2,
        4,
        2,
        5,
        5,
        -2,
        5,
        -1,
        2,
        -12,
        -1,
      ], _fade(_c(0x13263c), day * (1 - rain) * visibility(x)));
      c.restore();
    }
  }

  void meadowLife() {
    final v = (t + 9) % 51;
    if (v < 26) {
      final a = _fade(
        tone(0x20192b, 0x593828, 0x482537),
        _ease(v / 2) * _ease((26 - v) / 2) * (1 - storm),
      );
      c.save();
      c.translate(446 + v * 4.7, 411 - v * .91);
      for (int i = 0; i < 4; i++) {
        final x = i < 2 ? -8.0 : 7.0;
        line(x, -11, x + sin(t * 3 + i * 3.5) * 3, 0, 1.6, a);
      }
      ellipse(0, 0, 15, 1.8, _fade(a, .28));
      ellipse(0, -14, 11, 5, a);
      line(-10, -15, -14, -19, 2.7, a);
      c.save();
      c.translate(8, -14);
      c.rotate(.88 + .8 * sin(t * .74));
      line(0, 0, 6, -11, 4, a);
      ellipse(8, -12, 5, 2.5, a);
      line(5, -12, 3, -17, 1.5, a);
      line(6, -12, 8, -17, 1.4, a);
      line(7, -13, 4, -22, 1.1, a);
      line(4, -22, 5, -26, 1.1, a);
      line(4, -21, 1, -24, 1, a);
      line(8, -13, 10, -20, 1.1, a);
      line(10, -20, 9, -24, 1, a);
      line(10, -20, 13, -22, 1, a);
      c.restore();
      c.restore();
    }
    for (int i = 0; i < 15; i++) {
      final x = 605 + i * 19.0 + sin(i + t) * 9,
          y = 404 + 26 * sin(i * 87.1) + 12 * cos(t * 1.6 + i);
      final a =
          (.5 + .5 * sin(t * 1.7 + i * 3)) * (spring + summer) * (1 - storm);
      glow(x, y, 9, _fade(_c(0xffd25c), a * (1 - day) * .48));
      disc(x, y, 1.5, _fade(_c(0xfeff95), a * (1 - day)));
      if (i % 4 == 0) {
        for (int j in [-1, 1]) {
          final w = 1.9 + 1.5 * sin(t * 10 + i);
          ellipse(
            x + w * j,
            y,
            w,
            3.6,
            _fade(_c(0xffda77), spring * day * (1 - rain)),
          );
        }
      }
    }
  }

  void atmosphere() {
    final r = Random(432);
    if (!home && storm > .001) {
      final k = (t + 4) % 9.7;
      if (k < .64) {
        final z = exp(-k * 8) + .39 * exp(-pow((k - .28) * 16, 2));
        final bolt = _fade(_c(0xd9f2ff), z * storm);
        glow(726, 70, 220, bolt);
        final path = Path()
          ..moveTo(735, 26)
          ..lineTo(704, 94)
          ..lineTo(721, 88)
          ..lineTo(684, 146)
          ..lineTo(700, 141)
          ..lineTo(661, 218);
        c.drawPath(
          path,
          ink(bolt)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.1,
        );
        rect(0, 0, 900, 500, _fade(bolt, .17));
      }
    }
    if (snow + rain > .001) {
      for (int i = 0; i < (home ? 108 : 342); i++) {
        final seed = r.nextDouble(), a = r.nextDouble(), depth = r.nextDouble();
        if (snow > .001 && i < 219) {
          final x =
              (seed * 998 + d * (18 + depth * 20) + sin(t * .96 + i) * 13) %
                  998 -
              49;
          final y = (a * 542 + t * (25 + depth * 44)) % 542 - 21;
          disc(
            x,
            y,
            .66 + depth * 2.54,
            _fade(_c(0xf9fdff), snow * (.36 + .57 * depth)),
          );
        }
        if (rain > .001) {
          final x = (seed * 980 + d * (64 + depth * 68)) % 980 - 40;
          final y = (a * 576 + t * (436 + depth * 233)) % 576 - 38;
          line(
            x,
            y,
            x + 2 + f.wind * 3 + storm * 3,
            y + 12 + depth * 12,
            .7 + depth * .83,
            _fade(_c(0xe0efff), rain * (.12 + .29 * depth)),
          );
        }
      }
    }
    final leaves = fall + blow * .58 + spring * .46;
    if (leaves > .002) {
      for (int i = 0; i < (home ? 8 : 16); i++) {
        final x = (d * (27 + i * 3) + i * 433) % 1520 - 190;
        final y = 191 + 181 * sin(i * 13.4) + x * .13 + 24 * sin(t * 1.6 + i);
        c.save();
        depth(16 + i % 4 * 3);
        c.translate(x, y);
        c.rotate(sin(t * 1.74 + i) * 1.3);
        final color = _blend(
          _c(0xfec8be),
          _c(i.isEven ? 0xffb636 : 0xd15c29),
          fall + blow,
        );
        ellipse(
          0,
          0,
          3 + fall * 3,
          1.8 + sin(t * 3 + i),
          _fade(color, leaves * (.25 + .7 * light)),
        );
        c.restore();
      }
    }
  }
}
