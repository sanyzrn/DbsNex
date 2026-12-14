import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/timeline_shelves.dart';

enum HomeMenuAction { profile, vault, settings, layout }

PopupMenuEntry<HomeMenuAction> homeMenuDivider() =>
    NexMenuControls<HomeMenuAction>(
      height: NexSpacing.sm,
      child: Builder(
        builder: (context) => Divider(
          height: NexSpacing.sm,
          thickness: 0.5,
          indent: NexSpacing.md,
          endIndent: NexSpacing.md,
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: 0.5),
        ),
      ),
    );

/// Live shortcuts use the same preferences as Appearance and Home layout.
class HomeLayoutMenu extends StatelessWidget {
  const HomeLayoutMenu({super.key, required this.preferences});

  static const height = nexMinTapTarget * 3 + NexSpacing.xs * 2 + NexSpacing.sm;

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(
          NexSpacing.sm,
          0,
          NexSpacing.sm,
          NexSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _choiceRow(
              'view',
              index: preferences.timelineGrid ? 1 : 0,
              choices: [
                for (final grid in [false, true])
                  (
                    key: grid ? 'view-grid' : 'view-list',
                    icon: grid
                        ? Icons.grid_view_rounded
                        : Icons.view_agenda_outlined,
                    label: grid ? l.timelineViewGrid : l.timelineViewList,
                    set: () => preferences.setTimelineGrid(grid),
                  ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            _choiceRow(
              'density',
              index: preferences.cardDensity.index,
              choices: [
                for (final density in NexCardDensity.values)
                  (
                    key: 'density-${density.name}',
                    icon: switch (density) {
                      NexCardDensity.compact => Icons.density_small,
                      NexCardDensity.standard => Icons.density_medium,
                      NexCardDensity.readable => Icons.density_large,
                    },
                    label: switch (density) {
                      NexCardDensity.compact => l.cardDensityCompact,
                      NexCardDensity.standard => l.cardDensityStandard,
                      NexCardDensity.readable => l.cardDensityReadable,
                    },
                    set: () => preferences.setCardDensity(density),
                  ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            _choiceRow(
              'arrange',
              index: preferences.timelineArrangement.index,
              choices: [
                for (final by in NexTimelineArrangement.values)
                  (
                    key: 'arrange-${by.name}',
                    icon: switch (by) {
                      NexTimelineArrangement.time => Icons.schedule_rounded,
                      NexTimelineArrangement.type => Icons.category_outlined,
                      NexTimelineArrangement.tag => Icons.sell_outlined,
                    },
                    label: switch (by) {
                      NexTimelineArrangement.time => l.timelineArrangeTime,
                      NexTimelineArrangement.type => l.timelineArrangeType,
                      NexTimelineArrangement.tag => l.timelineArrangeTag,
                    },
                    set: () => preferences.setTimelineArrangement(by),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _choiceRow(
    String row, {
    required int index,
    required List<
      ({String key, IconData icon, String label, Future<void> Function() set})
    >
    choices,
  }) => Builder(
    builder: (context) {
      final visualIndex = Directionality.of(context) == TextDirection.rtl
          ? choices.length - 1 - index
          : index;
      final target = Rect.fromLTRB(visualIndex + 0.5, 0, visualIndex + 0.5, 0);
      final colors = Theme.of(context).colorScheme;
      final highContrast = MediaQuery.highContrastOf(context);
      final minimal = context.nexVisualStyle.minimal;
      return Container(
        height: nexMinTapTarget,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(NexRadius.lg)),
          color: colors.surfaceContainerHighest.withValues(alpha: 0.68),
          // Use a foreground border so it never shrinks the 48dp tap targets.
        ),
        foregroundDecoration: minimal && !highContrast
            ? null
            : BoxDecoration(
                borderRadius: const BorderRadius.all(
                  Radius.circular(NexRadius.lg),
                ),
                border: Border.all(
                  color: highContrast
                      ? colors.outline
                      : colors.outlineVariant.withValues(alpha: 0.62),
                ),
              ),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: TweenAnimationBuilder<Rect?>(
                  tween: _StickyIndicatorTween(end: target),
                  duration: NexMotion.of(context, NexMotion.standard),
                  builder: (context, edges, _) => CustomPaint(
                    key: ValueKey('home-menu-indicator-$row'),
                    painter: _IndicatorPainter(
                      edges!,
                      choices.length,
                      colors.primary.withValues(
                        alpha: highContrast ? 0.25 : 0.18,
                      ),
                      colors.primary.withValues(alpha: highContrast ? 1 : 0.42),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, choice) in choices.indexed)
                  Expanded(
                    child: IconButton(
                      key: ValueKey('home-menu-${choice.key}'),
                      tooltip: choice.label,
                      isSelected: i == index,
                      color: i == index
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      icon: Icon(choice.icon, size: NexSpacing.lg),
                      selectedIcon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(choice.icon, size: NexSpacing.lg),
                          PositionedDirectional(
                            top: -NexSpacing.xs,
                            end: -NexSpacing.sm,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox.square(
                                dimension: NexSpacing.xs,
                              ),
                            ),
                          ),
                        ],
                      ),
                      onPressed: () {
                        if (i == index) return;
                        nexTick();
                        unawaited(choice.set());
                      },
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _IndicatorPainter extends CustomPainter {
  const _IndicatorPainter(this.edges, this.count, this.fill, this.outline);

  // Horizontal edges in slots; the painter scales them to the menu's width.
  final Rect edges;
  final int count;
  final Color fill;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / count;
    const inset = NexSpacing.xs;
    final halfWidth = math.max(0.0, slot / 2 - inset);
    final rect = Rect.fromLTRB(
      edges.left * slot - halfWidth,
      inset,
      edges.right * slot + halfWidth,
      size.height - inset,
    );
    if (rect.isEmpty) return;
    final pill = RRect.fromRectAndRadius(
      rect,
      Radius.circular(NexRadius.inside(NexRadius.lg, inset)),
    );
    canvas.drawRRect(pill, Paint()..color = fill);
    canvas.drawRRect(
      pill,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_IndicatorPainter oldDelegate) =>
      oldDelegate.edges != edges ||
      oldDelegate.count != count ||
      oldDelegate.fill != fill ||
      oldDelegate.outline != outline;
}

/// Lead with the near edge, then pull the trailing edge into place. A single
/// pill stretches and settles, even when the user taps again mid-flight.
class _StickyIndicatorTween extends RectTween {
  _StickyIndicatorTween({required super.end});

  @override
  Rect? lerp(double t) {
    final from = begin;
    final to = end;
    if (from == null || to == null) return super.lerp(t);
    final lead = NexMotion.curve.transform(t);
    final trail = NexMotion.moveCurve.transform(t);
    final rightward = to.center.dx >= from.center.dx;
    return Rect.fromLTRB(
      lerpDouble(from.left, to.left, rightward ? trail : lead)!,
      lerpDouble(from.top, to.top, t)!,
      lerpDouble(from.right, to.right, rightward ? lead : trail)!,
      lerpDouble(from.bottom, to.bottom, t)!,
    );
  }
}
