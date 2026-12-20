part of 'nex_banner.dart';

/// The same capsule is painted at each depth. Two waiting cards are visible
/// at rest; a third waiting card only enters during the handoff.
class _BannerDeckFlow extends FlowDelegate {
  _BannerDeckFlow({
    required this.animation,
    required this.leaving,
    required this.exitFrom,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final bool leaving;
  final double exitFrom;

  static const _scale = [1.0, .83, .67, .57];
  static const _opacity = [1.0, .61, .24, 0.0];
  static const _gapAfter = [15.0, 23.0, 27.0];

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
    final size = List.generate(count, (i) => context.getChildSize(i)!);
    final oldY = List.filled(count, 0.0);
    final newY = List.filled(count, 0.0);
    for (var i = 1; i < count; i++) {
      oldY[i] =
          oldY[i - 1] + size[i - 1].height * _scale[i - 1] + _gapAfter[i - 1];
      if (i > 1) {
        newY[i] =
            newY[i - 1] + size[i - 1].height * _scale[i - 2] + _gapAfter[i - 2];
      }
    }
    final progress = !leaving
        ? 0.0
        : exitFrom <= 0
        ? 1.0
        : NexMotion.moveCurve.transform(
            (1 - animation.value / exitFrom).clamp(0.0, 1.0),
          );
    // Backmost first so the moving capsule never paints over the one exiting.
    for (var i = count - 1; i >= 0; i--) {
      final depth = math.max(0, i - 1);
      final scale = ui.lerpDouble(_scale[i], _scale[depth], progress)!;
      final opacity = i == 0
          ? 1.0
          : leaving
          ? ui.lerpDouble(_opacity[i], _opacity[depth], progress)!
          : _opacity[i] * animation.value;
      final y = i == 0 && count > 1
          // Clear the front slot as its successor moves in; they travel
          // together instead of one becoming a cover over the other.
          ? -oldY[1] * progress
          : ui.lerpDouble(oldY[i], newY[i], progress)!;
      context.paintChild(
        i,
        opacity: opacity,
        transform: Matrix4.diagonal3Values(scale, scale, 1)
          ..setEntry(0, 3, (context.size.width - size[i].width * scale) / 2)
          ..setEntry(1, 3, y),
      );
    }
  }

  @override
  bool shouldRepaint(_BannerDeckFlow oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.leaving != leaving ||
      oldDelegate.exitFrom != exitFrom;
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
