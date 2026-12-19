import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// The shared strip for switching between a module's peer destinations.
/// Keep filters and form values in chips/segments, not in this navigation bar.
///
/// This controls presentation and taps only. The caller still owns pages,
/// selection, persistence, and swipe/back handling. A swipe-driven host may
/// supply its logical fractional [pagePosition] (e.g. TabController.animation)
/// so the single capsule follows the finger without a second animation.
class NexModuleTabs<T> extends StatelessWidget {
  const NexModuleTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    this.keyFor,
    this.pagePosition,
  });

  final List<ButtonSegment<T>> tabs;
  final T selected;
  final ValueChanged<T>? onChanged;
  final Key Function(T)? keyFor;
  final Animation<double>? pagePosition;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final radius = BorderRadius.circular(NexRadius.pill);
    final index = tabs.indexWhere((tab) => tab.value == selected);
    final position = MediaQuery.disableAnimationsOf(context)
        ? null
        : pagePosition;
    if (tabs.isEmpty) return const SizedBox.shrink();
    assert(index >= 0, 'The selected module tab must be present in tabs.');

    final pill = IgnorePointer(
      key: const ValueKey('nex-module-tab-indicator'),
      child: Material(
        color: scheme.surface,
        elevation: 1,
        borderRadius: radius,
        shadowColor: scheme.shadow.withValues(alpha: 0.25),
      ),
    );
    final foreground = Material(
      type: MaterialType.transparency,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, tab) in tabs.indexed)
              Expanded(
                child: _TabButton<T>(
                  tab: tab,
                  tabKey: keyFor?.call(tab.value),
                  selected: i == index,
                  onChanged: onChanged,
                  radius: radius,
                ),
              ),
          ],
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth / tabs.length;

            Widget layers(Widget buttons) => Stack(
              children: [
                if (index >= 0)
                  if (position != null)
                    PositionedDirectional(
                      start:
                          position.value.clamp(0, tabs.length - 1).toDouble() *
                          width,
                      width: width,
                      top: 0,
                      bottom: 0,
                      child: pill,
                    )
                  else
                    AnimatedPositionedDirectional(
                      start: index * width,
                      width: width,
                      top: 0,
                      bottom: 0,
                      duration: NexMotion.of(context, NexMotion.standard),
                      curve: NexMotion.moveCurve,
                      child: pill,
                    ),
                buttons,
              ],
            );

            if (position == null) return layers(foreground);
            return AnimatedBuilder(
              animation: position,
              child: foreground,
              builder: (_, child) => layers(child!),
            );
          },
        ),
      ),
    );
  }
}

class _TabButton<T> extends StatelessWidget {
  const _TabButton({
    required this.tab,
    required this.tabKey,
    required this.selected,
    required this.onChanged,
    required this.radius,
  });

  final ButtonSegment<T> tab;
  final Key? tabKey;
  final bool selected;
  final ValueChanged<T>? onChanged;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = tab.enabled && onChanged != null;
    final color = enabled
        ? selected
              ? scheme.onSurface
              : scheme.onSurfaceVariant
        : scheme.onSurface.withValues(alpha: 0.38);
    final label = DefaultTextStyle.merge(
      style: theme.textTheme.labelLarge?.copyWith(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: color,
      ),
      textAlign: TextAlign.center,
      child: tab.label ?? const SizedBox.shrink(),
    );
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: InkWell(
        key: tabKey,
        borderRadius: radius,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: scheme.primary.withValues(alpha: 0.12),
        onTap: enabled
            ? () {
                if (!selected) onChanged!(tab.value);
              }
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: nexMinTapTarget),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.xs,
                vertical: NexSpacing.xs,
              ),
              child: tab.icon == null
                  ? label
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconTheme.merge(
                          data: IconThemeData(size: 18, color: color),
                          child: tab.icon!,
                        ),
                        const SizedBox(width: NexSpacing.xs),
                        Flexible(child: label),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
