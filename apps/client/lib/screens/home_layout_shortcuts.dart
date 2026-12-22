part of 'home_layout_sheet.dart';

/// Live, icon-only counterparts of the three single-choice rows on Home.
class HomeLayoutShortcuts extends StatelessWidget {
  const HomeLayoutShortcuts({super.key, required this.preferences});

  static const _rows = [
    _LayoutKey.view,
    _LayoutKey.arrange,
    _LayoutKey.density,
  ];
  static const height = nexMinTapTarget * 3;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: preferences,
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.sm + NexSpacing.xs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in _rows)
              _ShortcutRow(
                title: row.caption(l),
                choices: row.choices(preferences, l, context),
              ),
          ],
        ),
      );
    },
  );
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.title, required this.choices});

  final String title;
  final List<_Choice> choices;

  @override
  Widget build(BuildContext context) {
    final index = choices.indexWhere((choice) => choice.active);
    final duration = NexMotion.of(context, NexMotion.pop);
    final scheme = Theme.of(context).colorScheme;
    final direction = Directionality.of(context);
    return SizedBox(
      height: nexMinTapTarget,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: TweenAnimationBuilder<Rect>(
                key: ValueKey(duration),
                tween: _StretchTween(index),
                duration: duration,
                curve: NexMotion.moveCurve,
                builder: (_, rect, _) => CustomPaint(
                  painter: _ShortcutTrack(
                    rect,
                    choices.length,
                    direction,
                    scheme,
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final choice in choices)
                Expanded(
                  child: _ConsoleButton(
                    key: ValueKey('quick-${choice.key}'),
                    label: '$title · ${choice.label}',
                    active: choice.active,
                    sliding: true,
                    onTap: () {
                      if (!choice.active) choice.select();
                    },
                    child: choice.key == 'view-list'
                        ? const Icon(
                            Icons.format_list_bulleted_rounded,
                            size: 20,
                          )
                        : choice.face,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Work in logical cells, so a change of width or direction needs no layout
/// measurement. A second tap retargets from the current stretched rectangle.
class _StretchTween extends Tween<Rect> {
  _StretchTween(int index)
    : super(end: Rect.fromLTWH(index.toDouble(), 0, 1, 1));

  @override
  Rect lerp(double t) {
    final base = Rect.lerp(begin, end, t)!;
    final pull = t * (1 - t);
    return Rect.fromLTRB(
      base.left - (begin!.left - end!.left).abs() * pull,
      0,
      base.right + (begin!.right - end!.right).abs() * pull,
      1,
    );
  }
}

class _ShortcutTrack extends CustomPainter {
  const _ShortcutTrack(this.cell, this.count, this.direction, this.scheme);

  final Rect cell;
  final int count;
  final TextDirection direction;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = NexSpacing.xs;
    const radius = NexRadius.md + inset;
    final track = Rect.fromLTWH(0, inset / 2, size.width, size.height - inset);
    final rail = RRect.fromRectAndRadius(track, const Radius.circular(radius));
    final paint = Paint()..color = scheme.onSurface.withValues(alpha: 0.055);
    canvas.drawRRect(rail, paint);

    final width = track.width / count;
    final start = direction == TextDirection.rtl
        ? count - cell.right
        : cell.left;
    final squeeze = (cell.width - 1) * inset;
    final selection = Rect.fromLTWH(
      start * width,
      track.top + squeeze,
      cell.width * width,
      track.height - 2 * squeeze,
    ).deflate(inset);
    final marker = RRect.fromRectAndRadius(
      selection,
      const Radius.circular(NexRadius.md),
    );
    canvas.drawRRect(marker, paint..color = scheme.primaryContainer);
    canvas.drawRRect(
      marker,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = scheme.primary.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_ShortcutTrack oldDelegate) =>
      cell != oldDelegate.cell ||
      count != oldDelegate.count ||
      direction != oldDelegate.direction ||
      scheme != oldDelegate.scheme;
}
