part of '../settings_sheet.dart';

/// The controls used to live in the hidden Developer Lab. This section reads
/// the same preference values, with two representative surfaces painted from
/// the same wash and edge tokens as Home. Nothing here needs real note data.
class _CardAppearancePanel extends StatelessWidget {
  const _CardAppearancePanel({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final appearance = preferences.cardAppearance;
    return NexPanel(
      key: const ValueKey('card-appearance-panel'),
      title: l10n.cardLabTitle,
      icon: Icons.style_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.cardLabDescription, style: theme.textTheme.bodySmall),
          const SizedBox(height: NexSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _CardSurfacePreview(
                  label: l10n.timelineViewList,
                  kind: 'text',
                  appearance: appearance,
                  grid: false,
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: _CardSurfacePreview(
                  label: l10n.timelineViewGrid,
                  kind: 'checklist',
                  appearance: appearance,
                  grid: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          NexSwitchTile(
            key: const ValueKey('card-appearance-border'),
            secondary: const Icon(Icons.border_outer),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.cardLabBorder),
            value: appearance.border,
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceBorder(value)),
          ),
          const Divider(height: 1),
          NexSwitchTile(
            key: const ValueKey('card-appearance-gradient'),
            secondary: const Icon(Icons.gradient),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.cardLabGradient),
            value: appearance.gradient,
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceGradient(value)),
          ),
          const Divider(height: 1),
          _CardAppearanceSlider(
            sliderKey: const ValueKey('card-appearance-intensity'),
            label: l10n.cardLabIntensity,
            value: (appearance.strengthFor(theme.brightness) * 100).round(),
            maximum: NexCardAppearance.maxTintPercent,
            percent: true,
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceTint(value)),
          ),
          const Divider(height: 1),
          _CardAppearanceSlider(
            sliderKey: const ValueKey('card-appearance-radius'),
            label: l10n.cardLabRadius,
            value: appearance.cornerRadius ?? NexRadius.xl.toInt(),
            maximum: NexCardAppearance.maxCornerRadius,
            overrideLabel: appearance.cornerRadius == null
                ? l10n.cardLabDefaultRadius
                : null,
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceRadius(value)),
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(l10n.cardLabGridMedia, style: theme.textTheme.bodySmall),
          const SizedBox(height: NexSpacing.sm),
          FilledButton.tonalIcon(
            key: const ValueKey('card-appearance-reset'),
            onPressed: appearance.isDefault
                ? null
                : () => unawaited(preferences.resetCardAppearance()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: Text(l10n.cardLabReset),
          ),
        ],
      ),
    );
  }
}

class _CardAppearanceSlider extends StatelessWidget {
  const _CardAppearanceSlider({
    required this.sliderKey,
    required this.label,
    required this.value,
    required this.maximum,
    required this.onChanged,
    this.percent = false,
    this.overrideLabel,
  });

  final Key sliderKey;
  final String label;
  final int value;
  final int maximum;
  final bool percent;
  final String? overrideLabel;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    String formatted(int v) =>
        nexDigits('$v', persian: persian) +
        (percent ? (persian ? '٪' : '%') : '');
    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            children: [
              Text(label, style: theme.textTheme.bodyLarge),
              Text(
                overrideLabel ?? formatted(value),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          Semantics(
            label: label,
            child: Slider(
              key: sliderKey,
              max: maximum.toDouble(),
              divisions: maximum,
              value: value.toDouble(),
              semanticFormatterCallback: (v) => formatted(v.round()),
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSurfacePreview extends StatelessWidget {
  const _CardSurfacePreview({
    required this.label,
    required this.kind,
    required this.appearance,
    required this.grid,
  });

  final String label;
  final String kind;
  final NexCardAppearance appearance;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wash = nexNoteWash(kind, scheme, appearance: appearance);
    return DecoratedBox(
      key: ValueKey('card-appearance-preview-${grid ? 'grid' : 'list'}'),
      decoration: ShapeDecoration(
        color: appearance.gradient ? null : wash.from,
        gradient: appearance.gradient
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [wash.from, wash.to],
              )
            : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            appearance.radiusFor(grid ? NexRadius.xl : NexRadius.lg),
          ),
          side: nexNoteCardEdge(
            scheme,
            wash.tint,
            appearance,
            picked: false,
            highContrast: MediaQuery.highContrastOf(context),
            ground: wash.from,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              grid ? Icons.checklist_rounded : Icons.notes_rounded,
              color: wash.kindInk,
            ),
            const SizedBox(height: NexSpacing.sm),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: wash.primaryInk),
            ),
          ],
        ),
      ),
    );
  }
}
