part of 'recurring_calendar.dart';

/// The heading stays anchored while its date and grid move at different speeds.
class _PlanPeriodHeading extends StatelessWidget {
  const _PlanPeriodHeading({required this.title, required this.today});

  final Widget title;
  final Widget today;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ornament =
        !context.nexVisualStyle.minimal && !MediaQuery.highContrastOf(context);
    return ColoredBox(
      color: Color.alphaBlend(
        scheme.primaryContainer.withValues(alpha: 0.55),
        scheme.surfaceContainerLow,
      ),
      child: Stack(
        children: [
          if (ornament)
            Positioned.fill(
              child: CustomPaint(
                painter: _PlanDial(scheme.primary, Directionality.of(context)),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
            ),
            child: Row(
              children: [
                Expanded(child: title),
                today,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Engraved rings and ticks suggest a time dial behind the period controls.
class _PlanDial extends CustomPainter {
  const _PlanDial(this.color, this.direction);

  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final rtl = direction == TextDirection.rtl;
    final center = Offset(rtl ? 0 : size.width, 0);
    final ink = Paint()
      ..color = color.withValues(alpha: 0.17)
      ..style = PaintingStyle.stroke;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final radius in const [56.0, 72.0, 96.0, 120.0, 144.0]) {
      canvas.drawCircle(center, radius, ink);
    }
    ink.color = color.withValues(alpha: 0.34);
    canvas.drawLine(
      Offset(center.dx + (rtl ? 113 : -113), 40),
      Offset(center.dx + (rtl ? 136 : -136), 48),
      ink,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PlanDial oldDelegate) =>
      color != oldDelegate.color || direction != oldDelegate.direction;
}

/// An incoming page uses a short paint-only move. Keeping only the current
/// content leaves buttons and semantics usable even during rapid navigation.
class _PlanArrival extends StatelessWidget {
  const _PlanArrival({
    super.key,
    required this.direction,
    required this.distance,
    required this.duration,
    required this.child,
  });

  final int direction;
  final double distance;
  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final time = NexMotion.of(context, duration);
    if (time == Duration.zero || direction == 0) return child;
    final sign = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 1, end: 0),
        duration: time,
        curve: NexMotion.curve,
        child: child,
        builder: (context, remaining, child) => Transform.translate(
          offset: Offset(sign * direction * distance * remaining, 0),
          child: Opacity(opacity: 1 - 0.45 * remaining, child: child),
        ),
      ),
    );
  }
}
