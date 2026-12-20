part of 'nex_banner.dart';

/// The front notice, one readable preview and a text-free edge. Only
/// during handoff do we need to lay out the next preview behind them.
class _BannerDeckFlow extends FlowDelegate {
  _BannerDeckFlow({
    required this.animation,
    required this.leaving,
    required this.exitFrom,
    required this.keepEdge,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final bool leaving;
  final double exitFrom;
  final bool keepEdge;

  static const _previewScale = .83;
  static const _edgeScale = .67;
  static const _gap = 15.0;
  static const _edgeGap = (NexSpacing.sm + NexSpacing.xs) / 2;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    return BoxConstraints(
      minWidth: math.min(140, constraints.maxWidth),
      maxWidth: math.min(480, constraints.maxWidth),
      maxHeight: constraints.maxHeight,
    );
  }

  @override
  void paintChildren(FlowPaintingContext context) {
    final count = context.childCount;
    final front = context.getChildSize(0)!;
    final progress = !leaving
        ? 0.0
        : exitFrom <= 0
        ? 1.0
        : NexMotion.moveCurve.transform(
            (1 - animation.value / exitFrom).clamp(0.0, 1.0),
          );
    void paint(int i, double y, double scale, double opacity, {double? width}) {
      final size = context.getChildSize(i)!;
      final w = width ?? size.width * scale;
      if (size.width == 0 || opacity == 0) return;
      context.paintChild(
        i,
        opacity: opacity,
        transform: Matrix4.diagonal3Values(w / size.width, scale, 1)
          ..setEntry(0, 3, (context.size.width - w) / 2)
          ..setEntry(1, 3, y),
      );
    }

    final distance = front.height + _gap;
    final arrival = leaving ? 1.0 : animation.value;
    if (count > 1) {
      final preview = context.getChildSize(1)!;
      final y = distance * (1 - progress);
      final scale = ui.lerpDouble(_previewScale, 1, progress)!;
      if (count > 2) {
        final next = count > 3 ? context.getChildSize(3) : null;
        final edgeY = distance + preview.height * _previewScale + _edgeGap;
        final nextY = preview.height + _gap;
        // Fade the old edge before the incoming text crosses it. If more
        // notices are waiting, their edge follows below the new preview.
        if (progress < .25) {
          paint(
            2,
            edgeY,
            1,
            .24 * arrival * (1 - 4 * progress),
            width: preview.width * _edgeScale,
          );
        }
        if (next != null) {
          final top = ui.lerpDouble(edgeY, nextY, progress)!;
          final nextScale = ui.lerpDouble(_edgeScale, _previewScale, progress)!;
          if (keepEdge && progress > .5) {
            paint(
              2,
              top + next.height * nextScale + _edgeGap,
              1,
              .24 * (2 * progress - 1),
              width: next.width * _edgeScale,
            );
          }
          paint(3, top, nextScale, .61 * progress);
        }
      }
      paint(1, y, scale, ui.lerpDouble(.61, 1, progress)! * arrival);
    }
    paint(0, count > 1 ? -distance * progress : 0, 1, 1);
  }

  @override
  bool shouldRepaint(_BannerDeckFlow oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.leaving != leaving ||
      oldDelegate.exitFrom != exitFrom ||
      oldDelegate.keepEdge != keepEdge;
}

class _BannerCapsule extends StatelessWidget {
  const _BannerCapsule({
    required this.request,
    required this.pendingCount,
    required this.lift,
    this.motion,
    this.onAction,
    this.live = false,
  });

  final _BannerRequest request;
  final int pendingCount;
  final double lift;
  final Animation<double>? motion;
  final VoidCallback? onAction;
  final bool live;

  static void _inertAction() {}

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // A capsule of its own colour in both themes, the way One UI's pop-ups
    // and the island they grow from are: near-black on a light page, a lifted
    // graphite on a dark one, where black would disappear into the page.
    final capsule = dark ? const Color(0xFF2C2E33) : const Color(0xFF17181B);
    // The capsule is an inverse (dark) surface in both themes, so in Light
    // the accent drawn for the page (inversePrimary, #006DCC) lands at
    // 3.43:1 on the one word that is a button — usually "Undo" (V-02). The
    // accent drawn for dark grounds reads on it everywhere: it is the same
    // token the snackbar's action already uses for the same kind of capsule.
    final accent = dark
        ? scheme.primary
        : theme.snackBarTheme.actionTextColor ?? scheme.inversePrimary;

    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    String digits(int value) =>
        nexDigits('$value', persian: l10n?.localeName == 'fa');
    final message = Semantics(
      liveRegion: live,
      child: Text(
        request.repetitions > 1 && request.group == null
            ? '${request.message} (×${digits(request.repetitions)})'
            : request.message,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final pending = pendingCount;
    final count = pending == 0
        ? null
        : Semantics(
            label: l10n?.bannerPending(pending) ?? '$pending waiting',
            excludeSemantics: true,
            child: Text(
              '+${digits(pending)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: Colors.white70,
              ),
            ),
          );
    final action = request.actionLabel == null
        ? null
        : TextButton(
            key: live ? request.actionKey : null,
            onPressed: onAction ?? _inertAction,
            style: TextButton.styleFrom(
              foregroundColor: accent,
              // Forty-eight tall, the app's own floor ([nexMinTapTarget]):
              // Undo is the most time-critical touch in the app.
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(request.actionLabel!),
          );

    final content = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        10,
        (NexSpacing.sm + NexSpacing.xs) / 2,
        14,
        (NexSpacing.sm + NexSpacing.xs) / 2,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (MediaQuery.textScalerOf(context).scale(1) > 1.4 ||
              constraints.maxWidth < 260) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [message, ?action, ?count],
            );
          }
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Glyph(kind: request.kind, accent: accent),
              const SizedBox(width: 10),
              Flexible(child: message),
              if (count != null) ...[
                const SizedBox(width: NexSpacing.xs),
                count,
              ],
              if (action != null) ...[
                const SizedBox(width: NexSpacing.xs),
                action,
              ],
            ],
          );
        },
      ),
    );

    Widget paint(double t, Widget? child) => CustomPaint(
      painter: _CapsulePainter(
        t: t,
        color: capsule,
        lift: lift,
        hairline: Colors.white.withValues(alpha: dark ? .16 : 0),
      ),
      child: Opacity(opacity: _CapsulePainter.span(t, .3, .65), child: child),
    );

    final animation = motion;
    return animation != null
        ? AnimatedBuilder(
            animation: animation,
            builder: (_, child) => paint(animation.value, child),
            child: content,
          )
        : paint(1, content);
  }
}
