part of '../settings_sheet.dart';

class _CardAppearanceScreen extends StatelessWidget {
  const _CardAppearanceScreen({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: NexAppBar(title: Text(AppLocalizations.of(context).cardLabTitle)),
    body: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => NexScrollFrame(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.lg + nexBottomInset(context),
          ),
          children: [_CardAppearancePanel(preferences: preferences)],
        ),
      ),
    ),
  );
}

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
            resetKey: const ValueKey('card-appearance-intensity-reset'),
            label: l10n.cardLabIntensity,
            value: (appearance.strengthFor(theme.brightness) * 100).round(),
            maximum: NexCardAppearance.maxTintPercent,
            percent: true,
            onReset: appearance.tintPercent == null
                ? null
                : () => unawaited(preferences.resetCardAppearanceTint()),
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceTint(value)),
          ),
          const Divider(height: 1),
          _CardAppearanceSlider(
            sliderKey: const ValueKey('card-appearance-radius'),
            resetKey: const ValueKey('card-appearance-radius-reset'),
            label: l10n.cardLabRadius,
            value: appearance.cornerRadius ?? NexRadius.xl.toInt(),
            maximum: NexCardAppearance.maxCornerRadius,
            overrideLabel: appearance.cornerRadius == null
                ? l10n.cardLabDefaultRadius
                : null,
            onReset: appearance.cornerRadius == null
                ? null
                : () => unawaited(preferences.resetCardAppearanceRadius()),
            onChanged: (value) =>
                unawaited(preferences.setCardAppearanceRadius(value)),
          ),
          const SizedBox(height: NexSpacing.lg),
          Text(l10n.cardLabGridMedia, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Keep Slider's native drag, tap, keyboard and accessibility actions; only
/// its face changes. The value chip remains in the header while someone
/// adjusts the track, so the previews and number always describe one value.
class _CardAppearanceSlider extends StatelessWidget {
  const _CardAppearanceSlider({
    required this.sliderKey,
    required this.resetKey,
    required this.label,
    required this.value,
    required this.maximum,
    required this.onChanged,
    required this.onReset,
    this.percent = false,
    this.overrideLabel,
  });

  final Key sliderKey;
  final Key resetKey;
  final String label;
  final int value;
  final int maximum;
  final bool percent;
  final String? overrideLabel;
  final ValueChanged<int> onChanged;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    String formatted(int v) =>
        nexDigits('$v', persian: persian) +
        (percent ? (persian ? '٪' : '%') : '');
    final valueText = overrideLabel == null
        ? formatted(value)
        : l10n.smoothnessLabDefault;
    final chipColor = Color.alphaBlend(
      scheme.primary.withValues(alpha: .12),
      scheme.surfaceContainerLowest,
    );
    final inactive = Color.alphaBlend(
      (percent ? scheme.primary : scheme.onSurface).withValues(alpha: .12),
      scheme.surfaceContainerHighest,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            children: [
              Text(label, style: theme.textTheme.titleSmall),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: overrideLabel ?? formatted(value),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: chipColor,
                        borderRadius: BorderRadius.circular(NexRadius.sm),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.md,
                          vertical: NexSpacing.sm,
                        ),
                        child: Text(
                          valueText,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: nexReadableOn(scheme.primary, chipColor),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  IconButton(
                    key: resetKey,
                    tooltip: '${l10n.cropReset}: $label',
                    onPressed: onReset,
                    constraints: const BoxConstraints.tightFor(
                      width: nexMinTapTarget,
                      height: nexMinTapTarget,
                    ),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.standard,
                    icon: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.surfaceContainerLowest,
                        shape: const CircleBorder(),
                      ),
                      child: const SizedBox.square(
                        dimension: NexSpacing.xl,
                        child: Icon(Icons.restart_alt_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(
            height: nexMinTapTarget,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: NexSpacing.md,
                trackShape: NexCapsuleTrack(ramp: percent),
                activeTrackColor: scheme.primary,
                inactiveTrackColor: inactive,
                thumbColor: Colors.white,
                thumbShape: NexCapsuleThumb(
                  outline: Color.lerp(Colors.white, scheme.outline, .36)!,
                  grip: nexReadableOn(
                    scheme.onSurfaceVariant,
                    Colors.white,
                    ratio: 3,
                  ),
                  shadow: scheme.shadow.withValues(alpha: .14),
                ),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: NexSpacing.md,
                ),
                overlayColor: scheme.primary.withValues(alpha: .12),
                tickMarkShape: SliderTickMarkShape.noTickMark,
                showValueIndicator: ShowValueIndicator.never,
              ),
              child: Slider(
                key: sliderKey,
                max: maximum.toDouble(),
                divisions: maximum,
                value: value.toDouble(),
                label: label,
                semanticFormatterCallback: (v) =>
                    overrideLabel != null && v.round() == value
                    ? overrideLabel!
                    : formatted(v.round()),
                onChanged: (v) => onChanged(v.round()),
              ),
            ),
          ),
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: percent
                    ? [
                        Text(formatted(0), style: theme.textTheme.bodySmall),
                        Text(
                          formatted(maximum),
                          style: theme.textTheme.bodySmall,
                        ),
                      ]
                    : [
                        Icon(
                          Icons.crop_square,
                          color: scheme.onSurfaceVariant,
                          size: 18,
                        ),
                        Icon(
                          Icons.circle_outlined,
                          color: scheme.onSurfaceVariant,
                          size: 18,
                        ),
                      ],
              ),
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
