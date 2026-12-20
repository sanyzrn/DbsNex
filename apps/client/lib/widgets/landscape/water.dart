part of 'landscape.dart';

extension _Water on _Scene {
  void lake(Color haze, Color deep) {
    final water = tone(0x224779, 0x379cb3, 0xc16e79);
    c.save();
    depth(10);
    // Keep the far edge tucked behind the last ridge at every tilt.
    c.clipPath(
      Path()
        ..moveTo(50, 350)
        ..quadraticBezierTo(298, 362, 480, 356)
        ..quadraticBezierTo(600, 354, 814, 350)
        ..lineTo(814, 485)
        ..lineTo(50, 485)
        ..close(),
    );
    gradient(
      350,
      423,
      [_blend(haze, horizon, .51), water, _blend(water, deep, .66)],
      stops: [0, .38, 1],
    );
    // The compressed reflection uses the very same shoreline silhouette.
    c.save();
    c.translate(0, 357);
    c.scale(1, -.62);
    c.translate(0, -357);
    c.drawPath(land.ridges[4], ink(_fade(deep, .31)));
    c.restore();

    final moon = 526 - ((f.hour + 12) % 24 - 12) * 48;
    final daylight = _unit(day + gold);
    final x = 373 + (_mix(moon, sunX, daylight) - 373) * .29;
    final spark = _blend(
      _c(0xbdeaff),
      _blend(Colors.white, _c(0xffec96), gold),
      daylight,
    );
    final strength = (1 - over * .87) * (.5 + gold * .38);
    c.save();
    c.translate(x, 364);
    c.scale(1, .52);
    glow(0, 0, 92, _fade(spark, strength * .76));
    c.restore();
    final r = Random(524);
    for (int j = 0; j < 146; j++) {
      final u = r.nextDouble();
      final wave = sin(t * (.9 + r.nextDouble() * .91) + j * 7);
      final y = 357 + u * u * 58 + wave * .43;
      final center = j < 65;
      final dx = (r.nextDouble() - .5) * (center ? 28 + u * 72 : 450);
      final px = (center ? x : 369) + dx + 4 * wave;
      final w = (1 + r.nextDouble() * 14) * (.9 + wave * .45);
      final alpha = center
          ? strength * (.69 + .31 * wave) * (1 - u * .64)
          : .15;
      line(
        px - w,
        y,
        px + w,
        y,
        .46 + .94 * u,
        _fade(j.isEven || center ? spark : deep, alpha),
      );
    }
    if (rain > .01) {
      for (int i = 0; i < 30; i++) {
        final a = (t * 1.8 + i * .37) % 1;
        c.drawOval(
          Rect.fromCenter(
            center: Offset(145 + (i * 43.0) % 425, 362 + (i * 17.0) % 51),
            width: 15 * a,
            height: 3 * a,
          ),
          ink(_fade(horizon, rain * (1 - a) * .6))
            ..style = PaintingStyle.stroke
            ..strokeWidth = .78,
        );
      }
    }
    c.restore();
  }
}
