part of 'landscape.dart';

/// Fixed silhouettes and tiny specks are drawn as batches. Only their light
/// and position change from frame to frame.
// Group faint stars by twinkle phase and altitude. Bright stars retain
// their individual diffraction spikes. Built only on the first night.
class _StarField {
  final groups = List.generate(24, (_) => Path());
  final bright = <Offset>[];

  _StarField() {
    final random = Random(256);
    for (var i = 0; i < 232; i++) {
      final center = Offset(
        random.nextDouble() * 900,
        random.nextDouble() * 246,
      );
      final radius = .34 + random.nextDouble() * .95;
      final group = (center.dy / 82).floor() * 8 + i % 8;
      groups[group].addOval(Rect.fromCircle(center: center, radius: radius));
      if (i % 23 == 0) bright.add(center);
    }
  }
}

class _Air {
  late final stars = _StarField();
  final clouds = <Path>[];
  final dust = List.generate(3, (_) => Path());
  final cirrus = List.generate(3, (_) => Path());
  _Air() {
    final r = Random(359);
    for (int j = 0; j < 9; j++) {
      final cloud = Path()..moveTo(-145, 0);
      var x = -145.0, y = 0.0;
      final center = r.nextDouble() * 95 - 54;
      while (x < 132) {
        final next = x + 7 + r.nextDouble() * 23;
        final bulge = exp(-pow((next - center) / (33 + j * 4), 2));
        final h =
            -(2 + 20 * bulge + 5 * sin(next * .06 + j).abs()) *
            (1 - pow(next / 170, 2)) *
            (.68 + r.nextDouble() * .45);
        cloud.cubicTo(x + 2, y - 2, next - 4, h - 5 * bulge, next, h);
        x = next;
        y = h;
      }
      cloud.quadraticBezierTo(183, 1, 49, 3);
      cloud.quadraticBezierTo(-69, 6, -145, 0);
      clouds.add(cloud..close());
    }
    for (int i = 0; i < 900; i++) {
      final x = r.nextDouble() * 590 - 295;
      final y = (r.nextDouble() + r.nextDouble() - 1) * 66 + sin(x * .03) * 7;
      final radius = .22 + r.nextDouble() * .76;
      dust[i % 3].addOval(
        Rect.fromCircle(center: Offset(x, y), radius: radius),
      );
    }
    for (int j = 0; j < 12; j++) {
      final start = r.nextDouble() * 1250 - 300;
      final altitude = 15 + r.nextDouble() * 172;
      final slope = r.nextDouble() * 26 - 13;
      for (int i = 0; i < 10; i++) {
        final x = start + r.nextDouble() * 130;
        final y = altitude + r.nextDouble() * 12;
        final w = 34 + r.nextDouble() * 170;
        final h = .6 + r.nextDouble() * 5;
        cirrus[i % 3]
          ..moveTo(x, y)
          ..quadraticBezierTo(x + w * .28, y - h, x + w, y + slope)
          ..quadraticBezierTo(x + w * .43, y + h, x, y)
          ..close();
      }
    }
  }
}

extension _Light on _Scene {
  void galaxy(double night) {
    c.save();
    c.translate(209 + 8 * sin(t * .015), 84);
    c.rotate(-.64);
    c.save();
    c.scale(1, .32);
    glow(0, 0, 315, _fade(_c(0x567cef), night * .39));
    glow(-88, -22, 185, _fade(_c(0xff9fca), night * .25));
    glow(36, 36, 167, _fade(_c(0x92e4ff), night * .18));
    c.restore();
    for (int i = 0; i < 3; i++) {
      c.drawPath(
        land.air.dust[i],
        ink(_fade(_c(0xe4efff), night * (.19 + .18 * i))),
      );
    }
    c.restore();
  }

  void highLight() {
    final power = gold * (1 - over);
    if (power > .01) {
      // Grazing light through breaks in the clouds.
      c.save();
      c.translate(sunX, sunY);
      if (side < .5) c.scale(-1, 1);
      glow(0, 0, 290, _fade(_c(0xff903e), power * .46));
      for (final (angle, width) in [
        (-.68, .11),
        (-.53, .035),
        (-.32, .15),
        (-.12, .047),
        (.14, .21),
      ]) {
        c.save();
        c.rotate(angle);
        final beam = Path()
          ..moveTo(0, -6)
          ..lineTo(485, -485 * width)
          ..lineTo(485, 0)
          ..lineTo(0, 6)
          ..close();
        c.drawPath(
          beam,
          ink(Colors.white)
            ..shader = ui.Gradient.linear(Offset.zero, const Offset(485, 0), [
              _fade(_c(0xffefa4), power * .105),
              _fade(_c(0xffefa4), 0),
            ]),
        );
        c.restore();
      }
      c.restore();
    }
    final wisp = tone(0x6190c2, 0xfffae7, 0xffce98);
    c.save();
    c.translate(20 * sin(d * .055), 0);
    for (int i = 0; i < 3; i++) {
      c.drawPath(
        land.air.cirrus[i],
        ink(_fade(wisp, (.028 + i * .023) * (.25 + light + gold))),
      );
    }
    c.restore();
  }
}
