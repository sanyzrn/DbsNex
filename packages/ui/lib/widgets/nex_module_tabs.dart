import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../tokens/nex_tokens.dart';

/// The shared strip for switching between a module's peer destinations.
/// The same track can draw a single-choice segmented control; the caller owns
/// the selected value and what it means, not this presentation widget.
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
    this.compact = false,
  });

  final List<ButtonSegment<T>> tabs;
  final T selected;
  final ValueChanged<T>? onChanged;
  final Key Function(T)? keyFor;
  final Animation<double>? pagePosition;

  /// A slimmer painted track for inline choices, with the same 48dp targets.
  final bool compact;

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
      child: _EqualTabRow(
        textDirection: Directionality.of(context),
        children: [
          for (final (i, tab) in tabs.indexed)
            _TabButton<T>(
              tab: tab,
              tabKey: keyFor?.call(tab.value),
              selected: i == index,
              onChanged: onChanged,
              radius: radius,
            ),
        ],
      ),
    );

    const inset = 3.0;
    // The compact track is 44dp high for a normal 48dp tap target. Its 2dp
    // transparent margins still respond to taps and large text may grow it.
    final trackMargin = compact ? NexSpacing.xs / 2 : 0.0;
    final contentInset = compact ? 0.0 : inset;
    final track = DecoratedBox(
      key: const ValueKey('nex-module-tab-track'),
      decoration: BoxDecoration(
        borderRadius: radius,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
      ),
    );
    final buttons = Padding(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: contentInset),
      child: foreground,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 2 * inset) / tabs.length;

        Widget layers(Widget buttons) => Stack(
          children: [
            Positioned.fill(
              top: trackMargin,
              bottom: trackMargin,
              child: track,
            ),
            if (index >= 0)
              if (position != null)
                PositionedDirectional(
                  start:
                      inset +
                      position.value.clamp(0, tabs.length - 1).toDouble() *
                          width,
                  width: width,
                  top: trackMargin + inset,
                  bottom: trackMargin + inset,
                  child: pill,
                )
              else
                AnimatedPositionedDirectional(
                  start: inset + index * width,
                  width: width,
                  top: trackMargin + inset,
                  bottom: trackMargin + inset,
                  duration: NexMotion.of(context, NexMotion.standard),
                  curve: NexMotion.moveCurve,
                  child: pill,
                ),
            buttons,
          ],
        );

        if (position == null) return layers(buttons);
        return AnimatedBuilder(
          animation: position,
          child: buttons,
          builder: (_, child) => layers(child!),
        );
      },
    );
  }
}

class _TabRowParentData extends ContainerBoxParentData<RenderBox> {}

/// Equal-width, equal-height tab row without [IntrinsicHeight]'s dry-layout pass.
class _EqualTabRow extends MultiChildRenderObjectWidget {
  const _EqualTabRow({required this.textDirection, required super.children});

  final TextDirection textDirection;

  @override
  _RenderEqualTabRow createRenderObject(BuildContext context) =>
      _RenderEqualTabRow(textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualTabRow renderObject,
  ) {
    renderObject.textDirection = textDirection;
  }
}

class _RenderEqualTabRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TabRowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _TabRowParentData> {
  _RenderEqualTabRow(this._textDirection);

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TabRowParentData) {
      child.parentData = _TabRowParentData();
    }
  }

  @override
  void performLayout() {
    final count = childCount;
    final width = constraints.maxWidth;
    if (count == 0) {
      size = constraints.smallest;
      return;
    }
    final cellWidth = width / count;
    final loose = BoxConstraints(
      minWidth: cellWidth,
      maxWidth: cellWidth,
      minHeight: constraints.minHeight,
      maxHeight: constraints.maxHeight,
    );
    var maxHeight = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(loose, parentUsesSize: true);
      maxHeight = math.max(maxHeight, c.size.height);
    }
    final tight = BoxConstraints.tightFor(width: cellWidth, height: maxHeight);
    final rtl = _textDirection == TextDirection.rtl;
    var index = 0;
    for (var c = firstChild; c != null; c = childAfter(c), index++) {
      if (c.size.height != maxHeight) {
        c.layout(tight, parentUsesSize: true);
      }
      final slot = rtl ? count - 1 - index : index;
      (c.parentData! as _TabRowParentData).offset = Offset(slot * cellWidth, 0);
    }
    size = constraints.constrain(Size(width, maxHeight));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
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
