import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// Uses the shared sliding capsule for one-of-many choices. If the words or
/// accessible tap targets will not fit the strip, fall back to wrapping chips.
class NexAdaptiveSegments<T> extends StatelessWidget {
  const NexAdaptiveSegments({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.multiSelectionEnabled = false,
    this.emptySelectionAllowed = false,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  /// Multiple/optional choices are still ordinary selection chips or Material
  /// segments; a single sliding capsule cannot represent multiple selections.
  final bool multiSelectionEnabled;
  final bool emptySelectionAllowed;

  bool _fitsTrack(BuildContext context, BoxConstraints size) {
    if (!size.hasBoundedWidth || segments.isEmpty) return false;
    // Allow room for the track's inset on each side and a full-size target.
    final cellWidth = (size.maxWidth - 2 * NexSpacing.xs) / segments.length;
    if (cellWidth < nexMinTapTarget) return false;

    // Check the wider selected text style before choosing the layout, not
    // after a selection changes. Neither label wrapping nor checkmarks should
    // make the strip jump when the capsule moves.
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w700);
    final scale = MediaQuery.textScalerOf(context);
    for (final segment in segments) {
      final label = segment.label;
      final icon = segment.icon;
      if (icon != null && icon is! Icon) return false;
      final iconRoom = icon is Icon ? (icon.size ?? 18) + NexSpacing.xs : 0.0;
      final available = cellWidth - 2 * NexSpacing.xs - iconRoom;
      if (available < 0) return false;
      if (label == null) continue;
      if (label is! Text || label.data == null) return false;
      final painter = TextPainter(
        text: TextSpan(
          text: label.data,
          style: style?.merge(label.style) ?? label.style,
        ),
        textDirection: label.textDirection ?? Directionality.of(context),
        textScaler: label.textScaler ?? scale,
        locale: label.locale ?? Localizations.maybeLocaleOf(context),
        maxLines: 1,
      )..layout();
      final fits = !painter.didExceedMaxLines && painter.width <= available;
      painter.dispose();
      if (!fits) return false;
    }
    return true;
  }

  void _toggle(T value, bool choose) {
    final change = onSelectionChanged;
    if (change == null) return;
    if (!multiSelectionEnabled) {
      if (choose || !selected.contains(value)) {
        change({value});
      } else if (emptySelectionAllowed) {
        change(<T>{});
      }
      return;
    }
    final next = {...selected};
    if (choose) {
      next.add(value);
    } else {
      next.remove(value);
    }
    if (next.isNotEmpty || emptySelectionAllowed) change(next);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      if (segments.isEmpty) return const SizedBox.shrink();
      final oneChoice = !multiSelectionEnabled && !emptySelectionAllowed;
      final fits = _fitsTrack(context, size);
      // A preserved legacy value (for example a manually entered instalment
      // schedule) may intentionally be absent from the currently offered
      // options. Keep it unselected rather than making a false choice or
      // passing an invalid value to the navigation-style capsule.
      if (oneChoice &&
          selected.length == 1 &&
          segments.any((segment) => segment.value == selected.single) &&
          fits) {
        return NexModuleTabs<T>(
          tabs: segments,
          selected: selected.single,
          compact: true,
          onChanged: onSelectionChanged == null
              ? null
              : (value) => onSelectionChanged!({value}),
        );
      }
      if (!oneChoice &&
          fits &&
          size.maxWidth >= 360 &&
          MediaQuery.textScalerOf(context).scale(14) <= 20) {
        return SegmentedButton<T>(
          segments: segments,
          selected: selected,
          multiSelectionEnabled: multiSelectionEnabled,
          emptySelectionAllowed: emptySelectionAllowed,
          showSelectedIcon: false,
          onSelectionChanged: onSelectionChanged,
        );
      }
      return Wrap(
        spacing: NexSpacing.sm,
        runSpacing: NexSpacing.sm,
        children: [
          for (final segment in segments)
            if (multiSelectionEnabled)
              FilterChip(
                label: segment.label ?? const SizedBox.shrink(),
                avatar: segment.icon,
                selected: selected.contains(segment.value),
                onSelected: onSelectionChanged == null || !segment.enabled
                    ? null
                    : (choose) => _toggle(segment.value, choose),
              )
            else
              ChoiceChip(
                showCheckmark: false,
                label: segment.label ?? const SizedBox.shrink(),
                avatar: segment.icon,
                selected: selected.contains(segment.value),
                onSelected: onSelectionChanged == null || !segment.enabled
                    ? null
                    : (choose) => _toggle(segment.value, choose),
              ),
        ],
      );
    },
  );
}
