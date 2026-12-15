import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// The quarter-turn, scale and fade used to swap the Home list/grid glyph.
class NexIconTurn extends StatelessWidget {
  const NexIconTurn({super.key, required this.icon, this.size, this.color});

  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, key: ValueKey(icon), size: size, color: color);
    final duration = NexMotion.of(context, NexMotion.pop);
    if (duration == Duration.zero) return glyph;
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: NexMotion.popCurve,
      switchOutCurve: NexMotion.exitCurve,
      transitionBuilder: (child, animation) => RotationTransition(
        turns: Tween(begin: 0.75, end: 1.0).animate(animation),
        child: ScaleTransition(
          scale: animation,
          child: FadeTransition(opacity: animation, child: child),
        ),
      ),
      child: glyph,
    );
  }
}
