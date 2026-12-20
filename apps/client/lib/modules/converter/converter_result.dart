import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_outcome.dart';

class ConverterResult extends StatelessWidget {
  const ConverterResult({super.key, required this.outcome, required this.icon});

  final ConverterOutcome outcome;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = converterInk(context);
    final heading = Directionality.of(context) == TextDirection.rtl
        ? outcome.eyebrow.replaceAll('→', '←')
        : outcome.eyebrow;
    final details = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return Semantics(
        liveRegion: true,
        child: Text(
          outcome.headline,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            color: accent,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }
    return Column(
      children: [
        const SizedBox(height: NexSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: NexSpacing.sm),
            Flexible(
              child: Text(
                heading,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(color: accent),
              ),
            ),
          ],
        ),
        const SizedBox(height: NexSpacing.sm),
        Semantics(
          label: '$heading: ${outcome.headline}',
          excludeSemantics: true,
          child: Text(
            outcome.headline,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: NexSpacing.xs),
        Text(outcome.caption, textAlign: TextAlign.center, style: details),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: CustomPaint(
            size: const Size(216, 14),
            painter: _ScaleMarks(accent),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 6,
          children: [
            for (final fact in outcome.chips)
              Text(
                fact,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
          ],
        ),
      ],
    );
  }
}

// A fixed centre mark separates the reading from its equivalents.
class _ScaleMarks extends CustomPainter {
  const _ScaleMarks(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..strokeCap = StrokeCap.round;
    for (var i = -16; i <= 16; i++) {
      final x = size.width * (i + 16) / 32;
      final half = i == 0
          ? 7.0
          : i % 4 == 0
          ? 4.5
          : 2.0;
      pen
        ..strokeWidth = i == 0 ? 3 : 1.6
        ..color = color.withValues(alpha: i == 0 ? 1 : 0.54 - i.abs() * 0.028);
      canvas.drawLine(Offset(x, 7 - half), Offset(x, 7 + half), pen);
    }
  }

  @override
  bool shouldRepaint(_ScaleMarks oldDelegate) => oldDelegate.color != color;
}

Color converterInk(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Color.lerp(
    nexModuleAccent(context, 'converter'),
    scheme.onSurface,
    scheme.brightness == Brightness.light ? 0.36 : 0.2,
  )!;
}
