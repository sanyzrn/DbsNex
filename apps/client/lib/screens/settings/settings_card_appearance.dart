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
                trackShape: _CardCapsuleTrack(ramp: percent),
                activeTrackColor: scheme.primary,
                inactiveTrackColor: inactive,
                thumbColor: Colors.white,
                thumbShape: _CardSliderThumb(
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

/// One full capsule. Intensity shows the entire neutral-to-accent ramp;
/// radius fills the segment between minimum and the current thumb. Both use
/// the actual Slider track geometry and direction, with no second gesture
/// recognizer, layers, or per-frame widget animation.
class _CardCapsuleTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _CardCapsuleTrack({required this.ramp});

  final bool ramp;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final track = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    if (track.isEmpty) return;
    final capsule = RRect.fromRectAndRadius(
      track,
      Radius.circular(track.height / 2),
    );
    final inactive = ColorTween(
      begin: sliderTheme.disabledInactiveTrackColor,
      end: sliderTheme.inactiveTrackColor,
    ).evaluate(enableAnimation)!;
    final active = ColorTween(
      begin: sliderTheme.disabledActiveTrackColor,
      end: sliderTheme.activeTrackColor,
    ).evaluate(enableAnimation)!;
    final canvas = context.canvas;
    if (ramp) {
      final rampPaint = Paint()
        ..shader = LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [inactive, active],
        ).createShader(track, textDirection: textDirection);
      canvas.drawRRect(capsule, rampPaint);
      return;
    }
    canvas.drawRRect(capsule, Paint()..color = inactive);
    final split = thumbCenter.dx.clamp(track.left, track.right).toDouble();
    canvas.save();
    canvas.clipRRect(capsule);
    canvas.drawRect(
      textDirection == TextDirection.ltr
          ? Rect.fromLTRB(track.left, track.top, split, track.bottom)
          : Rect.fromLTRB(split, track.top, track.right, track.bottom),
      Paint()..color = active,
    );
    canvas.restore();
  }
}

/// Small white rounded handle, with a quiet grip and hard-edged shadow.
/// Its drawing is compact but the enclosing native slider is 48dp high.
class _CardSliderThumb extends SliderComponentShape {
  const _CardSliderThumb({
    required this.outline,
    required this.grip,
    required this.shadow,
  });

  final Color outline;
  final Color grip;
  final Color shadow;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 28);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final size = getPreferredSize(true, isDiscrete);
    final handle = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size.width, height: size.height),
      const Radius.circular(NexRadius.sm),
    );
    final canvas = context.canvas;
    canvas.drawRRect(handle.shift(const Offset(0, 2)), Paint()..color = shadow);
    canvas.drawRRect(
      handle,
      Paint()..color = sliderTheme.thumbColor ?? Colors.white,
    );
    canvas.drawRRect(
      handle.deflate(.5),
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawLine(
      center - const Offset(0, 4),
      center + const Offset(0, 4),
      Paint()
        ..color = grip
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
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
