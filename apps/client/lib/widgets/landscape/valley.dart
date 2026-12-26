part of 'landscape.dart';

/// Silhouettes, needle clusters and meadow contours are stable between frames.
class _Terrain {
  late final grove = _Grove();
  final air = _Air();
  final dapple = Path(), pineLight = Path(), crownLight = Path();
  final ridges = <Path>[], pine = Path(), crowns = Path(), grass = Path();
  _Terrain() {
    final r = Random(472);
    final detail = Random(24);
    for (int i = 0; i < 278; i++) {
      final x = 366 + detail.nextDouble() * 566;
      final y = 507 - (x - 366) * .25 - detail.nextDouble() * 112;
      final w = 3 + detail.nextDouble() * 23;
      dapple
        ..moveTo(x, y)
        ..relativeLineTo(w, -w * .25)
        ..relativeLineTo(-w * .77, w * .09)
        ..close();
    }
    void fir(Path p, double x, double y, double h, {int tiers = 5}) {
      p.addRect(Rect.fromLTWH(x - h * .012, y - h, h * .024, h * 1.03));
      for (int i = 0; i < tiers; i++) {
        final u = (i + 1) / tiers;
        final w = h * (.024 + .155 * u) * (.86 + r.nextDouble() * .32);
        final b = y - h + u * h * .89;
        final highlight = identical(p, pine) ? pineLight : crownLight;
        final peak = b - h * (.14 + .14 * u);
        final taper = h * (.026 + u * .04);
        p.moveTo(x, peak);
        for (final s in [1, -1]) {
          final a = s * w * (.82 + detail.nextDouble() * .32);
          final tip = b - detail.nextDouble() * taper * .64;
          final branch = [
            Offset(x + a * .48, b - taper * 1.65),
            Offset(x + a * .41, b - taper * 1.78),
            Offset(x + a * .77, b - taper * .76),
            Offset(x + a * .64, b - taper),
            Offset(x + a, tip),
            Offset(x + a * .75, tip - taper * .2),
            Offset(x + a * .8, tip + taper * .13),
            Offset(x + a * .37, b - taper * .34),
            Offset(x + a * .53, b),
          ];
          for (final pt in s == 1 ? branch : branch.reversed) {
            p.lineTo(pt.dx, pt.dy);
          }
          if (s == 1) p.lineTo(x, b - taper * .34);
          highlight
            ..moveTo(x + a * .19, b - taper * 1.83)
            ..lineTo(x + a * .64, b - taper)
            ..lineTo(x + a, tip)
            ..lineTo(x + a * .42, tip - taper * .42)
            ..close();
        }
        p.close();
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
  static final _farBank = Path()
    ..moveTo(175, 372)
    ..quadraticBezierTo(287, 373, 370, 395);

  static final _cabinFront = Path()
    ..moveTo(-37, 0)
    ..lineTo(-37, -23)
    ..lineTo(-16, -45)
    ..lineTo(5, -23)
    ..lineTo(5, 0)
    ..close();

  static final _cabinRoof = Path()
    ..moveTo(-18, -47)
    ..lineTo(22, -47)
    ..lineTo(45, -20)
    ..lineTo(3, -20)
    ..close();

  void valley() {
    final deep = tone(0x0c2043, 0x0c4350, 0x242342);
    final haze = tone(0x49659f, 0xb5dcd9, 0xffaa8d);
    final green = _blend(_c(0x67ad56), _c(0xb7b946), summer);
    final ground = _blend(
      _blend(green, _c(0xe37a2d), fall),
      _c(0xe3ecf0),
      frost,
    );
    final meadow = _blend(
      _blend(deep, ground, light),
      _blend(_c(0xc6713b), _c(0xe5ada2), frost),
      gold * .61,
    );
    final front = tone(0x060b25, 0x062938, 0x18152e);
    final pine = _blend(deep, front, .32);
    for (int i = 0; i < 5; i++) {
      c.save();
      depth(4 + i * 1.5);
      // Lower the distant ridges towards the greeting side, leaving open
      // sky behind the date without washing out any part of the picture.
      if (home && i < 3) {
        final slope = (3 - i) * .022;
        c.translate(0, -120 * slope);
        c.skew(0, slope);
      }
      final col = _blend(haze, deep, [.17, .32, .49, .72, .89][i]);
      gradient(200 + i * 21, 320 + i * 13, [
        _blend(col, deep, .18),
        _blend(col, haze, .24),
      ], path: land.ridges[i]);
      if (i == 1 || i == 3) {
        gradient(210 + i * 19, 346, [
          _fade(haze, 0),
          _fade(haze, .38 + fog * .42),
        ]);
      }
      if (i == 3 && 1 - day > .001) {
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
      c.restore();
    }
    lake(haze, deep);
    final r = Random(26);
    c.save();
    depth(13);
    gradient(343, 412, [_blend(meadow, pine, .29), deep], path: land.ridges[5]);
    gradient(326, 492, [
      meadow,
      _blend(deep, meadow, .54),
      deep,
    ], path: land.ridges[6]);
    c.save();
    c.clipPath(land.ridges[6]);
    gradient(363, 508, [_fade(horizon, .14 + gold * .19), _fade(horizon, 0)]);
    c.drawPath(land.dapple, ink(_fade(deep, .23)));
    c.restore();
    pathToCabin(meadow, horizon);
    final rim = _blend(
      tone(0x30517d, 0x759364, 0xff9254),
      _c(0xe4f7ff),
      frost * (.37 + .63 * light),
    );
    c.drawPath(land.pine, ink(pine));
    c.drawPath(land.pineLight, ink(_fade(rim, .28 + .51 * frost)));
    // The far bank has a thin, luminous waterline.
    c.drawPath(
      _farBank,
      ink(_fade(horizon, .52))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    cottage();
    if (!home) meadowLife();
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
      for (int i = 0; fog > .001 && i < 4; i++) {
        c.save();
        c.translate((d * (9 + i) + i * 412) % 1580 - 310, 250 + i * 39);
        c.scale(1, .14);
        glow(0, 0, 365, _fade(horizon, fog * .61));
        c.restore();
      }
    }
    // Restore the lit cabin, pines, water and moving reflections. Only the
    // foreground grove and meadow below the toolbar crop are omitted.
    if (home) {
      c.save();
      depth(20);
      c.drawPath(land.ridges[7], ink(front));
      c.drawPath(land.crowns, ink(front));
      c.drawPath(land.crownLight, ink(_fade(rim, .18 + .52 * frost)));
      c.restore();
      return;
    }
    c.save();
    depth(20);
    gradient(371, 510, [
      _blend(meadow, deep, .33),
      front,
    ], path: land.ridges[7]);
    c.save();
    c.clipPath(land.ridges[7]);
    c.translate(-400, 18);
    c.drawPath(land.dapple, ink(_fade(front, .35)));
    c.restore();
    grove(front);
    c.drawPath(land.crowns, ink(front));
    c.drawPath(land.crownLight, ink(_fade(rim, .18 + .52 * frost)));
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
    c.save();
    depth(24);
    wildflowers(front, meadow);
    c.restore();
  }

  // Wild tulips at the edge of the frame. The stems bend with the breeze,
  // while all flower heads stay attached to their own stems.
  void wildflowers(Color front, Color meadow) {
    final bloom = _unit(spring + summer * .65 + fall * .38) * (1 - frost);
    if (bloom < .01) return;
    final r = Random(378);
    final stem = _fade(_blend(front, meadow, .26), bloom);
    for (int i = 0; i < 53; i++) {
      final left = i.isEven;
      final edge = r.nextDouble() * 248;
      final x = left ? edge - 24 : 924 - edge;
      final y = 486 + edge * .19 + r.nextDouble() * 21;
      final h = 17 + r.nextDouble() * 39;
      final dx = (5 + 2.5 * sin(d * 1.5 + x * .02) + 6 * blow) * h / 46;
      final w = 1.6 + r.nextDouble() * 3;
      c.save();
      c.translate(x, y);
      c.drawPath(
        Path()
          ..moveTo(-1, 0)
          ..quadraticBezierTo(-3, -h * .58, dx, -h)
          ..quadraticBezierTo(-1, -h * .58, 1.5, 0)
          ..close(),
        ink(stem),
      );
      c.translate(dx, -h);
      c.rotate(.28 * sin(i + t * .85));
      final petal = _blend(
        _c(i % 3 == 0 ? 0xffc054 : 0xf03b22),
        _c(0xff9f33),
        fall,
      );
      final color = _fade(_blend(front, petal, .18 + light * .82), bloom);
      c.drawPath(
        Path()
          ..moveTo(0, 1)
          ..quadraticBezierTo(-w, 0, -w, -w * 1.45)
          ..lineTo(-w * .25, -w)
          ..lineTo(0, -w * 1.6)
          ..lineTo(w * .4, -w)
          ..lineTo(w, -w * 1.35)
          ..quadraticBezierTo(w, 0, 0, 1),
        ink(color),
      );
      c.restore();
    }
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
    c.save();
    c.translate(-15, 5);
    c.scale(1, .34);
    glow(0, 0, 78, _fade(_c(0xff9b3c), lightOn * .64));
    c.restore();
    ellipse(0, 0, 58, 6, _fade(dark, .56));
    rect(19, -48, 7, 24, dark);
    rect(18, -50, 9, 3, dark);
    c.drawPath(_cabinFront, ink(timber));
    rect(4, -24, 35, 24, dark);
    for (int i = 1; i <= 5; i++) {
      line(-36, -4.0 * i, 3, -4.0 * i, .72, _fade(dark, .58));
    }
    final roof = _blend(
      tone(0x4a2940, 0xac402c, 0xbb4332),
      tone(0x6384a2, 0xe7f1fa, 0xffd6c2),
      frost,
    );
    c.drawPath(_cabinRoof, ink(roof));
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
      glow(x, y - 7, 15, _fade(_c(0xffac36), lightOn * .49));
      disc(x, y - 7, 1.4, _fade(_c(0xffdc8a), lightOn));
    }
    c.restore();
  }
}
