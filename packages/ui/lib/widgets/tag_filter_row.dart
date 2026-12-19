import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';

import '../tokens/nex_appearance.dart';
import '../tokens/nex_contrast.dart';
import '../tokens/nex_text_direction.dart';
import '../tokens/nex_tokens.dart';
import 'nex_icon_turn.dart';
import 'nex_tappable.dart';

/// Horizontally scrolling tag filter pills (mockup `.filter-row` / FR-4).
///
/// "All" is active when [selectedTagIds] is empty; any number of tags can be
/// on at once, and turning the last one off is the same as tapping "All".
/// Each tag shows its accent dot.
class TagFilterRow extends StatelessWidget {
  const TagFilterRow({
    super.key,
    required this.tags,
    required this.selectedTagIds,
    required this.onSelected,
    this.showAll = true,
    this.hasOtherFilters = false,
    this.onClearAll,
    this.activeFilterLabel = '',
    this.onOpenActiveFilter,
    this.tagLabel,
    this.tagCounts = const {},
    this.allLabel = 'All',
    this.leading,
    this.trailing,
    this.untaggedLabel,
    this.untaggedSelected = false,
    this.onUntagged,
    this.padding = const EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.sm,
    ),
  });

  final List<Tag> tags;

  /// Every tag the list is being narrowed to, which is a set rather than one
  /// id: a row of pills where picking the second one silently drops the first
  /// is a row that cannot answer "these two".
  ///
  /// Empty means no filter — the same thing "All" says.
  final Set<String> selectedTagIds;

  /// The whole new selection, not the pill that was tapped. Toggling is
  /// decided here so that every caller gets the same answer to "what happens
  /// when the last one is turned off", which is: back to All.
  final ValueChanged<Set<String>> onSelected;
  final bool showAll;
  final bool hasOtherFilters;
  final VoidCallback? onClearAll;
  final String activeFilterLabel;
  final VoidCallback? onOpenActiveFilter;
  final String Function(Tag)? tagLabel;

  /// Per-tag live note counts from the existing usage snapshot.
  /// Builds require no extra query or note iteration.
  final Map<String, int> tagCounts;

  /// Label of the "clear the filter" pill. The design system carries no
  /// localizations of its own, so the app passes the translated string in —
  /// otherwise this pill stayed English in a Persian UI.
  final String allLabel;

  /// Sits before the "All" pill — the mockup's icon button, which opens the
  /// filters that are not tags.
  final Widget? leading;

  final Widget? trailing;
  final String? untaggedLabel;
  final bool untaggedSelected;
  final VoidCallback? onUntagged;
  final EdgeInsetsGeometry padding;

  /// The rail and pinned header share one height at every text scale.
  static double heightFor(BuildContext context, EdgeInsetsGeometry padding) {
    final style = Theme.of(context).textTheme.labelLarge;
    final textHeight =
        MediaQuery.textScalerOf(context).scale(style?.fontSize ?? 14) *
        (style?.height ?? 1.43);
    return math.max(
          nexMinTapTarget,
          textHeight.ceilToDouble() + NexSpacing.sm * 2 + 2,
        ) +
        padding.vertical;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final before = <Widget>[
      ?leading,
      if (showAll)
        _Pill(
          label: allLabel,
          selected:
              selectedTagIds.isEmpty && !hasOtherFilters && !untaggedSelected,
          // Clears rather than toggles. "All" is the absence of a
          // filter, and tapping the absence of a filter cannot put one
          // back.
          onTap: onClearAll ?? () => onSelected(const {}),
          theme: theme,
        ),
      if (hasOtherFilters && activeFilterLabel.isNotEmpty)
        _Pill(
          label: activeFilterLabel,
          selected: true,
          onTap: onOpenActiveFilter ?? onClearAll ?? () {},
          theme: theme,
        ),
    ];
    final after = <Widget>[
      ?trailing,
      if (untaggedLabel case final label?)
        _Pill(
          label: label,
          selected: untaggedSelected,
          onTap: onUntagged ?? () {},
          theme: theme,
        ),
    ];
    final count = before.length + tags.length + after.length;
    late final tagPositions = {
      for (final (index, tag) in tags.indexed) tag.id: before.length + index,
    };
    return SizedBox(
      height: heightFor(context, padding),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        primary: false,
        padding: padding,
        itemCount: count,
        findChildIndexCallback: (key) {
          if (key is ValueKey<Object>) {
            return switch (key.value) {
              ('before', int index) when index < before.length => index,
              ('tag', String id) => tagPositions[id],
              ('after', int index) when index < after.length =>
                before.length + tags.length + index,
              _ => null,
            };
          }
          return null;
        },
        itemBuilder: (context, index) {
          final tagIndex = index - before.length;
          final tag = tagIndex >= 0 && tagIndex < tags.length
              ? tags[tagIndex]
              : null;
          final Widget pill;
          if (index < before.length) {
            pill = before[index];
          } else if (tag != null) {
            pill = _Pill(
              label: tagLabel?.call(tag) ?? tag.name,
              selected: selectedTagIds.contains(tag.id),
              accent: tag.color,
              count: tagCounts[tag.id],
              onTap: () => onSelected(
                selectedTagIds.contains(tag.id)
                    ? (selectedTagIds.toSet()..remove(tag.id))
                    : (selectedTagIds.toSet()..add(tag.id)),
              ),
              theme: theme,
            );
          } else {
            pill = after[tagIndex - tags.length];
          }
          return Padding(
            key: ValueKey<Object>(
              index < before.length
                  ? ('before', index)
                  : tag != null
                  ? ('tag', tag.id)
                  : ('after', tagIndex - tags.length),
            ),
            padding: EdgeInsetsDirectional.only(
              end: index == count - 1 ? 0 : NexSpacing.sm,
            ),
            child: Center(widthFactor: 1, child: pill),
          );
        },
      ),
    );
  }
}

/// An icon-only pill using the tag pills' exact surface and interaction
/// style. A changed [icon] turns over into place.
class NexTagFilterButton extends StatelessWidget {
  const NexTagFilterButton({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon = Icons.tune,
  });
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _Pill(
    label: '',
    semanticLabel: label,
    icon: icon,
    selected: selected,
    onTap: onTap,
    theme: Theme.of(context),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.theme,
    this.accent,
    this.icon,
    this.count,
    this.semanticLabel,
  });

  final String label;
  final IconData? icon;
  final String? semanticLabel;
  final bool selected;
  final VoidCallback onTap;
  final ThemeData theme;
  final String? accent;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    // Selection is the accent's job now. It used to invert to near-black,
    // which reads as "disabled" or "inverted" rather than "this is the filter
    // you are looking through" — and left the app with no way at all to say
    // that something is active.
    final bg = selected
        ? scheme.primary.withValues(alpha: 0.12)
        : scheme.surfaceContainerLowest;
    // At rest the label is the search field's hint colour, so the row under
    // the field reads as part of it rather than as a line of black words.
    final fg = selected
        ? nexReadableOn(scheme.primary, Color.alphaBlend(bg, scheme.surface))
        : scheme.onSurfaceVariant;
    // A tag with no colour used to get a grey dot, which reads as a broken
    // swatch rather than as an absence.
    final dot = accent == null ? null : nexParseTagColor(accent);
    final countLabel = count == null ? label : '$label, $count';
    return NexTappable(
      onTap: onTap,
      selected: selected,
      semanticLabel: semanticLabel ?? countLabel,
      shape: const StadiumBorder(),
      child: Stack(
        children: [
          // Keep the fill and label mounted when selection changes. Switching
          // between a glass wrapper and its child restarted the fill at the
          // target value, so the intended selection fade never ran.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: selected ? 0 : 1,
                duration: NexMotion.of(context, NexMotion.fast),
                curve: NexMotion.curve,
                child: NexGlassSurface(
                  blur: false,
                  showShadow: false,
                  borderRadius: BorderRadius.circular(NexRadius.pill),
                  fallbackColor: scheme.surfaceContainerLowest,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          AnimatedContainer(
            // The most-used control on the timeline changes state like
            // everything else does — a 120ms fill fade rather than a hard cut
            // in one frame (F-18). Short enough to never delay a re-filter,
            // and instantly over for someone who asked for stillness.
            duration: NexMotion.of(context, NexMotion.fast),
            curve: NexMotion.curve,
            decoration: BoxDecoration(
              color: selected ? bg : Colors.transparent,
              borderRadius: BorderRadius.circular(NexRadius.pill),
              border: selected && !context.nexVisualStyle.minimal
                  ? Border.all(color: scheme.primary)
                  : Border.all(color: Colors.transparent),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dot != null) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                  ],
                  if (icon != null)
                    SizedBox(
                      height:
                          MediaQuery.textScalerOf(
                            context,
                          ).scale(theme.textTheme.labelLarge?.fontSize ?? 14) *
                          (theme.textTheme.labelLarge?.height ?? 1.43),
                      child: NexIconTurn(icon: icon!, size: 18, color: fg),
                    )
                  else
                    Text(
                      label,
                      // A technical tag — `C++`, `#work`, `v2.0!` — is Latin
                      // even under a Persian interface, and the pill's row is
                      // RTL: without its own direction the glyphs came out
                      // reordered, `++C`, `work#`, `!0.2v`. The count beside it
                      // already knew this.
                      textDirection: nexDirectionOf(label),
                      // Through the theme, so the most-used control on the timeline
                      // is not the one thing typeset outside the design system — and
                      // so it follows the app's face rather than the platform's.
                      style: theme.textTheme.labelLarge?.copyWith(color: fg),
                    ),
                  if (count != null) ...[
                    const SizedBox(width: 5),
                    Text(
                      nexDigits(
                        '$count',
                        persian:
                            Localizations.maybeLocaleOf(context)
                                ?.languageCode ==
                            'fa',
                      ),
                      textDirection: TextDirection.ltr,
                      // A real number a person reads to judge a filter, at the
                      // caption floor and full alpha — the 10px 60% label it
                      // was measured 2.35:1 in Light (V-10).
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
