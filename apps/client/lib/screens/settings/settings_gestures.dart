part of '../settings_sheet.dart';

/// The FR-2.7 swipe mapping, picked where it is shown.
///
/// It used to be a row that opened a sheet with two rows, each of which
/// opened a list — three taps and two sheets stacked to change one edge, and
/// the answer to "what does that swipe do" hidden behind all of them. Seven
/// actions fit as chips under each edge, so the choice is now one tap on the
/// page itself, and a small note at the top shows both panels in the colours
/// the timeline will draw them — the two edges read as one picture rather than
/// as two settings.
class _SwipeMapping extends StatelessWidget {
  const _SwipeMapping({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final leading = preferences.leadingAction;
    final trailing = preferences.trailingAction;
    // The arrow shows which way the finger travels. `Icons.arrow_forward` and
    // `Icons.arrow_back` are `matchTextDirection`, so the framework already
    // turns "forward" into a leftward arrow in Persian; swapping them here as
    // well would flip it twice.
    return Padding(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.swipeActions, style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.swipeListViewHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          _SwipePreview(leading: leading, trailing: trailing),
          const SizedBox(height: NexSpacing.md),
          _EdgeChoices(
            edge: 'leading',
            arrow: Icons.arrow_forward,
            label: l10n.swipeLeading,
            current: leading,
            onPick: (action) => unawaited(
              preferences.setSwipeAction(isLeading: true, action: action),
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          _EdgeChoices(
            edge: 'trailing',
            arrow: Icons.arrow_back,
            label: l10n.swipeTrailing,
            current: trailing,
            onPick: (action) => unawaited(
              preferences.setSwipeAction(isLeading: false, action: action),
            ),
          ),
        ],
      ),
    );
  }
}

/// A note as the timeline draws it, with both edges' panels showing.
///
/// A [Row] lays out from the start of the reading direction, so the leading
/// panel lands on the left in English and on the right in Persian — the side
/// a swipe from that edge really uncovers.
class _SwipePreview extends StatelessWidget {
  const _SwipePreview({required this.leading, required this.trailing});

  final SwipeAction leading;
  final SwipeAction trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget line(double widthFactor) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: Container(
        height: 6,
        decoration: BoxDecoration(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(NexRadius.sm),
        ),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(NexRadius.md),
        child: SizedBox(
          height: 56,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PreviewPanel(action: leading),
              Expanded(
                child: Container(
                  color: scheme.surfaceContainerLow,
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.md,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [line(0.8), const SizedBox(height: 8), line(0.5)],
                  ),
                ),
              ),
              _PreviewPanel(action: trailing),
            ],
          ),
        ),
      ),
    );
  }
}

/// One edge's panel in [_SwipePreview]; an edge bound to nothing has none.
class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.action});

  final SwipeAction action;

  @override
  Widget build(BuildContext context) {
    final color = _swipeColor(context, action);
    final none = action == SwipeAction.none;
    return AnimatedContainer(
      duration: NexMotion.of(context, NexMotion.standard),
      curve: NexMotion.curve,
      width: none ? 24 : 64,
      color: none ? color.withValues(alpha: 0.12) : color,
      alignment: Alignment.center,
      child: none
          ? null
          : Icon(nexSwipeActionIcon(action), size: 22, color: Colors.white),
    );
  }
}

/// One edge: which way the finger goes, every action as a chip, and a line
/// saying what the chosen one does — because "Pin" and "Share" explain
/// themselves and "Ask" does not.
class _EdgeChoices extends StatelessWidget {
  const _EdgeChoices({
    required this.edge,
    required this.arrow,
    required this.label,
    required this.current,
    required this.onPick,
  });

  final String edge;
  final IconData arrow;
  final String label;
  final SwipeAction current;
  final ValueChanged<SwipeAction> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(arrow, size: 16, color: theme.colorScheme.secondary),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(color: muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: NexSpacing.xs),
        Wrap(
          spacing: NexSpacing.xs,
          children: [
            for (final action in SwipeAction.values)
              _ActionChip(
                key: ValueKey('swipe-$edge-${action.name}'),
                icon: nexSwipeActionIcon(action),
                label: nexSwipeActionLabel(l10n, action),
                color: _swipeColor(context, action),
                selected: action == current,
                onTap: () => onPick(action),
              ),
          ],
        ),
        AnimatedSwitcher(
          duration: NexMotion.of(context, NexMotion.standard),
          child: Text(
            nexSwipeActionHint(l10n, current),
            key: ValueKey(current),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}

/// A choice drawn in the action's own colour once it is picked.
class _ActionChip extends StatelessWidget {
  const _ActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilterChip(
      selected: selected,
      showCheckmark: false,
      avatar: Icon(
        icon,
        size: 18,
        color: selected ? color : scheme.onSurfaceVariant,
      ),
      label: Text(label),
      selectedColor: color.withValues(alpha: 0.18),
      side: BorderSide(
        color: selected ? color : scheme.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexRadius.md),
      ),
      onSelected: (_) {
        nexTick();
        onTap();
      },
    );
  }
}

/// The colour a swipe action wears in Settings: the panel's own, so the chip
/// and the panel the gesture reveals are recognisably the same thing.
/// [SwipeAction.none] has no panel and no fill, so it borrows the outline.
Color _swipeColor(BuildContext context, SwipeAction action) =>
    nexSwipeSpec(AppLocalizations.of(context), action)?.color ??
    Theme.of(context).colorScheme.outline;

/// Which actions a note's hold menu offers, switched on and off where they
/// are listed rather than on a page of their own.
class _HoldMenuChoices extends StatelessWidget {
  const _HoldMenuChoices({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = preferences.holdMenuActions.toSet();
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.sm,
        NexSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  nexLabel(context, 'Hold menu', 'منوی لمس طولانی'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                nexLabel(
                  context,
                  '${chosen.length} actions',
                  '${chosen.length} گزینه',
                ),
                style: theme.textTheme.labelMedium?.copyWith(color: muted),
              ),
              TextButton(
                onPressed: () => unawaited(
                  preferences.setHoldMenuActions(NexHoldAction.defaults),
                ),
                child: Text(nexLabel(context, 'Reset', 'پیش‌فرض')),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
            child: Text(
              nexLabel(
                context,
                'Choose what appears when you hold a note on the home '
                    'screen. A note only shows the actions it can use — '
                    'Open link on a link, Translate when there is a '
                    'provider to ask.',
                'انتخاب کنید با لمس طولانی یادداشت در صفحهٔ اصلی '
                    'چه گزینه‌هایی ببینید. هر یادداشت فقط گزینه‌های مرتبط '
                    'را نشان می‌دهد؛ مثلاً «باز کردن لینک» فقط برای '
                    'یادداشت‌های پیوندی است.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: NexSpacing.sm),
            child: _HoldPreview(actions: preferences.holdMenuActions),
          ),
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.xs,
            children: [
              for (final action in NexHoldAction.choices)
                _ActionChip(
                  key: ValueKey('hold-action-${action.name}'),
                  icon: action.icon,
                  label: action.label(context),
                  color: action == NexHoldAction.delete
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary,
                  selected: chosen.contains(action),
                  onTap: () => unawaited(
                    preferences.setHoldMenuActions([
                      for (final a in NexHoldAction.choices)
                        if (a == action
                            ? !chosen.contains(a)
                            : chosen.contains(a))
                          a,
                    ]),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// What a flick of the + button to each side starts, picked as chips the
/// way the swipe edges are.
///
/// The sides are the screen's own, east and west, in both languages: the
/// dock does not mirror, so the flick across it does not either.
class _CaptureFlickChoices extends StatelessWidget {
  const _CaptureFlickChoices({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget side({
      required bool left,
      required IconData arrow,
      required String label,
    }) {
      final current = left
          ? preferences.captureFlickLeft
          : preferences.captureFlickRight;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(arrow, size: 16, color: theme.colorScheme.secondary),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          Wrap(
            spacing: NexSpacing.xs,
            children: [
              for (final shortcut in CaptureShortcut.values)
                _ActionChip(
                  key: ValueKey(
                    'flick-${left ? 'left' : 'right'}-${shortcut.name}',
                  ),
                  icon: shortcut == CaptureShortcut.none
                      ? Icons.block
                      : captureShortcutIcon(shortcut),
                  label: captureShortcutLabel(l10n, shortcut),
                  color: _shortcutColor(context, shortcut),
                  selected: shortcut == current,
                  onTap: () => unawaited(
                    preferences.setCaptureFlick(left: left, shortcut: shortcut),
                  ),
                ),
            ],
          ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.captureFlickTitle, style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.captureFlickSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: NexSpacing.md),
          _FlickPreview(
            left: preferences.captureFlickLeft,
            right: preferences.captureFlickRight,
          ),
          const SizedBox(height: NexSpacing.md),
          side(left: true, arrow: Icons.west, label: l10n.captureFlickLeft),
          const SizedBox(height: NexSpacing.md),
          side(left: false, arrow: Icons.east, label: l10n.captureFlickRight),
        ],
      ),
    );
  }
}

/// Shared with the swipe's label and perimeter feedback.
Color _shortcutColor(BuildContext context, CaptureShortcut shortcut) =>
    captureShortcutColor(context, shortcut);

/// The two flicks are physical directions, even in a Persian interface.
class _FlickPreview extends StatelessWidget {
  const _FlickPreview({required this.left, required this.right});

  final CaptureShortcut left;
  final CaptureShortcut right;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final duration = NexMotion.of(context, NexMotion.standard);

    Widget target(CaptureShortcut action, String side) {
      final color = _shortcutColor(context, action);
      return Expanded(
        child: AnimatedSwitcher(
          key: ValueKey('flick-preview-$side'),
          duration: duration,
          switchInCurve: NexMotion.curve,
          child: Column(
            key: ValueKey(action),
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: Color.alphaBlend(
                  color.withValues(alpha: 0.14),
                  scheme.surface,
                ),
                child: Icon(
                  action == CaptureShortcut.none
                      ? Icons.block
                      : captureShortcutIcon(action),
                  size: 21,
                  color: color,
                ),
              ),
              const SizedBox(height: NexSpacing.xs),
              Text(
                captureShortcutLabel(l, action),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: color),
              ),
            ],
          ),
        ),
      );
    }

    Widget arrow(CaptureShortcut action, IconData icon) => AnimatedOpacity(
      duration: duration,
      opacity: action == CaptureShortcut.none ? 0 : 1,
      child: Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Icon(icon, size: 20, color: _shortcutColor(context, action)),
      ),
    );

    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 9,
                left: NexSpacing.md,
                right: NexSpacing.md,
                child: Container(
                  height: 28,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.xs),
                child: Row(
                  textDirection: TextDirection.ltr,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    target(left, 'left'),
                    arrow(left, Icons.west),
                    const SizedBox(width: NexSpacing.sm),
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: scheme.primary,
                      child: Icon(
                        Icons.add_rounded,
                        color: scheme.onPrimary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    arrow(right, Icons.east),
                    target(right, 'right'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A miniature note with the vertical menu opening at the point of contact.
/// Select is always first. Keep the last action visible even on a long menu.
class _HoldPreview extends StatelessWidget {
  const _HoldPreview({required this.actions});

  final List<NexHoldAction> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = [NexHoldAction.select, ...actions];
    Widget row(NexHoldAction action) {
      final color = action == NexHoldAction.delete
          ? scheme.error
          : scheme.onSurface;
      return Row(
        children: [
          Icon(action.icon, color: color, size: 13),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              action.label(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      );
    }

    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: Stack(
            key: const ValueKey('hold-preview'),
            alignment: AlignmentDirectional.centerEnd,
            children: [
              Container(
                width: double.infinity,
                height: 68,
                padding: const EdgeInsetsDirectional.only(start: NexSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(NexRadius.md),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: NexSpacing.sm,
                  children: [
                    for (final width in [0.22, 0.26, 0.16])
                      FractionallySizedBox(
                        widthFactor: width,
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.22,
                            ),
                            borderRadius: BorderRadius.circular(NexRadius.sm),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              FractionallySizedBox(
                widthFactor: 0.7,
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: scheme.primary.withValues(alpha: 0.13),
                      child: Icon(
                        Icons.touch_app_rounded,
                        size: 21,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: NexSpacing.xs),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.md,
                          vertical: NexSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          border: Border.all(color: scheme.outlineVariant),
                          borderRadius: BorderRadius.circular(NexRadius.md),
                        ),
                        child: AnimatedSwitcher(
                          duration: NexMotion.of(context, NexMotion.fast),
                          child: Column(
                            key: ValueKey(Object.hashAll(items)),
                            spacing: 2,
                            children: [
                              if (items.length <= 7)
                                for (final action in items) row(action)
                              else ...[
                                for (final action in items.take(5)) row(action),
                                Icon(
                                  Icons.more_horiz,
                                  size: 14,
                                  color: scheme.onSurfaceVariant,
                                ),
                                row(items.last),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
