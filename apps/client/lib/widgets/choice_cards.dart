import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../platform/appearance_mode.dart';
import '../platform/theme_presets.dart';

/// One option in a [NexChoiceCards] row.
class NexChoice<T> {
  const NexChoice({
    required this.value,
    required this.label,
    required this.preview,
  });

  final T value;
  final String label;

  /// A small visual that shows what the option *is*, not what it is called.
  /// A colour scheme is easier to recognise than the word "Dark", and a
  /// language is easier to recognise in its own script than in English.
  final Widget preview;
}

/// A row of cards, one of which is selected.
///
/// This replaces the dropdown menus that used to live in Settings. A dropdown
/// hides every option but one behind a tap, gives no sense of what choosing
/// does, and — for something like a language, where the whole point is to
/// recognise your own — is exactly the wrong control. Cards show all of the
/// choices at once and let each one show itself.
class NexChoiceCards<T> extends StatelessWidget {
  const NexChoiceCards({
    super.key,
    required this.choices,
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  final List<NexChoice<T>> choices;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Fit four choices on one row at normal phone widths. Large accessibility
  /// text and very narrow viewports retain readable, full-size targets.
  final bool compact;

  @override
  Widget build(BuildContext context) => choices.length <= 3
      ? _row()
      : LayoutBuilder(
          builder: (context, constraints) {
            if (compact && choices.length == 4) {
              final cellWidth = (constraints.maxWidth - 3 * NexSpacing.sm) / 4;
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              if (cellWidth >= 48 && (textScale <= 1.4 || cellWidth >= 96)) {
                return _row();
              }
            }
            final columns = choices.length == 4 ? 2 : 3;
            final width =
                (constraints.maxWidth - NexSpacing.sm * (columns - 1)) /
                columns;
            return Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.sm,
              children: [
                for (var i = 0; i < choices.length; i++)
                  SizedBox(width: width, child: _card(i)),
              ],
            );
          },
        );

  Widget _row() => IntrinsicHeight(
    // The cards have to be the same height whatever their labels wrap to,
    // and this row lives inside a scroll view, so "stretch" alone would ask
    // for infinite height.
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < choices.length; i++) ...[
          if (i > 0) const SizedBox(width: NexSpacing.sm),
          Expanded(child: _card(i)),
        ],
      ],
    ),
  );

  Widget _card(int index) => _Card<T>(
    choice: choices[index],
    isSelected: choices[index].value == selected,
    compact: compact,
    onTap: () {
      if (choices[index].value == selected) return;
      nexTick();
      onSelected(choices[index].value);
    },
  );
}

class _Card<T> extends StatelessWidget {
  const _Card({
    required this.choice,
    required this.isSelected,
    required this.onTap,
    required this.compact,
  });

  final NexChoice<T> choice;
  final bool isSelected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final flat =
        context.nexVisualStyle.minimal && !MediaQuery.highContrastOf(context);
    return Semantics(
      button: true,
      selected: isSelected,
      label: choice.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.standard),
          curve: NexMotion.curve,
          padding: EdgeInsets.symmetric(
            vertical: compact ? NexSpacing.sm : NexSpacing.contentGap,
            horizontal: compact ? NexSpacing.xs : NexSpacing.sm,
          ),
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NexRadius.lg),
            color: flat
                ? (isSelected
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surfaceContainerLowest)
                : (isSelected
                      ? accent.withValues(alpha: 0.06)
                      : theme.colorScheme.surface),
            border: flat
                ? null
                : Border.all(
                    color: isSelected ? accent : theme.colorScheme.outline,
                    width: isSelected ? 1.6 : 1,
                  ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              choice.preview,
              const SizedBox(height: NexSpacing.sm),
              Text(
                choice.label,
                // Two lines rather than an ellipsis: "Match my notes" cut to
                // "Match my n…" told nobody what the card did.
                maxLines: compact ? null : 2,
                overflow: compact ? TextOverflow.clip : TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isSelected
                      ? (flat ? theme.colorScheme.onPrimaryContainer : accent)
                      : theme.colorScheme.secondary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A miniature of what a theme actually looks like.
///
/// A miniature of the palette's page, card and accent colours.
class NexThemeSwatch extends StatelessWidget {
  const NexThemeSwatch({
    super.key,
    required this.mode,
    required this.comfort,
    this.preset = 'classic',
    this.accent,
  });

  final NexAppearanceMode mode;
  final bool comfort;
  final String preset;
  final Color? accent;

  // The System swatch and the mode choices share these exact schemes.
  // Keep a small bound even when the user experiments with custom accents.
  static final _previews =
      <(NexAppearanceMode, String, Color?, bool), ColorScheme>{};

  Widget _preview(BuildContext context, NexAppearanceMode appearance) {
    final scheme = _previews.putIfAbsent(
      (appearance, preset, accent, comfort),
      () => nexColorSchemeForAppearance(
        appearance,
        preset: preset,
        accent: accent,
      ),
    );
    if (_previews.length > 12) _previews.remove(_previews.keys.first);
    return Container(
      width: 46,
      height: 34,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(NexRadius.sm),
        border: Border.all(
          color: MediaQuery.highContrastOf(context)
              ? scheme.outline
              : scheme.outlineVariant,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(NexRadius.xs),
        ),
        child: Center(
          child: Container(
            width: 16,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(NexRadius.xs),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (mode != NexAppearanceMode.system) return _preview(context, mode);
    // System always shows both appearances on either side of the diagonal.
    return Stack(
      children: [
        _preview(context, NexAppearanceMode.dark),
        ClipPath(
          clipper: _DiagonalClipper(),
          child: _preview(context, NexAppearanceMode.light),
        ),
      ],
    );
  }
}

class _DiagonalClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// A language shown in its own script.
///
/// "Persian" written in English tells a Persian speaker nothing they need; the
/// glyph does. The circle keeps the three cards the same shape whether the
/// sample is one letter or two.
class NexScriptSample extends StatelessWidget {
  const NexScriptSample({super.key, this.sample, this.icon});

  final String? sample;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: icon != null
          ? Icon(icon, size: 20, color: theme.colorScheme.onSurface)
          : Text(
              sample!,
              // In its own script's face, whatever the interface is set in:
              // a Persian sample drawn by the Latin font came out as a
              // stray mark rather than a letter.
              style: theme.textTheme.titleMedium?.copyWith(
                height: 1,
                fontFamily: RegExp(r'[\u0600-\u06FF]').hasMatch(sample!)
                    ? nexPersianFont
                    : nexLatinFont,
              ),
            ),
    );
  }
}
