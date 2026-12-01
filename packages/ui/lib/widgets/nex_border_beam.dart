import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// A light that travels around a shape's border.
///
/// Meant for the two surfaces where a model is doing something: the brief at
/// the top of the timeline, and the box the assistant is typed into. It says
/// "this is generated" without a badge, a sparkle or a word — which is the
/// same reason the brief lost its heading.
///
/// Written here rather than pulled in: the effect was asked for as a React
/// package, and there is no React in this app. What a package like that does
/// is a rotating sweep gradient stroked along a rounded rectangle, which is
/// forty lines of `CustomPainter` and no dependency.
///
/// It does not run forever. A light going round and round in the corner of a
/// notes app is a battery cost with no reader — and, less obviously, an
/// animation that never ends means `pumpAndSettle` never settles, so every
/// test that so much as opens a screen carrying one hangs. Both of those are
/// the same fact about perpetual motion: nothing is being marked.
///
/// So it runs [laps] times and rests, and plays again when [token] changes —
/// which is what actually happens: a request starts, an answer lands. The
/// controller is stopped rather than hidden when [active] is false, and the
/// beam stands still when the platform asks for reduced motion.
class NexBorderBeam extends StatefulWidget {
  const NexBorderBeam({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(NexRadius.lg)),
    this.colors = nexAssistantSpectrum,
    this.thickness = 1.0,
    this.strength = 0.7,
    this.showGlow = true,
    this.active = true,
    this.laps = 4,
    this.token,
    this.period = const Duration(milliseconds: 3600),
    this.restsUnlit = false,
    this.playOnMount = true,
    this.onFinished,
  });

  /// A remounted surface can retain its consumed run in its screen state.
  final bool playOnMount;
  final VoidCallback? onFinished;

  final Widget child;
  final BorderRadius borderRadius;

  /// The sweep, first colour repeated last so the loop has no seam.
  final List<Color> colors;

  /// How wide the lit line is. The glow around it is derived from this.
  ///
  /// A hairline, and narrower than it was. At 1.5 with the wider glow this
  /// used to carry, the band round the brief read as a coloured frame rather
  /// than as a light going round one — a border the card had, instead of
  /// something happening to it.
  final double thickness;

  /// 0–1. Scales the glow's spread and its opacity together, because those
  /// are the two things that read as one quantity: how brightly it is lit.
  final double strength;

  /// Draws a blurred halo behind the line. Full-screen passes can use just
  /// the moving stroke to avoid blurring a large area on every frame.
  final bool showGlow;

  /// False stops the animation and leaves the border unpainted.
  final bool active;

  /// How many times round before it rests.
  final int laps;

  /// Whether the light goes out once its laps are run, leaving the child's
  /// own edge. The brief does this (2.4.0): resting lit, its border was a
  /// coloured frame beside the search field's plain one, and its heading now
  /// says what the light was there to say.
  final bool restsUnlit;

  /// Changing this plays the laps again.
  ///
  /// Whatever the light is marking: the brief's text, so a new one lights up
  /// and the same one does not keep asking to be looked at.
  final Object? token;

  /// How long one lap takes. Unhurried on purpose: this sits beside text
  /// somebody is reading, and anything quick enough to notice is quick enough
  /// to compete with the words.
  ///
  /// 3600ms rather than 2200. At the shorter lap the light was travelling
  /// fast enough to be the thing in the corner of your eye while you read
  /// the brief, which is the opposite of what a mark is for.
  final Duration period;

  @override
  State<NexBorderBeam> createState() => _NexBorderBeamState();
}

class _NexBorderBeamState extends State<NexBorderBeam>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lap = AnimationController(
    vsync: this,
    duration: widget.period * widget.laps,
  )..addStatusListener(_onStatus);

  late bool _hasPlayed = !widget.playOnMount;

  /// A light that goes out at rest has to be told the laps have ended: the
  /// last tick of the run is painted while the controller is still running.
  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) widget.onFinished?.call();
    if (widget.restsUnlit && mounted) setState(() {});
  }

  /// Whether the lap should be running: something to show, and a platform
  /// that has not asked for stillness.
  bool _shouldRun(BuildContext context) =>
      widget.active && !MediaQuery.disableAnimationsOf(context);

  void _play(BuildContext context) {
    if (!_shouldRun(context)) {
      if (_lap.isAnimating) _lap.stop();
      return;
    }
    if (!_hasPlayed) {
      _hasPlayed = true;
      _lap.forward();
    }
  }

  /// Back to the start and round again, for a [NexBorderBeam.token] that has
  /// changed while the last run was still going.
  void _replay(BuildContext context) {
    _lap.stop();
    _lap.value = 0;
    _hasPlayed = false;
    _play(context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play(context);
  }

  @override
  void didUpdateWidget(NexBorderBeam old) {
    super.didUpdateWidget(old);
    if (widget.period != old.period || widget.laps != old.laps) {
      _lap.duration = widget.period * widget.laps;
    }
    if (widget.token != old.token || (widget.active && !old.active)) {
      _replay(context);
    } else {
      _play(context);
    }
  }

  @override
  void dispose() {
    _lap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Out at rest, and switched off, the light still keeps its place in the
    // tree: returning the bare child would move the card's contents in and
    // out of the stack below, and remount them. A brief that should
    // cross-fade to its new words lost the old ones on the spot — and, as
    // the brief's light is switched off when it folds, folding and opening
    // it rebuilt the whole card, so its size animation started from nothing
    // and both were cuts (2.8.2).
    final lit = widget.active && (!widget.restsUnlit || _lap.isAnimating);
    // Keep the animated light in its own repaint boundary. Wrapping the
    // entire child isolated its BackdropFilter too: when the recap re-entered
    // the viewport its glass sampled an empty layer before the page appeared,
    // so its colour changed a moment after the card came into view.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _lap,
                builder: (context, _) => !lit
                    ? const SizedBox.shrink()
                    : CustomPaint(
                        painter: _BeamPainter(
                          turn: _lap.value * widget.laps,
                          opacity: widget.restsUnlit
                              ? Curves.easeInOut.transform(
                                  ((1 - _lap.value) *
                                          (widget.period * widget.laps)
                                              .inMilliseconds /
                                          NexMotion.slow.inMilliseconds)
                                      .clamp(0.0, 1.0),
                                )
                              : 1,
                          borderRadius: widget.borderRadius,
                          colors: widget.colors,
                          thickness: widget.thickness,
                          strength: widget.strength.clamp(0.0, 1.0),
                          showGlow: widget.showGlow,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BeamPainter extends CustomPainter {
  const _BeamPainter({
    required this.turn,
    required this.opacity,
    required this.borderRadius,
    required this.colors,
    required this.thickness,
    required this.strength,
    required this.showGlow,
  });

  final double turn;
  final double opacity;
  final BorderRadius borderRadius;
  final List<Color> colors;
  final double thickness;
  final double strength;
  final bool showGlow;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = Offset.zero & size;
    // Inset by half the stroke, so the line sits *on* the edge rather than
    // straddling it and being clipped in half by whatever is above.
    final shape = borderRadius.toRRect(area).deflate(thickness / 2);

    Shader sweep(double alpha) => SweepGradient(
      colors: [
        for (final c in colors) c.withValues(alpha: c.a * alpha * opacity),
      ],
      transform: GradientRotation(turn * 2 * math.pi),
    ).createShader(area);

    // The glow first, wide and soft, then the line over it. Drawn as two
    // strokes rather than one blurred one: a blur alone has no core, and a
    // core alone has no light.
    if (showGlow) {
      canvas.drawRRect(
        shape,
        Paint()
          ..shader = sweep(0.55 * strength)
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness + 3.5 * strength
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 + 3 * strength),
      );
    }
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = sweep(0.35 + 0.65 * strength)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness,
    );
  }

  @override
  bool shouldRepaint(_BeamPainter old) =>
      old.turn != turn ||
      old.opacity != opacity ||
      old.strength != strength ||
      old.thickness != thickness ||
      old.showGlow != showGlow ||
      old.borderRadius != borderRadius ||
      !listEquals(old.colors, colors);
}
