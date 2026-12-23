part of '../timeline_screen.dart';

/// Keeps the filter row under the app bar while the cards scroll past it.
class _FilterRowHeader extends SliverPersistentHeaderDelegate {
  const _FilterRowHeader({
    required this.child,
    required this.visible,
    required this.extent,
    this.below,
    this.lineKey,
    this.roundPinnedEdge = false,
    this.cardInset = NexSpacing.md,
    this.cardRadius = NexRadius.lg,
  });

  final Widget child;

  /// Hung under the row, over the cards: the sticky day. Painted by this
  /// pinned header, which the viewport paints after the list, so it sits on
  /// top of whatever is scrolling past.
  final Widget? below;

  /// On the row's own box, so the sticky day can find where the row ends.
  final Key? lineKey;
  final bool roundPinnedEdge;
  final double cardInset;
  final double cardRadius;

  static const _belowHeight = 44.0;

  /// Searching hides it, by collapsing rather than by leaving the sliver list.
  final bool visible;

  // The row's own height: a 48px target plus the padding TagFilterRow carries.
  final double extent;

  @override
  double get minExtent => visible ? extent : 0;

  @override
  double get maxExtent => visible ? extent : 0;

  /// Let the page background continue beneath the resting row. Only the
  /// pinned row needs a solid backing to keep scrolled notes from showing.
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final coversContent = visible && (overlaps || shrinkOffset > 0);
    final surface = Theme.of(context).colorScheme.surface;
    return Stack(
      key: lineKey,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: _row(surface, coversContent)),
        if (roundPinnedEdge && coversContent)
          Positioned(
            left: 0,
            right: 0,
            top: extent,
            height: cardRadius + NexRadius.xs,
            child: IgnorePointer(
              child: CustomPaint(
                key: const ValueKey('pinned-tag-edge'),
                painter: _PinnedTagEdgePainter(surface, cardInset, cardRadius),
              ),
            ),
          ),
        // A fixed box, so the chip's own relayout — a longer date, a
        // shorter one — stops at it. Otherwise it reached this header,
        // and a pinned header rebuilds its content whenever it relays out.
        if (visible && below != null)
          Positioned(
            left: 0,
            right: 0,
            top: extent,
            height: _belowHeight,
            child: below!,
          ),
      ],
    );
  }

  Widget _row(Color surface, bool coversContent) => DecoratedBox(
    key: const ValueKey('filter-header-background'),
    decoration: BoxDecoration(
      color: roundPinnedEdge && coversContent ? surface : null,
      // Preserve the original hairline for the layout without a tag row.
      gradient: roundPinnedEdge
          ? null
          : LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: coversContent
                  ? [surface, surface.withValues(alpha: 0)]
                  : [Colors.transparent, Colors.transparent],
              stops: const [0.6, 1],
            ),
    ),
    // Filling the extent, not sized to the row. The extent is worked out
    // from the text size, and at the largest sizes the row itself stops
    // growing sooner; a header painted shorter than it lays out is an
    // invalid sliver, which took the whole timeline down.
    // At the start, level with the cards and the greeting above. Centred,
    // a row holding only "All" and the filter button floated in the
    // middle of the screen with nothing to line up with.
    child: SizedBox.expand(
      child: Align(alignment: AlignmentDirectional.topStart, child: child),
    ),
  );

  /// Always, and for the same reason as [SearchFieldHeader].
  ///
  /// This one happened to rebuild anyway, because `child` is a fresh
  /// `TagFilterRow` on every build and the comparison is by identity — so it
  /// escaped the stale-theme bug by accident rather than by design. Relying on
  /// that is relying on a widget never gaining an `operator ==`.
  @override
  bool shouldRebuild(_FilterRowHeader old) => true;
}

/// Paint only the two corners outside the rounded opening. The centre stays
/// transparent. This mask moves with the header, never with individual cards,
/// and does not change the pinned extent or the scrollable hit area.
class _PinnedTagEdgePainter extends CustomPainter {
  const _PinnedTagEdgePainter(this.color, this.inset, this.radius);

  final Color color;
  final double inset;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(
        nexScrollOpening(
          size,
          cardInset: inset,
          cardRadius: radius,
          bottom: false,
        ),
        Offset.zero,
      );
    canvas.drawPath(mask, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinnedTagEdgePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.inset != inset ||
      oldDelegate.radius != radius;
}

/// What the filter sheet came back with.
///
/// Wrapped rather than returned bare so that "All" survives the trip back
/// through `Navigator.pop`, which cannot distinguish a null result from a
/// dismissal — and sealed because the sheet now answers on two axes, and a
/// switch over it is what keeps a third from being forgotten at the call
/// site.
sealed class _FilterChoice {
  const _FilterChoice();
}

class _TypeChoice extends _FilterChoice {
  const _TypeChoice(this.type, {this.code = false});
  final NoteType? type;
  final bool code;
}

class _ReminderChoice extends _FilterChoice {
  const _ReminderChoice({required this.only});
  final bool only;
}

class _SavedViewChoice extends _FilterChoice {
  const _SavedViewChoice(this.view);
  final SavedFilterView view;
}

class _ClearFiltersChoice extends _FilterChoice {
  const _ClearFiltersChoice();
}

/// The mockup's leading icon button on the filter row.
///
/// Carries its selected state whenever anything in the sheet behind it is
/// filtering, so an active filter is visible without opening it.
class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.active,
    required this.onPressed,
    this.round = false,
    this.inField = false,
    this.buttonKey,
    this.shadows,
    this.ink,
    this.enabled = true,
  });

  /// A circle the search field's height, for its place beside the field;
  /// otherwise a chip the tag pills' height, for the head of their row.
  final bool round;

  /// A bare glyph inside the search field's own end, for a home screen with
  /// no tag row to head: the field is already the surface.
  final bool inField;

  /// Whether anything in the sheet is narrowing the timeline — a content
  /// type, the reminder filter, or both. A bool rather than the selection
  /// itself: what this button draws is "something is on", and it should not
  /// have to grow a parameter every time the sheet gains an axis.
  final bool active;

  final VoidCallback onPressed;

  final Key? buttonKey;
  final List<Shadow>? shadows;
  final Color? ink;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (inField) {
      final scheme = Theme.of(context).colorScheme;
      return IconButton(
        key: buttonKey ?? const ValueKey('home-filter-in-field'),
        tooltip: AppLocalizations.of(context).filters,
        iconSize: 20,
        isSelected: active,
        onPressed: enabled ? onPressed : null,
        icon: Icon(
          Icons.tune,
          color: ink ?? scheme.onSurfaceVariant,
          shadows: shadows,
        ),
        selectedIcon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Icons.tune, color: scheme.primary, shadows: shadows),
            // The same dot the search's own filters wear: something is
            // narrowing the list, said without opening the sheet.
            PositionedDirectional(
              end: -2,
              top: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (!round) {
      return NexTagFilterButton(
        label: AppLocalizations.of(context).filters,
        selected: active,
        onTap: onPressed,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final button = NexTappable(
      onTap: onPressed,
      selected: active,
      semanticLabel: AppLocalizations.of(context).filters,
      shape: const CircleBorder(),
      child: Material(
        color: active
            ? scheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        shape: CircleBorder(
          side: active && !context.nexVisualStyle.minimal
              ? BorderSide(color: scheme.primary)
              : BorderSide.none,
        ),
        child: SizedBox.square(
          dimension: nexMinTapTarget,
          child: Icon(
            Icons.tune,
            size: 20,
            color: active ? scheme.primary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
    if (active) return button;
    // At rest it wears the search field's surface and edge, in every look:
    // as a bare fill it had no edge beside the field's hairline, and in the
    // glass look it was the one flat disc on a row of glass.
    return NexGlassSurface(
      blur: false,
      showShadow: false,
      borderRadius: BorderRadius.circular(NexRadius.pill),
      fallbackColor: scheme.surfaceContainerLowest,
      child: button,
    );
  }
}

/// Shown when a filter matches nothing.
///
/// Distinct from [EmptyTimeline], which promises the library keeps whatever you
/// put in it — a promise that would read as a lie next to notes the filter is
/// merely hiding.
class _FilteredEmpty extends StatelessWidget {
  const _FilteredEmpty({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        nexDockClearance(context),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_list_off,
              size: 36,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: NexSpacing.sm + NexSpacing.xs),
            // "No notes" was a lie: the library has notes, the filters are
            // what hides them. Search already had the honest sentence; the
            // timeline's filter-empty now uses it too.
            Text(
              l10n.filteredEmpty,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: NexSpacing.xs),
            TextButton(onPressed: onClear, child: Text(l10n.clearFilters)),
          ],
        ),
      ),
    );
  }
}

/// The fade behind the bottom bar.
///
/// Three stops rather than two. A straight ramp from black to nothing puts
/// its colour across the middle of the band, which is exactly where the last
/// note card sits; weighting it to the bottom leaves the cards alone.
class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    final base = context.nexVisualStyle.baseColor;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // A near-opaque page tone masks stray text under the dock but retains the
    // chosen background's hue. In light mode a black scrim looked like dirt on
    // the warm page, particularly with Comfort Mode enabled.
    final ceiling = dark ? 0.90 : 0.84;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            base.withValues(alpha: ceiling),
            base.withValues(alpha: ceiling * 0.55),
            base.withValues(alpha: ceiling * 0.18),
            base.withValues(alpha: 0),
          ],
          // Four stops let the tail disappear without a visible line across
          // a card still scrolling behind it.
          stops: const [0, 0.3, 0.62, 1],
        ),
      ),
    );
  }
}
