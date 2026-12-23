import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_ui/nex_ui.dart';

import '../platform/nex_preferences.dart';
import '../widgets/choice_cards.dart';
import '../widgets/feature_label.dart';
import '../widgets/nex_banner.dart';

/// Marks the temporary Smoothness lab row and page header.
class SmoothnessLabTempBadge extends StatelessWidget {
  const SmoothnessLabTempBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(NexRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.sm,
          vertical: 2,
        ),
        child: Text(
          nexLabel(context, 'Temporary', 'موقت'),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: scheme.onTertiaryContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Temporary diagnostic screen for testing what drives perceived lag when
/// opening or closing a note detail panel.
class SmoothnessLabScreen extends StatefulWidget {
  const SmoothnessLabScreen({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  State<SmoothnessLabScreen> createState() => _SmoothnessLabScreenState();
}

class _SmoothnessLabScreenState extends State<SmoothnessLabScreen> {
  String _durationText(BuildContext context, int ms) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final value = nexDigits('$ms', persian: persian);
    return persian ? '$value میلی‌ثانیه' : '$value ms';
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
    BuildContext context, {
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
    final formatted = _durationText(context, valueMs);
    final defaultText = _durationText(context, defaultMs);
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
                    nexLabel(
                      context,
                      'Default: $defaultText',
                      'پیش‌فرض: $defaultText',
                    ),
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
                  _durationText(context, raw.round()),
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

  String _curveDescription(
    BuildContext context,
    NexSmoothnessCurve curve,
  ) => switch (curve) {
    NexSmoothnessCurve.current => nexLabel(
      context,
      'Current curve (easeOutCubic) for open, system decelerate for close.',
      'منحنی فعلی (easeOutCubic) برای بازشدن و منحنی پیش‌فرض برای بسته‌شدن.',
    ),
    NexSmoothnessCurve.fasterStart => nexLabel(
      context,
      'Emphasized decelerate: quicker launch right after tapping a card.',
      'شروع سریع‌تر: حرکت تندتر بلافاصله پس از لمس کارت.',
    ),
    NexSmoothnessCurve.softerEnd => nexLabel(
      context,
      'easeOutQuint: longer, gentler settling near the end of the motion.',
      'پایان نرم‌تر: توقف تدریجی‌تر و آرام‌تر در انتهای حرکت.',
    ),
  };

  String _loadDescription(BuildContext context, NexDetailLoadMode mode) =>
      switch (mode) {
        NexDetailLoadMode.immediate => nexLabel(
          context,
          'Current behavior: builds the full detail body on the first frame.',
          'رفتار فعلی: ساخت کامل محتوای یادداشت در همان فریم اول.',
        ),
        NexDetailLoadMode.deferredHeavy => nexLabel(
          context,
          'Shows the frame and actions immediately, then builds heavy content after the opening animation finishes.',
          'نمایش فوری قاب و دکمه‌ها و به‌تعویق‌انداختن ساخت محتوای سنگین تا پایان انیمیشن بازشدن.',
        ),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prefs = widget.preferences;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final lab = prefs.smoothnessLab;
        return Scaffold(
          appBar: NexAppBar(
            title: Text(nexLabel(context, 'Smoothness lab', 'آزمایش روانی')),
            actions: const [
              Padding(
                padding: EdgeInsetsDirectional.only(end: NexSpacing.md),
                child: Center(child: SmoothnessLabTempBadge()),
              ),
            ],
          ),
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
                          nexLabel(
                            context,
                            'Temporary diagnostic tool for note-detail open and close transitions. Every change applies immediately and leaves Hold Menu and other animations untouched.',
                            'ابزار موقت عیب‌یابی برای بررسی روانی باز و بسته‌شدن پنل جزئیات یادداشت. هر تغییر فوراً اعمال می‌شود و منوی نگه‌داشتن و سایر انیمیشن‌ها بدون تغییر می‌مانند.',
                          ),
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
                    title: Text(
                      nexLabel(
                        context,
                        'Background depth effect',
                        'افکت عمق صفحهٔ زیرین',
                      ),
                    ),
                    subtitle: Text(
                      nexLabel(
                        context,
                        'Scale and round the page behind the detail panel',
                        'عقب‌نشینی و گردشدن گوشه‌های صفحهٔ پشت پنل جزئیات',
                      ),
                    ),
                    value: lab.depthEnabled,
                    onChanged: (value) =>
                        unawaited(prefs.setSmoothnessDepthEnabled(value)),
                  ),
                  Opacity(
                    opacity: lab.depthEnabled ? 1 : 0.48,
                    child: NexSwitchTile(
                      key: const ValueKey('smoothness-blur-switch'),
                      secondary: const Icon(Icons.blur_on_outlined),
                      title: Text(
                        nexLabel(context, 'Depth blur', 'بلور افکت عمق'),
                      ),
                      subtitle: Text(
                        lab.depthEnabled
                            ? nexLabel(
                                context,
                                'Blur the visible area above the panel',
                                'محوکردن بخش قابل‌مشاهدهٔ بالای پنل',
                              )
                            : nexLabel(
                                context,
                                'Turn on background depth effect first',
                                'ابتدا افکت عمق صفحهٔ زیرین را روشن کنید',
                              ),
                      ),
                      value: lab.depthBlurEnabled,
                      onChanged: lab.depthEnabled
                          ? (value) => unawaited(
                              prefs.setSmoothnessDepthBlurEnabled(value),
                            )
                          : null,
                    ),
                  ),
                ]),
                _card(context, [
                  _durationSlider(
                    context,
                    sliderKey: const ValueKey(
                      'smoothness-open-duration-slider',
                    ),
                    label: nexLabel(context, 'Open duration', 'مدت بازشدن'),
                    valueMs: lab.openDurationMs,
                    defaultMs: NexSmoothnessLabConfig.defaultOpenDurationMs,
                    onChanged: (ms) =>
                        unawaited(prefs.setSmoothnessOpenDurationMs(ms)),
                  ),
                  _durationSlider(
                    context,
                    sliderKey: const ValueKey(
                      'smoothness-close-duration-slider',
                    ),
                    label: nexLabel(context, 'Close duration', 'مدت بسته‌شدن'),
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
                          nexLabel(context, 'Animation curve', 'منحنی انیمیشن'),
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
                              label: nexLabel(context, 'Current', 'فعلی'),
                              preview: _curvePreview(
                                context,
                                NexSmoothnessCurve.current,
                                selected:
                                    lab.curve == NexSmoothnessCurve.current,
                              ),
                            ),
                            NexChoice(
                              value: NexSmoothnessCurve.fasterStart,
                              label: nexLabel(
                                context,
                                'Faster start',
                                'سریع‌تر در شروع',
                              ),
                              preview: _curvePreview(
                                context,
                                NexSmoothnessCurve.fasterStart,
                                selected:
                                    lab.curve == NexSmoothnessCurve.fasterStart,
                              ),
                            ),
                            NexChoice(
                              value: NexSmoothnessCurve.softerEnd,
                              label: nexLabel(
                                context,
                                'Softer end',
                                'نرم‌تر در پایان',
                              ),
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
                          _curveDescription(context, lab.curve),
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
                          nexLabel(
                            context,
                            'Detail loading',
                            'بارگذاری جزئیات',
                          ),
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
                              label: nexLabel(context, 'Current', 'حالت فعلی'),
                              preview: _loadPreview(
                                context,
                                NexDetailLoadMode.immediate,
                                selected:
                                    lab.loadMode == NexDetailLoadMode.immediate,
                              ),
                            ),
                            NexChoice(
                              value: NexDetailLoadMode.deferredHeavy,
                              label: nexLabel(
                                context,
                                'After animation',
                                'پس از پایان انیمیشن',
                              ),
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
                          _loadDescription(context, lab.loadMode),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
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
                            message: nexLabel(
                              context,
                              'Smoothness lab reset to defaults',
                              'تنظیمات آزمایش روانی به پیش‌فرض بازگشت',
                            ),
                          );
                        },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(
                    nexLabel(context, 'Reset to defaults', 'بازگشت به پیش‌فرض'),
                  ),
                ),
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
