import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/services.dart';

/// One broadcast subscription across previews. The last cancellation releases
/// the Android sensor. Other targets keep drag-only parallax.
final Stream<dynamic> landscapeSamples = Platform.isAndroid
    ? const EventChannel('nex/landscape_tilt').receiveBroadcastStream()
    : const Stream.empty();

/// Calibrate to the pose in which the user opened the scene. The change in
/// pitch is measured in the screen's Y/Z plane so it works upright or flat.
class LandscapeTilt {
  int? _rotation;
  double _x = 0, _y = 0, _z = 0;
  Offset target = Offset.zero;

  void reset() {
    _rotation = null;
    target = Offset.zero;
  }

  void sample(dynamic event) {
    if (event case [double x, double y, double z, int rotation]) {
      final length = sqrt(x * x + y * y + z * z);
      // Reject jolts on devices where only an accelerometer is available.
      if (!length.isFinite || length < 8 || length > 11.6) return;
      x /= length;
      y /= length;
      z /= length;
      if (_rotation != rotation) {
        _rotation = rotation;
        _x = x;
        _y = y;
        _z = z;
        target = Offset.zero;
        return;
      }

      // Keep the tremor dead zone and smooth bounded response, but reach the
      // limit around 16 degrees for a slightly more responsive parallax.
      double axis(double delta) {
        final u = ((delta.abs() - .012) / .275).clamp(0.0, 1.0);
        return delta.sign * u * u * (3 - 2 * u);
      }

      target = Offset(-axis(x - _x), axis(z * _y - y * _z));
    }
  }
}
