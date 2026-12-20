part of 'landscape.dart';

/// Silhouettes, needle clusters and meadow contours are stable between frames.
class _Terrain {
  final grove = _Grove();
  final ridges = <Path>[], pine = Path(), crowns = Path(), grass = Path();
  _Terrain() {
    final r = Random(472);
    void fir(Path p, double x, double y, double h, {int tiers = 5}) {
      p.addRect(Rect.fromLTWH(x - h * .012, y - h, h * .024, h * 1.03));
      for (int i = 0; i < tiers; i++) {
        final u = (i + 1) / tiers;
        final w = h * (.024 + .155 * u) * (.86 + r.nextDouble() * .32);
        final b = y - h + u * h * .89;
        p.moveTo(x, b - h * (.14 + .15 * u));
        for (int s in [-1, 1]) {
          if (s == 1) p.moveTo(x, b - h * (.14 + .15 * u));
          p.lineTo(x + s * w * .56, b - h * .078);
          p.lineTo(x + s * w * .39, b - h * .086);
          p.lineTo(x + s * w, b);
          p.lineTo(x + s * w * .39, b - h * .025);
          p.lineTo(x + s * w * .51, b + h * .012);
          p.lineTo(x, b - h * .022);
          p.close();
        }
      }
    }

    const ys = [
      [223, 229, 256, 283, 276, 249, 224, 188, 208, 164, 141],
      [196, 239, 256, 294, 285, 272, 250, 238, 256, 212, 182],
      [240, 264, 298, 305, 318, 289, 278, 259, 249, 221, 249],
      [270, 292, 308, 330, 341, 323, 319, 294, 271, 264, 238],
      [288, 317, 337, 353, 357, 352, 335, 312, 308, 282, 262],
      [322, 355, 373, 377, 391, 423, 434, 446, 487, 518, 510],
      [500, 494, 494, 459, 429, 405, 390, 357, 344, 331, 303],
      [372, 396, 428, 455, 491, 530, 555, 540, 510, 490, 456],
    ];
    for (int j = 0; j < ys.length; j++) {
      final y = ys[j], q = Path()..moveTo(-62, 554);
      final needles = Path();
      for (int i = -60; i <= 960; i += 2) {
        final x = i.toDouble(), k = (x / 90).floor().clamp(0, 9);
        final amp = j < 3
            ? 10
            : j < 5
            ? 4
            : 1.3;
        final base =
            _mix(
              y[k].toDouble(),
              y[k + 1].toDouble(),
              (x / 90 - k).clamp(0, 1),
            ) +
            amp *
                (.52 * sin(x * .07 + j) +
                    .23 * sin(x * .2 + j) +
                    .18 * sin(x * .33) +
                    r.nextDouble() * .38);
        q.lineTo(x, base);
        if (j >= 2 && j <= 4 && r.nextDouble() < .38) {
          final h =
              (j - 1) *
              (.8 + r.nextDouble() * 2.6) *
              (1 + pow((x - 408).abs() / 450, 2) * 2.4);
          needles.moveTo(x - h * .2, base + 3);
          needles.lineTo(x, base - h);
          needles.lineTo(x + h * .16, base + 3);
          needles.close();
        }
      }
      q
        ..lineTo(960, 554)
        ..close()
        ..addPath(needles, Offset.zero);
      ridges.add(q);
    }
    for (final a in [
      (20, 394, 153),
      (67, 396, 121),
      (114, 413, 102),
      (158, 424, 64),
      (186, 431, 38),
      (837, 367, 117),
      (890, 358, 205),
      (788, 355, 82),
      (594, 391, 62),
      (545, 396, 34),
      (619, 382, 39),
    ]) {
      fir(pine, a.$1 * 1.0, a.$2 * 1.0, a.$3 * 1.0, tiers: 10);
    }
    for (final a in [
      (-11, 474, 260),
      (45, 500, 174),
      (134, 522, 111),
      (859, 520, 156),
      (928, 517, 310),
      (769, 526, 99),
    ]) {
      fir(crowns, a.$1 * 1.0, a.$2 * 1.0, a.$3 * 1.0, tiers: 14);
    }
    for (int i = 0; i < 380; i++) {
      final x = r.nextDouble() * 980 - 40,
          y =
              525 -
              84 * pow((x - 450) / 450, 2).toDouble() +
              r.nextDouble() * 34,
          h = 4 + r.nextDouble() * 22;
      grass.moveTo(x - 1.5, y);
      grass.quadraticBezierTo(x - 1, y - h * .6, x + 5, y - h);
      grass.lineTo(x + 1.5, y);
      grass.close();
    }
  }
}

extension _Valley on _Scene {
  void valley() {
    final deep = tone(0x091632, 0x164355, 0x292a48);
    final haze = tone(0x486287, 0xb0cfd5, 0xea9a8b);
    final green = _blend(_c(0x548a57), _c(0x94a14e), summer);
    final ground = _blend(
      _blend(green, _c(0xc16b37), fall),
      _c(0xe3ecf0),
      frost,
    );
    final meadow = _blend(
      _blend(deep, ground, light),
      _blend(_c(0xc6713b), _c(0xe5ada2), frost),
      gold * .61,
    );
    final front = tone(0x050d20, 0x092e39, 0x161a32);
    final pine = _blend(deep, front, .32);
    for (int i = 0; i < 5; i++) {
      c.save();
      c.translate(f.pan * (i + 1) * 2, 0);
      final col = _blend(haze, deep, [.17, .32, .49, .72, .89][i]);
      gradient(200 + i * 21, 320 + i * 13, [
        _blend(col, deep, .18),
        _blend(col, haze, .24),
      ], path: land.ridges[i]);
      c.restore();
      if (i == 1 || i == 3) {
        gradient(210 + i * 19, 346, [
          _fade(haze, 0),
          _fade(haze, .38 + fog * .42),
        ]);
      }
      if (i == 3) {
        for (int j = 0; j < 54; j++) {
          final x = 535 + (j * 193) % 335,
              y = 332 - (x - 535) * .16 + 6 * sin(j * 68);
          disc(
            x.toDouble(),
            y,
            .7 + j % 3 * .27,
            _fade(_c(0xffd391), (1 - day) * .92),
          );
        }
      }
    }
    // The lake is narrow at the far shore. Hatching breaks up the light path.
    final water = tone(0x3b537e, 0x6eb9ce, 0xed9282);
    final lake = Path()
      ..moveTo(32, 361)
      ..quadraticBezierTo(380, 346, 748, 361)
      ..lineTo(820, 486)
      ..lineTo(30, 490)
      ..close();
    c.save();
    c.clipPath(lake);
    gradient(
      354,
      461,
      [_blend(haze, horizon, .32), water, deep],
      stops: [0, .27, 1],
    );
    final r = Random(6);
    for (int j = 0; j < 185; j++) {
      final x = r.nextDouble() * 664 + 121,
          y = 354 + pow(r.nextDouble(), 2) * 94;
      final shimmer = .5 + .5 * sin(t * (.55 + r.nextDouble() * .54) + j);
      final ray = exp(-pow((x - 365 - (sunX - 450) * .24) / 75, 2));
      final color = _blend(horizon, _c(0xffefa5), gold);
      final w = 2 + r.nextDouble() * 22;
      line(
        x - w * shimmer,
        y.toDouble(),
        x + w,
        y.toDouble(),
        .35 + shimmer * 1.32,
        _fade(color, (.08 + .42 * ray) * shimmer),
      );
    }
    c.restore();
    c.save();
    c.translate(f.pan * 13, 0);
    gradient(343, 412, [_blend(meadow, pine, .29), deep], path: land.ridges[5]);
    gradient(326, 492, [
      meadow,
      _blend(deep, meadow, .43),
      deep,
    ], path: land.ridges[6]);
    pathToCabin(meadow, horizon);
    c.drawPath(land.pine, ink(pine));
    // The far bank has a thin, luminous waterline.
    line(236, 376, 302, 382, 1.2, _fade(horizon, .53));
    line(326, 386, 370, 394, 1, _fade(horizon, .32));
    cottage();
    meadowLife();
    c.restore();
    if (fog > .001 || rain > .001 || snow > .001) {
      final mist = _fade(
        _blend(haze, horizon, .35),
        fog * .76 + rain * .21 + snow * .31,
      );
      gradient(
        119,
        471,
        [_fade(mist, 0), mist, _fade(mist, .15)],
        stops: [0, .55, 1],
      );
      for (int i = 0; i < 4; i++) {
        c.save();
        c.translate((d * (9 + i) + i * 412) % 1580 - 310, 250 + i * 39);
        c.scale(1, .14);
        glow(0, 0, 365, _fade(horizon, fog * .61));
        c.restore();
      }
    }
    c.save();
    c.translate(f.pan * 20, 0);
    gradient(371, 510, [
      _blend(meadow, deep, .33),
      front,
    ], path: land.ridges[7]);
    grove(front);
    c.drawPath(land.crowns, ink(front));
    c.drawPath(land.grass, ink(front));
    for (int i = 0; i < 113; i++) {
      final x = r.nextDouble() * 975 - 36,
          y =
              519 -
              79 * pow((x - 450) / 450, 2).toDouble() +
              r.nextDouble() * 43;
      final h = r.nextDouble() * 17 + 6;
      final sway = sin(d * 1.55 + x * .04) * 3 + h * .25;
      line(x, y, x + sway, y - h, 1.25, _fade(meadow, .76 * (1 - frost)));
      final petal = i % 3 == 0
          ? 0xff987a
          : i % 2 == 0
          ? 0xffe697
          : 0xffe6d4;
      disc(
        x + sway,
        y - h,
        h * .15,
        _fade(
          _c(petal),
          (.9 * spring + .45 * summer + .37 * fall) *
              (1 - frost) *
              (.21 + .79 * light),
        ),
      );
    }
    c.restore();
  }

  void cottage() {
    c.save();
    c.translate(684, 373);
    final dark = tone(0x0b122b, 0x4c3740, 0x36243a);
    final timber = tone(0x40293a, 0x995138, 0x924431);
    final lightOn = _unit((1 - light) * 1.5 + gold * .85 + over * .64);
    for (int j = 0; j < 14; j++) {
      final a = (t / 6 + j / 14) % 1;
      final x = 22 + a * (12 + f.wind * 22) + sin(a * 8 + t) * 4;
      disc(
        x,
        -46 - a * 50,
        2 + a * 10,
        _fade(_c(0xede4e0), (.055 + .12 * winter) * (1 - a)),
      );
    }
    ellipse(0, 0, 58, 6, _fade(dark, .56));
    rect(19, -48, 7, 24, dark);
    rect(18, -50, 9, 3, dark);
    poly([-37, 0, -37, -23, -16, -45, 5, -23, 5, 0], timber);
    rect(4, -24, 35, 24, dark);
    for (int i = 1; i <= 5; i++) {
      line(-36, -4.0 * i, 3, -4.0 * i, .72, _fade(dark, .58));
    }
    final roof = _blend(
      tone(0x4a2940, 0xac402c, 0xbb4332),
      tone(0x6384a2, 0xe7f1fa, 0xffd6c2),
      frost,
    );
    poly([-18, -47, 22, -47, 45, -20, 3, -20], roof);
    for (int i = 0; i < 7; i++) {
      line(-15 + i * 5.0, -45, 5 + i * 5.0, -21, .9, _fade(dark, .4));
    }
    line(-41, -20, -17, -47, 4, dark);
    line(-17, -47, 5, -20, 4, dark);
    line(-17, -48, 23, -48, 2.3, _fade(horizon, .86));
    line(-42, -21, -17, -48, 1.7, horizon);
    rect(-12, -18, 10, 18, dark);
    final amber = _blend(_c(0x93b5c7), _c(0xffca63), lightOn);
    for (final a in [
      (-30.0, -17.0),
      (-20.0, -32.0),
      (12.0, -16.0),
      (26.0, -16.0),
    ]) {
      rect(a.$1, a.$2, 7, 8, amber);
      line(a.$1 + 3.5, a.$2, a.$1 + 3.5, a.$2 + 8, 1, dark);
      line(a.$1, a.$2 + 4, a.$1 + 7, a.$2 + 4, 1, dark);
      glow(a.$1 + 3, a.$2 + 4, 16, _fade(_c(0xff9d37), lightOn * .39));
    }
    for (int i = 0; i < 8; i++) {
      final x = -171.0 + i * 21, y = 29 - i * 3.0 + 2 * sin(i * 1.0);
      line(x, y, x, y - 7, 1.6, dark);
      glow(x, y - 7, 8, _fade(_c(0xffac36), lightOn * .49));
      disc(x, y - 7, 1.4, _fade(_c(0xffdc8a), lightOn));
    }
    c.restore();
  }
}
