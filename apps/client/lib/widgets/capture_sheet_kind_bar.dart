part of 'capture_sheet.dart';

/// What is being captured, chosen at the top of the sheet.
///
/// One painted capsule follows the selected kind. The chips still take their
/// natural widths and wrap at large text sizes; moving the capsule never
/// relays out those targets or the editor.
class _KindBar extends StatefulWidget {
  const _KindBar({
    required this.shown,
    required this.recording,
    required this.hasPhotos,
    required this.onSelect,
  });

  final CaptureKind shown;
  final bool recording;
  final bool hasPhotos;
  final ValueChanged<CaptureKind> onSelect;

  static const _order = [
    CaptureKind.note,
    CaptureKind.checklist,
    CaptureKind.link,
    CaptureKind.code,
  ];

  @override
  State<_KindBar> createState() => _KindBarState();
}

class _KindBarState extends State<_KindBar>
    with SingleTickerProviderStateMixin {
  final _layoutKey = GlobalKey();
  final _capsules = {for (final kind in _KindBar._order) kind: GlobalKey()};
  final _geometry = _KindMarkerGeometry();
  late final _motion = AnimationController(
    vsync: this,
    value: 1,
    duration: NexMotion.pop,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.duration = NexMotion.of(context, NexMotion.pop);
    if (_motion.duration == Duration.zero) _motion.value = 1;
  }

  @override
  void didUpdateWidget(covariant _KindBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shown == widget.shown) return;
    // Rapid choices continue from the shape actually visible, not the
    // previous destination, so a new tap cannot jump the marker.
    _geometry
      ..from = _geometry.current
      ..fromColor = _geometry.currentColor;
    if (_motion.duration == Duration.zero || _geometry.from == null) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: AppLocalizations.of(context).captureKinds,
    child: Stack(
      key: _layoutKey,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            key: const ValueKey('capture-kind-marker'),
            child: IgnorePointer(
              child: CustomPaint(
                painter: _KindSelectionPainter(
                  layoutKey: _layoutKey,
                  targetKey: _capsules[widget.shown],
                  color: nexNoteTypeTint(
                    _wire(widget.shown),
                    Theme.of(context).colorScheme,
                  ).withValues(alpha: 0.16),
                  motion: _motion,
                  geometry: _geometry,
                ),
              ),
            ),
          ),
        ),
        // Keep every capture kind visible at larger text sizes.
        Wrap(
          children: [
            for (final kind in _KindBar._order)
              _KindChip(
                kind: kind,
                capsuleKey: _capsules[kind]!,
                selected: kind == widget.shown,
                // While recording, only the recorder's own buttons decide.
                enabled:
                    !widget.recording &&
                    !(widget.hasPhotos && kind == CaptureKind.checklist),
                onTap: () => widget.onSelect(kind),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Last painted geometry is kept across painter updates so an interrupted
/// movement retargets from the current capsule.
class _KindMarkerGeometry {
  Rect? from;
  Rect? current;
  Color? fromColor;
  Color? currentColor;
}

class _KindSelectionPainter extends CustomPainter {
  _KindSelectionPainter({
    required this.layoutKey,
    required this.targetKey,
    required this.color,
    required this.motion,
    required this.geometry,
  }) : super(repaint: motion);

  final GlobalKey layoutKey;
  final GlobalKey? targetKey;
  final Color color;
  final Animation<double> motion;
  final _KindMarkerGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = layoutKey.currentContext?.findRenderObject();
    final selected = targetKey?.currentContext?.findRenderObject();
    if (layout is! RenderBox ||
        selected is! RenderBox ||
        !layout.attached ||
        !selected.attached ||
        !selected.hasSize) {
      return;
    }
    // Read the current bounds from the already-laid-out capsule. This works
    // for unequal chip widths, wraps and RTL without laying out a second row.
    final target =
        selected.localToGlobal(Offset.zero, ancestor: layout) & selected.size;
    final t = NexMotion.moveCurve.transform(motion.value);
    final from = geometry.from ?? target;
    var rect = Rect.lerp(from, target, t)!;
    final tint = Color.lerp(geometry.fromColor ?? color, color, t)!;
    // Same stretch as Home's layout shortcuts: the leading and trailing
    // edges pull apart through the middle of the move, then settle. Across
    // wrapped rows, move without horizontal stretching.
    if (t > 0 && t < 1 && (from.center.dy - target.center.dy).abs() < 1) {
      final pull = t * (1 - t);
      final left = (from.left - target.left).abs() * pull;
      final right = (from.right - target.right).abs() * pull;
      final squeeze = math.min(rect.height * 0.12, (left + right) * 0.1);
      rect = Rect.fromLTRB(
        math.max(0, rect.left - left),
        rect.top + squeeze,
        math.min(size.width, rect.right + right),
        rect.bottom - squeeze,
      );
    }
    // If the screen changes width, orientation or text size in flight, the
    // old measured rectangle can be outside today's wrap. Keep the marker
    // within the bar rather than letting it paint over the composer.
    rect = rect.intersect(Offset.zero & size);
    if (rect.isEmpty) return;
    geometry
      ..current = rect
      ..currentColor = tint;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()..color = tint,
    );
  }

  @override
  // A fresh painter arrives on bar rebuilds, never on animation ticks. Even
  // an unchanged selection may have new bounds after a text-size change.
  bool shouldRepaint(_KindSelectionPainter oldDelegate) => true;
}

class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.kind,
    required this.capsuleKey,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final CaptureKind kind;
  final Key capsuleKey;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tint = nexNoteTypeTint(_wire(kind), scheme);
    final label = _kindLabel(AppLocalizations.of(context), kind);
    return Semantics(
      selected: selected,
      button: true,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The empty margin remains tappable, with the same tap feedback.
          // Only the visible capsule below owns ink and keyboard activation.
          onTap: enabled
              ? () {
                  unawaited(Feedback.forTap(context));
                  onTap();
                }
              : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: nexMinTapTarget,
              minHeight: nexMinTapTarget,
            ),
            child: Center(
              widthFactor: 1,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: selected ? 1 : 0),
                duration: NexMotion.of(context, NexMotion.morph),
                curve: NexMotion.moveCurve,
                builder: (context, t, _) {
                  final glyph = Color.lerp(
                    scheme.onSurfaceVariant,
                    tint,
                    t,
                  )!.withValues(alpha: enabled ? 1 : 0.38);
                  return Material(
                    key: capsuleKey,
                    type: MaterialType.transparency,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: enabled ? onTap : null,
                      customBorder: const StadiumBorder(),
                      // The outer target owns the full accessible tap area.
                      excludeFromSemantics: true,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: NexSpacing.sm + NexSpacing.xs,
                          vertical: NexSpacing.sm,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_kindIcon(kind), size: 20, color: glyph),
                            const SizedBox(width: NexSpacing.xs),
                            Flexible(
                              child: ExcludeSemantics(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: scheme.onSurface.withValues(
                                      alpha: enabled ? 1 : 0.38,
                                    ),
                                    // One weight for every chip: a bolder selected
                                    // label was wider, so the row jumped sideways the
                                    // instant a kind was tapped while its colour was
                                    // still fading in.
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
