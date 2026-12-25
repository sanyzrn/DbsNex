import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kProfileMode, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../app_version.dart';
import '../l10n/app_localizations.dart';
import '../platform/smoothness_measurement.dart';
import '../widgets/copy_feedback.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';

/// Live native display-rate card, Choreographer callback probe, and entry point
/// for the minimal animation benchmark inside the hidden Developer Lab.
class NexDisplayRateSection extends StatefulWidget {
  const NexDisplayRateSection({super.key});

  @override
  State<NexDisplayRateSection> createState() => _NexDisplayRateSectionState();
}

class _NexDisplayRateSectionState extends State<NexDisplayRateSection> {
  NexDisplaySnapshot? _snapshot;
  NexChoreographerProbeResult? _lastProbe;
  bool _loaded = false;
  bool _probing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refresh());
    });
  }

  Future<void> _refresh() async {
    final snapshot = await NexDisplayDiagnostics.snapshot();
    if (!mounted) return;
    setState(() {
      _snapshot = snapshot;
      _loaded = true;
    });
  }

  Future<void> _runChoreographerProbe() async {
    if (_probing) return;
    final l10n = AppLocalizations.of(context);
    final flutterHz = View.of(context).display.refreshRate;
    setState(() => _probing = true);
    NexChoreographerProbeResult? result;
    NexDisplaySnapshot? snapshot;
    try {
      result = await NexDisplayDiagnostics.runChoreographerProbe();
      snapshot = await NexDisplayDiagnostics.snapshot();
    } finally {
      if (mounted) {
        setState(() {
          _probing = false;
          if (snapshot != null) {
            _snapshot = snapshot;
            _loaded = true;
          }
          if (result != null) _lastProbe = result;
        });
      }
    }
    if (!mounted) return;
    if (result == null) {
      nexShowBanner(
        context,
        message: l10n.smoothnessLabChoreographerUnavailable,
      );
      return;
    }
    final mode = kReleaseMode
        ? 'release'
        : kProfileMode
        ? 'profile'
        : 'debug';
    final report = StringBuffer()
      ..writeln('Nex $nexAppVersion Choreographer idle probe ($mode)')
      ..writeln(
        (_snapshot ?? const NexDisplaySnapshot()).formatSummary(
          flutterRefreshRate: flutterHz,
        ),
      )
      ..writeln(result.formatSummary(label: 'Idle Choreographer'));
    final text = report.toString().trimRight();
    await nexShowDialog<void>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(l10n.smoothnessLabChoreographerTitle),
        scrollable: true,
        content: NexDialogBody(
          child: SelectableText(text, textDirection: TextDirection.ltr),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              MaterialLocalizations.of(dialogContext).closeButtonLabel,
            ),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              if (mounted) await nexCopy(context, text);
            },
            child: Text(l10n.copy),
          ),
        ],
      ),
    );
  }

  void _openMinimalBenchmark() {
    unawaited(
      Navigator.of(context).push<void>(
        NexPageRoute<void>(
          builder: (_) => const NexMinimalMotionBenchmarkScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final flutterHz = View.of(context).display.refreshRate;
    final readingText = _snapshot != null
        ? _snapshot!.formatSummary(flutterRefreshRate: flutterHz)
        : 'Flutter View.display: ${flutterHz.toStringAsFixed(1)} Hz\n'
              '${_loaded ? l10n.smoothnessLabDisplayUnavailable : '...'}';
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexSurface(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.monitor_heart_outlined,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.smoothnessLabDisplayTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('display-diagnostics-copy'),
                    tooltip: l10n.copy,
                    onPressed: _probing
                        ? null
                        : () => unawaited(nexCopy(context, readingText)),
                    icon: const Icon(Icons.copy_outlined, size: 20),
                  ),
                  IconButton(
                    key: const ValueKey('display-diagnostics-refresh'),
                    tooltip: l10n.smoothnessLabDisplayRefresh,
                    onPressed: _probing ? null : () => unawaited(_refresh()),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: NexSpacing.xs),
              Text(
                readingText,
                key: const ValueKey('display-diagnostics-reading'),
                textDirection: TextDirection.ltr,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (_lastProbe != null) ...[
                const SizedBox(height: NexSpacing.xs),
                Text(
                  _lastProbe!.formatSummary(label: 'Last idle probe'),
                  key: const ValueKey('display-diagnostics-last-probe'),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              const SizedBox(height: NexSpacing.sm),
              FilledButton.tonalIcon(
                key: const ValueKey('smoothness-choreographer-probe'),
                onPressed: _probing
                    ? null
                    : () => unawaited(_runChoreographerProbe()),
                icon: const Icon(Icons.timer_outlined),
                label: Text(
                  _probing
                      ? l10n.smoothnessLabChoreographerRunning
                      : l10n.smoothnessLabChoreographerTitle,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.xs),
                child: Text(
                  l10n.smoothnessLabChoreographerHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.sm),
              FilledButton.tonalIcon(
                key: const ValueKey('smoothness-minimal-benchmark'),
                onPressed: _probing ? null : _openMinimalBenchmark,
                icon: const Icon(Icons.animation_rounded),
                label: Text(l10n.smoothnessLabMinimalBenchTitle),
              ),
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.xs),
                child: Text(
                  l10n.smoothnessLabMinimalBenchHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zero-overhead single-rect animation benchmark pushed via [NexPageRoute].
/// Isolates platform VSync/display cadence from Home cards, blur, and glass.
class NexMinimalMotionBenchmarkScreen extends StatefulWidget {
  const NexMinimalMotionBenchmarkScreen({super.key});

  @override
  State<NexMinimalMotionBenchmarkScreen> createState() =>
      _NexMinimalMotionBenchmarkScreenState();
}

class _NexMinimalMotionBenchmarkScreenState
    extends State<NexMinimalMotionBenchmarkScreen>
    with SingleTickerProviderStateMixin {
  static const _runDuration = Duration(seconds: 2);
  static const _releaseFlushDelay = Duration(seconds: 1);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _runDuration,
  );
  bool _running = false;
  String? _report;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_running) return;
    final l10n = AppLocalizations.of(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      nexShowBanner(
        context,
        message: l10n.smoothnessLabMinimalBenchReducedMotion,
      );
      return;
    }
    final flutterStartHz = View.of(context).display.refreshRate;
    setState(() {
      _running = true;
      _report = null;
    });
    final trace = NexFrameTrace();
    try {
      final nativeStart = await NexDisplayDiagnostics.snapshot();
      final idleProbe = await NexDisplayDiagnostics.runChoreographerProbe(
        durationMs: 1000,
      );
      if (!mounted) return;
      trace.start();
      final activeProbeFuture = NexDisplayDiagnostics.runChoreographerProbe(
        durationMs: 1800,
      );
      final watch = Stopwatch()..start();
      final startWallUs = DateTime.now().microsecondsSinceEpoch;
      await _controller.forward(from: 0);
      watch.stop();
      final endWallUs = DateTime.now().microsecondsSinceEpoch;
      final nativeActive = await NexDisplayDiagnostics.snapshot();
      final activeProbe = await activeProbeFuture;
      if (kReleaseMode) {
        await Future<void>.delayed(_releaseFlushDelay);
      }
      trace.stop();
      if (!mounted) return;
      final nativeEnd = await NexDisplayDiagnostics.snapshot();
      if (!mounted) return;
      final flutterEndHz = View.of(context).display.refreshRate;
      final budget = nexDiagnosticBudgetRefreshRate(
        active: nativeActive,
        start: nativeStart,
        end: nativeEnd,
        fallbackHz: flutterStartHz,
      );
      final stats = trace.stats([
        (
          startWallUs: startWallUs,
          endWallUs: endWallUs,
          elapsedUs: watch.elapsedMicroseconds,
        ),
      ], budget.refreshRate);
      final mode = kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug';
      final buf = StringBuffer()
        ..writeln('Nex $nexAppVersion minimal animation benchmark ($mode)')
        ..writeln(
          'Flutter View.display: ${flutterStartHz.toStringAsFixed(1)} Hz '
          '(end: ${flutterEndHz.toStringAsFixed(1)} Hz); '
          'captured ${trace.totalFrames} frames',
        );
      if (nativeStart != null) {
        buf.writeln('Start ${nativeStart.compactLine}');
      }
      if (nativeActive != null) {
        buf.writeln('Active ${nativeActive.compactLine}');
      }
      if (nativeEnd != null) {
        buf.writeln('End ${nativeEnd.compactLine}');
      }
      buf.writeln(nexFormatBudgetRefreshLine(budget));
      if (idleProbe != null) {
        buf.writeln(idleProbe.formatSummary(label: 'Idle Choreographer'));
      }
      if (activeProbe != null) {
        buf.writeln(activeProbe.formatSummary(label: 'Active Choreographer'));
      }
      buf.writeln('Minimal rect (2.0 s): ${stats.summary}');
      setState(() => _report = buf.toString().trimRight());
    } finally {
      trace.stop();
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const boxSize = 40.0;
    final travel = math
        .min(
          200.0,
          MediaQuery.sizeOf(context).width - NexSpacing.md * 4 - boxSize,
        )
        .clamp(0.0, 200.0);
    final dir = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(l10n.smoothnessLabMinimalBenchTitle),
        actions: [
          if (_report != null)
            IconButton(
              key: const ValueKey('minimal-bench-copy'),
              tooltip: l10n.copy,
              onPressed: () => unawaited(nexCopy(context, _report!)),
              icon: const Icon(Icons.copy_outlined),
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
            Text(
              l10n.smoothnessLabMinimalBenchHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            NexSurface(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(NexRadius.lg),
              padding: const EdgeInsets.all(NexSpacing.md),
              child: SizedBox(
                height: boxSize + NexSpacing.md,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Semantics(
                    label: l10n.smoothnessLabMinimalBenchVisualLabel,
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          final t = _controller.value;
                          final tri = t <= 0.5 ? t * 2 : (1 - t) * 2;
                          return Transform.translate(
                            offset: Offset(tri * travel * dir, 0),
                            child: child,
                          );
                        },
                        child: CustomPaint(
                          size: const Size.square(boxSize),
                          painter: _MinimalRectPainter(scheme.primary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            FilledButton.icon(
              key: const ValueKey('minimal-bench-run'),
              onPressed: _running ? null : () => unawaited(_run()),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(
                _running
                    ? l10n.smoothnessLabMinimalBenchRunning
                    : l10n.smoothnessLabMinimalBenchRun,
              ),
            ),
            if (_report != null) ...[
              const SizedBox(height: NexSpacing.md),
              NexSurface(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.lg),
                padding: const EdgeInsets.all(NexSpacing.md),
                child: SelectableText(
                  _report!,
                  key: const ValueKey('minimal-bench-report'),
                  textDirection: TextDirection.ltr,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MinimalRectPainter extends CustomPainter {
  const _MinimalRectPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(NexRadius.sm)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MinimalRectPainter oldDelegate) =>
      oldDelegate.color != color;
}
