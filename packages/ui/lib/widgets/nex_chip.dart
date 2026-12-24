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
    final vPad = compact ? 2.0 : 6.0;
    final minVisualHeight = compact ? 24.0 : 32.0;

    final hasAvatar = avatar != null;
    final hasDelete = onDeleted != null;
    final horizontalStart = hasAvatar ? 8.0 : 4.0;
    final horizontalEnd = hasDelete ? 6.0 : 4.0;

    final content = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        horizontalStart,
        vPad,
        horizontalEnd,
        vPad,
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
          if (hasDelete)
            Semantics(
              button: true,
              label: MaterialLocalizations.of(context).deleteButtonTooltip,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDeleted,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Icon(
                    Icons.clear,
                    size: iconSize,
                    color: chipTheme.deleteIconColor ?? scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    Widget pill = DecoratedBox(
      decoration: ShapeDecoration(shape: shape, color: fill),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minVisualHeight),
        child: interactive
            ? InkWell(
                onTap: onPressed,
                customBorder: shape,
                child: content,
              )
            : content,
      ),
    );

    if (!shrinkWrap) {
      final minTarget = compact ? nexMinTapTarget - 8.0 : nexMinTapTarget;
      pill = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minTarget),
        child: Center(widthFactor: 1, heightFactor: 1, child: pill),
      );
    }

    if (interactive) {
      pill = Semantics(button: true, enabled: true, child: pill);
    }

    if (tooltip != null && enabled) {
      pill = Tooltip(message: tooltip!, child: pill);
    }

    return pill;
  }
}
