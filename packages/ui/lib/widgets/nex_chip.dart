import 'dart:ui' show clampDouble;

import 'package:flutter/material.dart';

import '../tokens/nex_tokens.dart';

/// A lightweight Material 3 chip without `RawChip`'s four eager animation
/// controllers, `RenderPhysicalShape`, or per-chip `WidgetStatesController`.
///
/// Matches M3 `ActionChip` (default) and `InputChip` (`inputStyle: true`)
/// appearance across all Nex themes, densities, text scales, and directions.
class NexChip extends StatelessWidget {
  const NexChip({
    super.key,
    required this.label,
    this.avatar,
    this.tooltip,
    this.onPressed,
    this.onDeleted,
    this.compact = false,
    this.shrinkWrap = false,
    this.inputStyle = false,
  });

  final Widget label;
  final Widget? avatar;
  final String? tooltip;
  final VoidCallback? onPressed;
  final VoidCallback? onDeleted;
  final bool compact;
  final bool shrinkWrap;
  final bool inputStyle;

  bool get _enabled => onPressed != null || onDeleted != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chipTheme = ChipTheme.of(context);
    final enabled = _enabled;
    final interactive = onPressed != null;

    final side =
        chipTheme.side ??
        BorderSide(
          color: enabled
              ? scheme.outlineVariant
              : scheme.onSurface.withValues(alpha: 0.12),
        );
    final shape =
        (chipTheme.shape ??
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NexRadius.sm),
                ))
            .copyWith(side: side);
    final fill =
        chipTheme.backgroundColor ??
        chipTheme.color?.resolve(
          enabled ? const <WidgetState>{} : const {WidgetState.disabled},
        ) ??
        theme.canvasColor;

    final baseLabel = chipTheme.labelStyle ?? theme.textTheme.labelLarge;
    final labelColor =
        chipTheme.labelStyle?.color ??
        (enabled && inputStyle ? scheme.onSurfaceVariant : scheme.onSurface);
    final labelStyle =
        baseLabel?.copyWith(color: labelColor) ?? TextStyle(color: labelColor);

    final iconColor =
        chipTheme.iconTheme?.color ??
        (enabled
            ? (inputStyle ? scheme.onSurfaceVariant : scheme.primary)
            : scheme.onSurface);
    final iconSize = chipTheme.iconTheme?.size ?? 18.0;
    final iconTheme = IconThemeData(color: iconColor, size: iconSize);

    final fontSize = labelStyle.fontSize ?? 14.0;
    final scale = MediaQuery.textScalerOf(context).scale(fontSize) / 14.0;
    final defaultLabelPadding = EdgeInsets.lerp(
      const EdgeInsets.symmetric(horizontal: 8.0),
      const EdgeInsets.symmetric(horizontal: 4.0),
      clampDouble(scale - 1.0, 0.0, 1.0),
    )!;
    final labelPadding = chipTheme.labelPadding ?? defaultLabelPadding;
    final avatarBox = chipTheme.avatarBoxConstraints;
    // Match M3 _RenderChip layout exactly: EdgeInsets.all(8.0) base padding,
    // with VisualDensity.compact adjusting vertical height by -4dp (-2dp/side).
    final vPad = compact ? 6.0 : 8.0;
    final minVisualHeight = compact ? 28.0 : 32.0;

    final hasAvatar = avatar != null;
    final hasDelete = onDeleted != null;
    final borderInset = shape.dimensions.resolve(Directionality.of(context));

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        8.0 + borderInset.left,
        vPad + borderInset.top,
        8.0 + borderInset.right,
        vPad + borderInset.bottom,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasAvatar)
            avatarBox != null
                ? ConstrainedBox(
                    constraints: avatarBox,
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: IconTheme(data: iconTheme, child: avatar!),
                    ),
                  )
                : IconTheme(data: iconTheme, child: avatar!),
          Flexible(
            child: Padding(
              padding: labelPadding,
              child: DefaultTextStyle.merge(
                style: labelStyle,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                child: IconTheme(data: iconTheme, child: label),
              ),
            ),
          ),
          if (hasDelete) SizedBox.square(dimension: iconSize),
        ],
      ),
    );

    final decoration = ShapeDecoration(shape: shape, color: fill);
    final face = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minVisualHeight),
      child: content,
    );
    // Ink paints below the splash. Its own padding must not move the label.
    Widget pill = interactive
        ? Stack(
            children: [
              Positioned.fill(child: Ink(decoration: decoration)),
              face,
            ],
          )
        : DecoratedBox(decoration: decoration, child: face);
    if (side != BorderSide.none) {
      // Match Material+Ink's foreground border pass on subpixel vertical
      // alignment so dark-mode chip outlines render identically to M3 RawChip.
      pill = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(shape: shape),
        child: pill,
      );
    }

    if (!shrinkWrap) {
      final minTarget = compact && !enabled
          ? nexMinTapTarget - 8.0
          : nexMinTapTarget;
      pill = ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minTarget,
          minWidth: enabled ? nexMinTapTarget : 0,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: pill),
      );
    }

    if (interactive) {
      pill = Semantics(
        button: true,
        enabled: true,
        child: InkWell(onTap: onPressed, customBorder: shape, child: pill),
      );
    }
    if (hasDelete) {
      // Preserve the trailing icon position while extending its touch and
      // keyboard target into the transparent padding in either direction.
      final end = Directionality.of(context) == TextDirection.rtl
          ? borderInset.left
          : borderInset.right;
      Widget deleteInk = InkWell(
        onTap: onDeleted,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: EdgeInsetsDirectional.only(end: NexSpacing.sm + end),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Icon(
              Icons.clear,
              size: iconSize,
              color: chipTheme.deleteIconColor ?? scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
      // When the chip body is interactive, its fill is painted via Ink on the
      // shared Material below so both InkWells share one Material instead of
      // nesting two. Read-only deletable chips paint their fill via
      // DecoratedBox, so the delete button keeps its own transparent Material
      // above that fill.
      if (!interactive) {
        deleteInk = Material(type: MaterialType.transparency, child: deleteInk);
      }
      pill = Stack(
        children: [
          pill,
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: 0,
            width: nexMinTapTarget,
            child: Semantics(
              button: true,
              child: Tooltip(
                message: MaterialLocalizations.of(context).deleteButtonTooltip,
                child: deleteInk,
              ),
            ),
          ),
        ],
      );
    }
    if (interactive) {
      pill = Material(type: MaterialType.transparency, child: pill);
    }

    if (tooltip != null && enabled) {
      pill = Tooltip(message: tooltip!, child: pill);
    }

    return pill;
  }
}
