part of '../timeline_screen.dart';

extension _TimelineSmoothnessMeasurement on TimelineScreenState {
  /// Runs on the person's actual Home and real note-detail route, with no
  /// changes to stored preferences, library data or last-opened bookkeeping.
  Future<void> _measureSmoothness() async {
    if (!mounted || _measuringSmoothness) return;
    final l10n = AppLocalizations.of(context);
    final home = _route;
    final source = _noteDepth.currentState;
    Note? note;
    for (final candidate in _model.notes) {
      if (candidate.type != NoteType.text || candidate.dueAt != null) continue;
      note ??= candidate;
      if (candidate.attachmentCount == 0) {
        note = candidate;
        break;
      }
    }
    if (note == null ||
        source == null ||
        home == null ||
        !home.isCurrent ||
        widget.locked ||
        _searching ||
        _selected.isNotEmpty ||
        _claimedByOverlay() ||
        NexDesktopScope.isDesktop(context) ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.highContrastOf(context)) {
      nexShowBanner(context, message: l10n.smoothnessLabMeasureUnavailable);
      return;
    }

    final display = View.of(context).display;
    final refreshRate = display.refreshRate;
    final base = widget.preferences.smoothnessLab;
    final cases = nexMeasurementCases(base);
    final trace = NexFrameTrace();
    final opening = List.generate(cases.length, (_) => <NexFrameWindow>[]);
    final closing = List.generate(cases.length, (_) => <NexFrameWindow>[]);
    var interrupted = false;
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) interrupted = true;
      },
    );
    final navigator = Navigator.of(context);
    _measuringSmoothness = true;
    try {
      trace.start();

      bool ready() =>
          mounted && !interrupted && !widget.locked && home.isCurrent;
      try {
        // Keep navigation and the first Home layout out of the samples.
        await Future<void>.delayed(const Duration(milliseconds: 400));
        // One warm-up per case and four measured repetitions. Reverse the order
        // on alternate repetitions to reduce cache/temperature ordering bias.
        for (var pass = 0; pass <= 4 && ready(); pass++) {
          final order = pass.isEven
              ? List.generate(cases.length, (i) => i)
              : List.generate(cases.length, (i) => cases.length - 1 - i);
          for (final i in order) {
            if (!ready()) {
              interrupted = true;
              break;
            }
            final pair = await _measureSmoothnessPair(
              navigator: navigator,
              source: source,
              note: note,
              config: cases[i],
              cancelled: () => !mounted || interrupted || widget.locked,
            );
            if (pair == null) {
              interrupted = true;
              break;
            }
            if (pass > 0) {
              opening[i].add(pair.open);
              closing[i].add(pair.close);
            }
            await Future<void>.delayed(const Duration(milliseconds: 180));
          }
        }
        // Engine callbacks in a release build can be batched for about a
        // second after the last rendered frame.
        await Future<void>.delayed(const Duration(milliseconds: 1600));
      } on Object {
        interrupted = true;
      } finally {
        trace.stop();
        lifecycle.dispose();
      }

      if (!mounted || widget.locked || !home.isCurrent) return;
      if (interrupted || opening.any((samples) => samples.length != 4)) {
        nexShowBanner(context, message: l10n.smoothnessLabMeasureInterrupted);
        return;
      }

      final mode = kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug';
      final prefs = widget.preferences;
      final brightness = Theme.of(context).brightness.name;
      final report = StringBuffer()
        ..writeln('Nex $nexAppVersion detail frame diagnostic ($mode)')
        ..writeln(
          'Home: ${prefs.timelineGrid ? 'grid' : 'list'} '
          '(${prefs.cardDensity.name}), '
          'theme ${prefs.effectiveThemePreset}/$brightness, '
          'glass ${prefs.effectiveLiquidGlass ? 'ON' : 'OFF'}, '
          'damavand ${prefs.showDamavand ? 'ON' : 'OFF'}',
        )
        ..writeln(
          'Note: text (${note.content?.length ?? 0} chars, '
          '${note.attachmentCount} attachments)',
        )
        ..writeln(
          'Display reported: ${refreshRate.toStringAsFixed(1)} Hz '
          '(end: ${View.of(context).display.refreshRate.toStringAsFixed(1)} Hz); '
          'captured ${trace.totalFrames} frames',
        )
        ..writeln(
          'Open ${base.openDurationMs} ms / close ${base.closeDurationMs} ms; '
          'curve ${base.curve.wireName}; load ${base.loadMode.wireName}',
        )
        ..writeln('4 repeats per case, warm-up excluded. Same modal scrim.')
        ..writeln(
          'UI/raster over nominal refresh budget, not display FPS. '
          'Long gaps: vsync >1.5 nominal refresh intervals. '
          'Raster output uses completion intervals within each run. '
          'First raster includes start-up latency. Screen presentation is unknown.',
        );
      for (final (i, config) in cases.indexed) {
        report
          ..writeln()
          ..writeln(
            'Depth ${config.depthEnabled ? 'ON' : 'OFF'}, '
            'blur ${config.depthBlurEnabled ? 'ON' : 'OFF'}',
          )
          ..writeln('OPEN: ${trace.stats(opening[i], refreshRate).summary}')
          ..writeln('CLOSE: ${trace.stats(closing[i], refreshRate).summary}');
      }
      final result = report.toString();
      await nexShowDialog<void>(
        context: context,
        builder: (dialogContext) => NexAlertDialog(
          title: Text(l10n.smoothnessLabMeasure),
          scrollable: true,
          content: NexDialogBody(
            child: SelectableText(result, textDirection: TextDirection.ltr),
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
                if (!mounted) return;
                await nexCopy(context, result);
              },
              child: Text(l10n.copy),
            ),
          ],
        ),
      );
    } finally {
      _measuringSmoothness = false;
    }
  }

  Future<void> _finishPendingFrame() async {
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase != SchedulerPhase.idle ||
        binding.hasScheduledFrame) {
      await binding.endOfFrame.timeout(const Duration(seconds: 2));
    }
  }

  Future<({NexFrameWindow open, NexFrameWindow close})?>
  _measureSmoothnessPair({
    required NavigatorState navigator,
    required NexNoteDepthSurfaceState source,
    required Note note,
    required NexSmoothnessLabConfig config,
    required bool Function() cancelled,
  }) async {
    final routeReady = Completer<ModalRoute<dynamic>>();
    final openWatch = Stopwatch()..start();
    final openStart = DateTime.now().microsecondsSinceEpoch;
    final sheet = nexShowNoteDepthSheet<DetailResult>(
      context: context,
      source: source,
      customAccent:
          widget.preferences.accentSeed != null ||
          widget.preferences.effectiveThemePreset != 'classic',
      config: config,
      onRoute: (route) {
        if (!routeReady.isCompleted) routeReady.complete(route);
      },
      builder: (_) => NexSmoothnessLabScope.value(
        config: config,
        child: RepaintBoundary(
          key: const ValueKey('note-detail-paint'),
          child: AbsorbPointer(
            child: NoteDetailSheet(
              services: widget.services,
              preferences: widget.preferences,
              noteId: note.id,
              initialNote: note,
            ),
          ),
        ),
      ),
    );
    ModalRoute<dynamic>? route;
    try {
      final ready = await Future.any<ModalRoute<dynamic>?>([
        routeReady.future,
        sheet.then((_) => null),
      ]).timeout(const Duration(seconds: 5));
      if (ready == null) return null;
      route = ready;
      final animation = route.animation;
      if (animation == null || cancelled()) return null;
      final opened = Completer<bool>();
      void status(AnimationStatus status) {
        if (opened.isCompleted) return;
        if (status == AnimationStatus.completed) {
          opened.complete(true);
        } else if (status == AnimationStatus.dismissed ||
            status == AnimationStatus.reverse) {
          opened.complete(false);
        }
      }

      animation.addStatusListener(status);
      status(animation.status);
      bool completed;
      try {
        completed = await Future.any<bool>([
          opened.future,
          sheet.then((_) => false),
        ]).timeout(const Duration(seconds: 5));
      } finally {
        animation.removeStatusListener(status);
      }
      if (!completed || cancelled()) return null;
      await _finishPendingFrame();
      openWatch.stop();
      final openEnd = DateTime.now().microsecondsSinceEpoch;
      if (cancelled()) return null;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (cancelled() ||
          !route.isCurrent ||
          animation.status != AnimationStatus.completed) {
        return null;
      }
      final closeWatch = Stopwatch()..start();
      final closeStart = DateTime.now().microsecondsSinceEpoch;
      navigator.pop();
      await route.completed.timeout(const Duration(seconds: 5));
      // Include scheduled teardown work in both the elapsed time and
      // the frame window. Do not request extra frames to sample an idle UI.
      await _finishPendingFrame();
      closeWatch.stop();
      final closeEnd = DateTime.now().microsecondsSinceEpoch;
      if (cancelled()) return null;
      return (
        open: (
          startWallUs: openStart,
          endWallUs: openEnd,
          elapsedUs: openWatch.elapsedMicroseconds,
        ),
        close: (
          startWallUs: closeStart,
          endWallUs: closeEnd,
          elapsedUs: closeWatch.elapsedMicroseconds,
        ),
      );
    } finally {
      // Do not pop unrelated routes after a lock, cancellation or OS intent.
      if (route?.isCurrent == true && navigator.mounted) {
        navigator.pop();
        await route!.completed.timeout(const Duration(seconds: 5));
      }
    }
  }
}
