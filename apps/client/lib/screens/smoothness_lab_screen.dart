import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/choice_cards.dart';
import '../widgets/nex_banner.dart';
import 'smoothness_lab_display.dart';

/// Hidden developer diagnostic for testing note detail transitions.
class SmoothnessLabScreen extends StatefulWidget {
  const SmoothnessLabScreen({
    super.key,
    required this.preferences,
    this.onMeasure,
    this.onMeasureMotion,
  });

  final NexPreferences preferences;
  final VoidCallback? onMeasure;
  final ValueChanged<NexMotionDiagnostic>? onMeasureMotion;

  @override
  State<SmoothnessLabScreen> createState() => _SmoothnessLabScreenState();
}

class _SmoothnessLabScreenState extends State<SmoothnessLabScreen> {
  String _durationText(BuildContext context, AppLocalizations l10n, int ms) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final value = nexDigits('$ms', persian: persian);
    return l10n.smoothnessLabDurationMs(value);
  }

  Widget _card(BuildContext context, List<Widget> children) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexSurface(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: NexSpacing.md,
                  endIndent: NexSpacing.md,
                  color: theme.colorScheme.outlineVariant,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _durationSlider(
    BuildContext context,
    AppLocalizations l10n, {
    required Key sliderKey,
    required String label,
    required int valueMs,
    required int defaultMs,
    required ValueChanged<int> onChanged,
  }) {
    final theme = Theme.of(context);
    const min = NexSmoothnessLabConfig.minDurationMs;
    const max = NexSmoothnessLabConfig.maxDurationMs;
    const step = NexSmoothnessLabConfig.durationStepMs;
    final formatted = _durationText(context, l10n, valueMs);
    final defaultText = _durationText(context, l10n, defaultMs);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 2),
                  Text(
                    l10n.smoothnessLabDefaultValue(defaultText),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Text(
                formatted,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          Semantics(
            label: label,
            value: formatted,
            child: Slider(
              key: sliderKey,
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: (max - min) ~/ step,
              value: valueMs.toDouble(),
              semanticFormatterCallback: (raw) =>
                  _durationText(context, l10n, raw.round()),
              onChanged: (raw) {
                final snapped = (raw / step).round() * step;
                if (snapped != valueMs) onChanged(snapped);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardAppearanceSlider(
    BuildContext context, {
    required Key key,
    required String label,
    required int value,
    required int maximum,
    required String suffix,
    String? overrideLabel,
    required ValueChanged<int> onChanged,
  }) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    String formatted(int v) =>
        nexDigits('$v', persian: persian) +
        (suffix == '%' && persian ? '٪' : suffix);
    return Padding(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [Text(label), Text(overrideLabel ?? formatted(value))],
          ),
          Slider(
            key: key,
            min: 0,
            max: maximum.toDouble(),
            divisions: maximum,
            value: value.toDouble(),
            semanticFormatterCallback: (v) => formatted(v.round()),
            onChanged: (v) => onChanged(v.round()),
          ),
        ],
      ),
    );
  }

  Widget _curvePreview(
    BuildContext context,
    NexSmoothnessCurve curve, {
    required bool selected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    final curveObj = switch (curve) {
      NexSmoothnessCurve.current => NexMotion.curve,
      NexSmoothnessCurve.fasterStart => Easing.emphasizedDecelerate,
      NexSmoothnessCurve.softerEnd => Curves.easeOutQuint,
    };
    return SizedBox(
      key: ValueKey('smoothness-curve-${curve.wireName}'),
      width: 44,
      height: 24,
      child: CustomPaint(painter: _CurvePainter(curveObj, color)),
    );
  }

  Widget _loadPreview(
    BuildContext context,
    NexDetailLoadMode mode, {
    required bool selected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Icon(
      key: ValueKey(
        mode == NexDetailLoadMode.immediate
            ? 'smoothness-load-immediate'
            : 'smoothness-load-deferred',
      ),
      mode == NexDetailLoadMode.immediate
          ? Icons.bolt_rounded
          : Icons.hourglass_bottom_rounded,
      size: 22,
      color: color,
    );
  }

  String _curveDescription(AppLocalizations l10n, NexSmoothnessCurve curve) =>
      switch (curve) {
        NexSmoothnessCurve.current => l10n.smoothnessLabCurveCurrentDesc,
        NexSmoothnessCurve.fasterStart =>
          l10n.smoothnessLabCurveFasterStartDesc,
        NexSmoothnessCurve.softerEnd => l10n.smoothnessLabCurveSofterEndDesc,
      };

  String _loadDescription(AppLocalizations l10n, NexDetailLoadMode mode) =>
      switch (mode) {
        NexDetailLoadMode.immediate => l10n.smoothnessLabLoadImmediateDesc,
        NexDetailLoadMode.deferredHeavy => l10n.smoothnessLabLoadDeferredDesc,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prefs = widget.preferences;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final lab = prefs.smoothnessLab;
        return Scaffold(
          appBar: NexAppBar(title: Text(l10n.smoothnessLabTitle)),
          body: NexScrollFrame(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: NexSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.smoothnessLabInfo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _card(context, [
                  NexSwitchTile(
                    key: const ValueKey('smoothness-depth-switch'),
                    secondary: const Icon(Icons.layers_outlined),
                    title: Text(l10n.smoothnessLabDepthTitle),
                    subtitle: Text(l10n.smoothnessLabDepthSubtitle),
                    value: lab.depthEnabled,
                    onChanged: (value) =>
                        unawaited(prefs.setSmoothnessDepthEnabled(value)),
                  ),
                  NexSwitchTile(
                    key: const ValueKey('smoothness-blur-switch'),
                    secondary: const Icon(Icons.blur_on_outlined),
                    title: Text(l10n.smoothnessLabBlurTitle),
                    subtitle: Text(l10n.smoothnessLabBlurSubtitle),
                    value: lab.depthBlurEnabled,
                    onChanged: (value) =>
                        unawaited(prefs.setSmoothnessDepthBlurEnabled(value)),
                  ),
                ]),
                _card(context, [
                  _durationSlider(
                    context,
                    l10n,
                    sliderKey: const ValueKey(
                      'smoothness-open-duration-slider',
                    ),
                    label: l10n.smoothnessLabOpenDuration,
                    valueMs: lab.openDurationMs,
                    defaultMs: NexSmoothnessLabConfig.defaultOpenDurationMs,
                    onChanged: (ms) =>
                        unawaited(prefs.setSmoothnessOpenDurationMs(ms)),
                  ),
                  _durationSlider(
                    context,
                    l10n,
                    sliderKey: const ValueKey(
                      'smoothness-close-duration-slider',
                    ),
                    label: l10n.smoothnessLabCloseDuration,
                    valueMs: lab.closeDurationMs,
                    defaultMs: NexSmoothnessLabConfig.defaultCloseDurationMs,
                    onChanged: (ms) =>
                        unawaited(prefs.setSmoothnessCloseDurationMs(ms)),
                  ),
                ]),
                _card(context, [
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.smoothnessLabCurveTitle,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        NexChoiceCards<NexSmoothnessCurve>(
                          selected: lab.curve,
                          onSelected: (curve) =>
                              unawaited(prefs.setSmoothnessCurve(curve)),
                          choices: [
                            NexChoice(
                              value: NexSmoothnessCurve.current,
                              label: l10n.smoothnessLabCurveCurrent,
                              preview: _curvePreview(
                                context,
                                NexSmoothnessCurve.current,
                                selected:
                                    lab.curve == NexSmoothnessCurve.current,
                              ),
                            ),
                            NexChoice(
                              value: NexSmoothnessCurve.fasterStart,
                              label: l10n.smoothnessLabCurveFasterStart,
                              preview: _curvePreview(
                                context,
                                NexSmoothnessCurve.fasterStart,
                                selected:
                                    lab.curve == NexSmoothnessCurve.fasterStart,
                              ),
                            ),
                            NexChoice(
                              value: NexSmoothnessCurve.softerEnd,
                              label: l10n.smoothnessLabCurveSofterEnd,
                              preview: _curvePreview(
                                context,
                                NexSmoothnessCurve.softerEnd,
                                selected:
                                    lab.curve == NexSmoothnessCurve.softerEnd,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        Text(
                          _curveDescription(l10n, lab.curve),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
                _card(context, [
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.smoothnessLabLoadTitle,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        NexChoiceCards<NexDetailLoadMode>(
                          selected: lab.loadMode,
                          onSelected: (mode) =>
                              unawaited(prefs.setSmoothnessLoadMode(mode)),
                          choices: [
                            NexChoice(
                              value: NexDetailLoadMode.immediate,
                              label: l10n.smoothnessLabLoadImmediate,
                              preview: _loadPreview(
                                context,
                                NexDetailLoadMode.immediate,
                                selected:
                                    lab.loadMode == NexDetailLoadMode.immediate,
                              ),
                            ),
                            NexChoice(
                              value: NexDetailLoadMode.deferredHeavy,
                              label: l10n.smoothnessLabLoadDeferred,
                              preview: _loadPreview(
                                context,
                                NexDetailLoadMode.deferredHeavy,
                                selected:
                                    lab.loadMode ==
                                    NexDetailLoadMode.deferredHeavy,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        Text(
                          _loadDescription(l10n, lab.loadMode),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
                if (widget.onMeasure != null) ...[
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure'),
                    onPressed: widget.onMeasure,
                    icon: const Icon(Icons.speed_rounded),
                    label: Text(l10n.smoothnessLabMeasure),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabMeasureHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                if (widget.onMeasureMotion != null) ...[
                  const SizedBox(height: NexSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure-scroll'),
                    onPressed: () =>
                        widget.onMeasureMotion!(NexMotionDiagnostic.scroll),
                    icon: const Icon(Icons.swap_vert_rounded),
                    label: Text(l10n.smoothnessLabScrollTitle),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabScrollHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure-pages'),
                    onPressed: () =>
                        widget.onMeasureMotion!(NexMotionDiagnostic.pages),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: Text(l10n.smoothnessLabPagesTitle),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabPagesHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: NexSpacing.xs),
                FilledButton.tonalIcon(
                  key: const ValueKey('smoothness-reset'),
                  onPressed: lab.isDefault
                      ? null
                      : () async {
                          nexTick();
                          await prefs.resetSmoothnessLab();
                          if (!context.mounted) return;
                          nexShowBanner(
                            context,
                            message: l10n.smoothnessLabResetDone,
                          );
                        },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(l10n.smoothnessLabReset),
                ),
                const SizedBox(height: NexSpacing.lg),
                Text(l10n.cardLabTitle, style: theme.textTheme.titleLarge),
                const SizedBox(height: NexSpacing.xs),
                Text(l10n.cardLabDescription, style: theme.textTheme.bodySmall),
                const SizedBox(height: NexSpacing.sm),
                _card(context, [
                  NexSwitchTile(
                    key: const ValueKey('card-lab-border'),
                    secondary: const Icon(Icons.border_outer),
                    title: Text(l10n.cardLabBorder),
                    value: prefs.cardAppearance.border,
                    onChanged: (value) =>
                        unawaited(prefs.setCardAppearanceBorder(value)),
                  ),
                  NexSwitchTile(
                    key: const ValueKey('card-lab-gradient'),
                    secondary: const Icon(Icons.gradient),
                    title: Text(l10n.cardLabGradient),
                    value: prefs.cardAppearance.gradient,
                    onChanged: (value) =>
                        unawaited(prefs.setCardAppearanceGradient(value)),
                  ),
                  _cardAppearanceSlider(
                    context,
                    key: const ValueKey('card-lab-intensity'),
                    label: l10n.cardLabIntensity,
                    value:
                        (prefs.cardAppearance.strengthFor(scheme.brightness) *
                                100)
                            .round(),
                    maximum: NexCardAppearance.maxTintPercent,
                    suffix: '%',
                    onChanged: (value) =>
                        unawaited(prefs.setCardAppearanceTint(value)),
                  ),
                  _cardAppearanceSlider(
                    context,
                    key: const ValueKey('card-lab-radius'),
                    label: l10n.cardLabRadius,
                    value:
                        prefs.cardAppearance.cornerRadius ??
                        NexRadius.xl.toInt(),
                    maximum: NexCardAppearance.maxCornerRadius,
                    overrideLabel: prefs.cardAppearance.cornerRadius == null
                        ? l10n.cardLabDefaultRadius
                        : null,
                    suffix: '',
                    onChanged: (value) =>
                        unawaited(prefs.setCardAppearanceRadius(value)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Text(
                      l10n.cardLabGridMedia,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ]),
                FilledButton.tonalIcon(
                  key: const ValueKey('card-lab-reset'),
                  onPressed: prefs.cardAppearance.isDefault
                      ? null
                      : () => unawaited(prefs.resetCardAppearance()),
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(l10n.cardLabReset),
                ),
                const SizedBox(height: NexSpacing.lg),
                const NexDisplayRateSection(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.curve, this.color);

  final Curve curve;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(2, size.height - 2);
    const steps = 20;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final x = 2 + (size.width - 4) * t;
      final y = size.height - 2 - (size.height - 4) * curve.transform(t);
      path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CurvePainter oldDelegate) =>
      oldDelegate.curve != curve || oldDelegate.color != color;
}
