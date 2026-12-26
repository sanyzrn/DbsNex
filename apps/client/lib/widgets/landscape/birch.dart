part of 'landscape.dart';

/// Clusters are grouped in four depth passes. The highlights are always
/// on the exposed tips and the branches remain when the leaves are gone.
class _Grove {
  final branches = Path(), foliage = List.generate(4, (_) => Path());
  _Grove() {
    final r = Random(764);
    void branch(double x, double y, double length, double angle, int level) {
      final dx = sin(angle) * length, dy = -cos(angle) * length;
      final xx = x + dx, yy = y + dy;
      final w = length * .089;
      branches.moveTo(x - w, y);
      branches.quadraticBezierTo(
        x + dx * .38 - w,
        y + dy * .45,
        xx - w * .44,
        yy,
      );
      branches.lineTo(xx + w * .44, yy);
      branches.quadraticBezierTo(x + dx * .38 + w, y + dy * .45, x + w, y);
      branches.close();
      if (level == 0) {
        for (int i = 0; i < 10; i++) {
          final u = r.nextDouble() * 2 * pi;
          final radius = r.nextDouble() * 12;
          final a = xx + radius * cos(u), b = yy + radius * sin(u);
          final depth = i < 6 ? 0 : 1 + r.nextInt(3);
          final size = depth == 0 ? 7.0 : 2 + r.nextDouble() * 4;
          foliage[depth].addOval(
            Rect.fromCenter(
              center: Offset(a, b - depth * 2),
              width: size * 2,
              height: size * 1.65,
            ),
          );
        }
        return;
      }
      for (int i = -1; i <= 1; i++) {
        branch(
          xx,
          yy,
          length * (.6 + r.nextDouble() * .22),
          angle * .68 + i * .72 + r.nextDouble() * .53 - .25,
          level - 1,
        );
      }
    }

    branch(98, 437, 48, .025, 3);
    branch(139, 446, 32, -.12, 3);
    branch(806, 391, 26, .25, 3);
  }
}

extension _Birch on _Scene {
  void grove(Color front) {
    final muted = _blend(front, _c(0x574242), light * .7);
    c.drawPath(land.grove.branches, ink(muted));
    final green = _blend(_c(0x779b53), _c(0x538546), summer);
    final autumn = _blend(_c(0xba412b), _c(0xe07333), side);
    final foliage = _blend(_blend(green, autumn, fall), _c(0xedeffc), frost);
    final base = _blend(front, foliage, _unit(light * .78 + gold * .35));
    final tip = _blend(
      _blend(_c(0xffc353), _c(0xf9c7ba), spring),
      _c(0xedf7ff),
      frost,
    );
    c.save();
    c.translate(sin(d * 1.14) * (1 + blow * 2), cos(d * .9) * .8);
    for (int i = 0; i < 4; i++) {
      final bright = _blend(base, tip, (.13 + i * .12) * brightness);
      c.drawPath(
        land.grove.foliage[i],
        ink(
          _fade(
            i == 0 ? _blend(front, base, .55) : bright,
            1 - winter * (i == 3 ? .5 : .9),
          ),
        ),
      );
    }
    c.restore();
  }

  static final _cabinTrail = Path()
    ..moveTo(675, 372)
    ..cubicTo(669, 396, 790, 395, 709, 422)
    ..cubicTo(658, 439, 503, 440, 596, 512)
    ..lineTo(517, 512)
    ..cubicTo(434, 429, 650, 437, 698, 415)
    ..cubicTo(772, 392, 652, 393, 668, 372)
    ..close();

  void pathToCabin(Color earth, Color haze) {
    gradient(
      372,
      500,
      [_fade(haze, .56), _fade(earth, .22)],
      path: _cabinTrail,
    );
    if (home) return;
    final random = Random(229);
    for (int i = 0; i < 110; i++) {
      final x = 432 + random.nextDouble() * 455;
      final y = 443 + random.nextDouble() * 79 - (x - 432) * .15;
      final w = random.nextDouble() * 7;
      line(
        x,
        y,
        x + w,
        y - w * .21,
        .89,
        _fade(i % 2 == 0 ? haze : earth, .28),
      );
    }
  }
}
