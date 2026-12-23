part of '../timeline_screen.dart';

extension _TimelineSmoothnessMeasurement on TimelineScreenState {
  /// Runs on the person's actual Home and real note-detail route, with no
  /// changes to stored preferences, library data or last-opened bookkeeping.
  Future<void> _measureSmoothness() async {
    if (!mounted || _measuringSmoothness) return;
    final l10n = AppLocalizations.of(context);
    final home = ModalRoute.of(context);
    final source = _noteDepth.currentState;
    final note = _model.notes.where((note) {
      return note.type == NoteType.text && note.dueAt == null;
    }).firstOrNull;
    if (note == null ||
        source == null ||
        home == null ||
        !home.isCurrent ||
        widget.locked ||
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
    trace.start();

    bool ready() => mounted && !interrupted && !widget.locked && home.isCurrent;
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
      _measuringSmoothness = false;
    }

    if (!mounted || widget.locked || !home.isCurrent) return;
    if (interrupted || opening.any((samples) => samples.length != 4)) {
      nexShowBanner(context, message: l10n.smoothnessLabMeasureInterrupted);
      return;
    }

    final report = StringBuffer()
      ..writeln('Nex detail frame diagnostic (real Home / text note)')
      ..writeln(
        'Display reported: ${refreshRate.toStringAsFixed(1)} Hz '
        '(end: ${View.of(context).display.refreshRate.toStringAsFixed(1)} Hz)',
      )
      ..writeln(
        'Open ${base.openDurationMs} ms / close ${base.closeDurationMs} ms',
      )
      ..writeln(
        'Curve: ${base.curve.wireName}; load: ${base.loadMode.wireName}',
      )
      ..writeln('4 repeats per case, warm-up excluded. Same modal scrim.')
      ..writeln('UI/raster over nominal refresh budget, not display FPS.')
      ..writeln('Long gaps: >1.5 nominal refresh intervals.');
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
      builder: (dialogContext) => AlertDialog(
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
              await Clipboard.setData(ClipboardData(text: result));
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
            },
            child: Text(l10n.copy),
          ),
        ],
      ),
    );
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
    final openStart = developer.Timeline.now;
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
      final openEnd = developer.Timeline.now;
      if (!completed || cancelled()) return null;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (cancelled() ||
          !route.isCurrent ||
          animation.status != AnimationStatus.completed) {
        return null;
      }
      final closeStart = developer.Timeline.now;
      navigator.pop();
      await route.completed.timeout(const Duration(seconds: 5));
      final closeEnd = developer.Timeline.now;
      if (cancelled()) return null;
      return (
        open: (start: openStart, end: openEnd),
        close: (start: closeStart, end: closeEnd),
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
