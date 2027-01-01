import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/choice_cards.dart';
import '../widgets/nex_banner.dart';
import '../widgets/settings_group.dart';
import '../widgets/nex_capsule_slider.dart';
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

  Widget _card(String title, List<Widget> children) =>
      NexSettingsGroup(title: title, children: children);

  SliderThemeData _effectSliderTheme(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SliderTheme.of(context).copyWith(
      trackHeight: NexSpacing.sm,
      trackShape: const NexCapsuleTrack(ramp: true),
      activeTrackColor: scheme.primary,
      inactiveTrackColor: Color.alphaBlend(
        scheme.primary.withValues(alpha: .12),
        scheme.surfaceContainerHighest,
      ),
      thumbColor: Colors.white,
      thumbShape: NexCapsuleThumb(
        outline: Color.lerp(Colors.white, scheme.outline, .36)!,
        grip: nexReadableOn(scheme.onSurfaceVariant, Colors.white, ratio: 3),
        shadow: scheme.shadow.withValues(alpha: .14),
      ),
      tickMarkShape: SliderTickMarkShape.noTickMark,
    );
  }

  Widget _effectSliderWithReset({
    required Widget slider,
    required Key resetKey,
    required String tooltip,
    required VoidCallback? onReset,
  }) => Row(
    children: [
      Expanded(child: slider),
      IconButton(
        key: resetKey,
        tooltip: tooltip,
        icon: const Icon(Icons.restart_alt_rounded),
        onPressed: onReset,
      ),
    ],
  );

  Widget _blurStrength(BuildContext context, NexSmoothnessLabConfig lab) {
    final prefs = widget.preferences;
    final l10n = AppLocalizations.of(context);
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    String formatted(double value) =>
        nexDigits(value.toStringAsFixed(1), persian: persian);
    final label = l10n.smoothnessLabBlurStrength;
    return NexSettingsField(
      icon: Icons.tune,
      label: '$label · ${formatted(lab.depthBlurSigma)}',
      note: l10n.smoothnessLabDefaultValue(
        formatted(NexSmoothnessLabConfig.defaultBlurSigma),
      ),
      child: _effectSliderWithReset(
        resetKey: const ValueKey('smoothness-blur-sigma-reset'),
        tooltip: l10n.controlCenterReset,
        onReset: lab.depthBlurSigma == NexSmoothnessLabConfig.defaultBlurSigma
            ? null
            : () => unawaited(prefs.resetSmoothnessDepthBlurSigma()),
        slider: SliderTheme(
          data: _effectSliderTheme(context),
          child: Slider(
            key: const ValueKey('smoothness-blur-sigma-slider'),
            min: NexSmoothnessLabConfig.minBlurSigma,
            max: NexSmoothnessLabConfig.maxBlurSigma,
            divisions:
                ((NexSmoothnessLabConfig.maxBlurSigma -
                            NexSmoothnessLabConfig.minBlurSigma) *
                        2)
                    .round(),
            value: lab.depthBlurSigma,
            label: formatted(lab.depthBlurSigma),
            semanticFormatterCallback: formatted,
            onChanged: (value) =>
                unawaited(prefs.setSmoothnessDepthBlurSigma(value)),
          ),
        ),
      ),
    );
  }

  Widget _scrimStrength(BuildContext context, NexSmoothnessLabConfig lab) {
    final l10n = AppLocalizations.of(context);
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    String formatted(double value) =>
        nexDigits('${value.round()}', persian: persian) + (persian ? '٪' : '%');
    final label = l10n.smoothnessLabScrimStrength;
    return NexSettingsField(
      icon: Icons.brightness_4_outlined,
      label: '$label · ${formatted(lab.scrimPercent.toDouble())}',
      note: l10n.smoothnessLabScrimHint,
      child: _effectSliderWithReset(
        resetKey: const ValueKey('smoothness-scrim-reset'),
        tooltip: l10n.controlCenterReset,
        onReset: lab.scrimPercent == NexSmoothnessLabConfig.defaultScrimPercent
            ? null
            : () => unawaited(widget.preferences.resetSmoothnessScrimPercent()),
        slider: SliderTheme(
          data: _effectSliderTheme(context),
          child: Slider(
            key: const ValueKey('smoothness-scrim-slider'),
            max: NexSmoothnessLabConfig.maxScrimPercent.toDouble(),
            divisions: NexSmoothnessLabConfig.maxScrimPercent,
            value: lab.scrimPercent.toDouble(),
            label: formatted(lab.scrimPercent.toDouble()),
            semanticFormatterCallback: formatted,
            onChanged: (value) => unawaited(
              widget.preferences.setSmoothnessScrimPercent(value.round()),
            ),
          ),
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
                _card(l10n.smoothnessLabEffects, [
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
                  if (lab.depthBlurEnabled) ...[
                    NexSettingsField(
                      icon: Icons.blur_on_outlined,
                      label: l10n.smoothnessLabBlurEngine,
                      note: lab.liveDepthBlur
                          ? l10n.smoothnessLabLiveBlurHint
                          : l10n.smoothnessLabOptimizedBlurHint,
                      child: NexSettingsChoices<bool>(
                        key: const ValueKey('smoothness-blur-engine'),
                        selected: lab.liveDepthBlur,
                        onSelected: (value) =>
                            unawaited(prefs.setSmoothnessLiveDepthBlur(value)),
                        options: [
                          NexSettingOption(
                            false,
                            l10n.smoothnessLabOptimizedBlur,
                          ),
                          NexSettingOption(true, l10n.smoothnessLabLiveBlur),
                        ],
                      ),
                    ),
                    _blurStrength(context, lab),
                    NexSettingsField(
                      icon: Icons.timelapse_outlined,
                      label: l10n.smoothnessLabBlurTransition,
                      child: NexSettingsChoices<bool>(
                        key: const ValueKey('smoothness-blur-transition'),
                        selected: lab.gradualDepthBlur,
                        onSelected: (value) => unawaited(
                          prefs.setSmoothnessGradualDepthBlur(value),
                        ),
                        options: [
                          NexSettingOption(true, l10n.smoothnessLabGradualBlur),
                          NexSettingOption(
                            false,
                            l10n.smoothnessLabInstantBlur,
                          ),
                        ],
                      ),
                    ),
                  ],
                  _scrimStrength(context, lab),
                ]),
                _card(l10n.smoothnessLabTiming, [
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
                          compact: true,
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
                _card(l10n.smoothnessLabDetailLoading, [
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
                          compact: true,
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
                if (widget.onMeasure != null || widget.onMeasureMotion != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                    child: Text(
                      l10n.smoothnessLabMeasurements,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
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
