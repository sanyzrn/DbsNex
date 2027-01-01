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
    final nativeStart = await NexDisplayDiagnostics.snapshot();
    if (!mounted || widget.locked || !home.isCurrent) return;
    final base = widget.preferences.smoothnessLab;
    final cases = nexMeasurementCases(base);
    final trace = NexFrameTrace();
    final opening = List.generate(cases.length, (_) => <NexFrameWindow>[]);
    final closing = List.generate(cases.length, (_) => <NexFrameWindow>[]);
    NexDisplaySnapshot? nativeActive;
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
      late final int priorRequests;

      bool ready() =>
          mounted && !interrupted && !widget.locked && home.isCurrent;
      try {
        // Keep navigation and the first Home layout out of the samples.
        await Future<void>.delayed(const Duration(milliseconds: 400));
        priorRequests = nexDepthSheetRequests;
        // One first sample per case and four warm repeats. Reverse the order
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
            opening[i].add(pair.open);
            closing[i].add(pair.close);
            await Future<void>.delayed(const Duration(milliseconds: 180));
          }
        }
        // Sample native display rate right after active animations finish and
        // before the idle flush delay so adaptive/LTPO panels do not read an
        // idle rate.
        if (ready()) {
          nativeActive = await NexDisplayDiagnostics.snapshot();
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
      if (interrupted ||
          opening.any((samples) => samples.length != 5) ||
          nexDepthSheetRequests != priorRequests + cases.length * 5) {
        nexShowBanner(context, message: l10n.smoothnessLabMeasureInterrupted);
        return;
      }

      final nativeEnd = await NexDisplayDiagnostics.snapshot();
      if (!mounted || widget.locked || !home.isCurrent) return;
      final budget = nexDiagnosticBudgetRefreshRate(
        active: nativeActive,
        start: nativeStart,
        end: nativeEnd,
        fallbackHz: refreshRate,
      );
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
        );
      if (nativeStart != null) {
        report.writeln('Start ${nativeStart.compactLine}');
      }
      if (nativeActive != null) {
        report.writeln('Active ${nativeActive.compactLine}');
      }
      if (nativeEnd != null) {
        report.writeln('End ${nativeEnd.compactLine}');
      }
      report
        ..writeln(nexFormatBudgetRefreshLine(budget))
        ..writeln(
          'Open ${base.openDurationMs} ms / close ${base.closeDurationMs} ms; '
          'curve ${base.curve.wireName}; load ${base.loadMode.wireName}; '
          'blur engine ${base.liveDepthBlur ? 'live' : 'optimized'}, '
          'sigma ${base.depthBlurSigma.toStringAsFixed(1)}, '
          '${base.gradualDepthBlur ? 'gradual' : 'instant'}; '
          'scrim ${base.scrimPercent}%',
        )
        ..writeln(
          'Selected case first. One first pass + 4 warm repeats per case. '
          'Same modal scrim. Prior detail/folder requests in this isolate: $priorRequests. '
          'Cold refers only to the first sheet request, GPU caches unknown. '
          'Force-stop and relaunch before each cold comparison.',
        )
        ..writeln(
          'UI/raster over nominal refresh budget, not display FPS. '
          'Long gaps: vsync >1.5 nominal refresh intervals. '
          'F1 sched = request to buildStart; F2 sched = vsyncStart to buildStart. '
          'Raster output uses completion intervals within each run. '
          'Screen presentation is unknown.',
        );
      for (final (i, config) in cases.indexed) {
        report
          ..writeln()
          ..writeln(
            'Depth ${config.depthEnabled ? 'ON' : 'OFF'}, '
            'blur ${config.depthBlurEnabled ? 'ON' : 'OFF'}',
          )
          ..writeln(
            nexDetailSampleReport(
              priorRequests: priorRequests,
              caseIndex: i,
              opening: opening[i],
              closing: closing[i],
              stats: (windows) => trace.stats(windows, budget.refreshRate),
            ),
          );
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

/// Two independent, opt-in runs against the real Home and destination routes.
/// No persisted theme/settings changes, no synthetic notes, no idle tracing.
extension _TimelineHomeMotionMeasurement on TimelineScreenState {
  static const _scrollDuration = Duration(milliseconds: 900);
  static const _betweenSamples = Duration(milliseconds: 220);

  Future<void> _measureHomeMotion(NexMotionDiagnostic kind) async {
    if (!mounted || _measuringSmoothness) return;
    final l10n = AppLocalizations.of(context);
    final home = _route;
    if (home == null ||
        !home.isCurrent ||
        widget.locked ||
        _searching ||
        _selected.isNotEmpty ||
        _claimedByOverlay() ||
        NexDesktopScope.isDesktop(context) ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.highContrastOf(context) ||
        _scroll.positions.length != 1 ||
        !_scroll.position.hasContentDimensions) {
      nexShowBanner(context, message: l10n.smoothnessLabMotionUnavailable);
      return;
    }
    final scroll = kind == NexMotionDiagnostic.scroll;
    final title = scroll
        ? l10n.smoothnessLabScrollTitle
        : l10n.smoothnessLabPagesTitle;
    final navigator = Navigator.of(context);
    final refreshRate = View.of(context).display.refreshRate;
    final nativeStart = await NexDisplayDiagnostics.snapshot();
    if (!mounted || widget.locked || !home.isCurrent) return;
    final originalOffset = _scroll.offset;
    final originalDockAway = _dockAway.value;
    final originalDockTravel = _dockTravel;
    final originalTickOffset = _lastTickOffset;
    final trace = NexFrameTrace();
    final samples = <String, List<NexFrameWindow>>{};
    NexDisplaySnapshot? nativeActive;
    final states = [false, true];
    const pages = ['Settings', 'Library', 'Plan'];
    bool interrupted = false, insufficient = false;
    double? distance;
    int? initialNotes;
    void pointer(PointerEvent event) {
      if (event is PointerDownEvent) interrupted = true;
    }

    final binding = WidgetsBinding.instance;
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) interrupted = true;
      },
    );
    bool active() => mounted && !interrupted && !widget.locked;
    bool homeReady() =>
        active() && home.isCurrent && _scroll.positions.length == 1;
    Future<bool> prepare(bool landscape) async {
      if (!homeReady()) return false;
      _rebuild(() => _diagnosticLandscape = landscape);
      await _finishPendingFrame();
      if (!homeReady() || !_scroll.position.hasContentDimensions) return false;
      _scroll.jumpTo(_scroll.position.minScrollExtent);
      // The landscape is allowed to initialize and settle outside the sample.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _finishPendingFrame();
      return homeReady() && _scroll.position.hasContentDimensions;
    }

    void add(String key, NexFrameWindow window) =>
        (samples[key] ??= []).add(window);
    String sceneKey(bool landscape) =>
        landscape ? 'Landscape ON' : 'Landscape OFF';

    _measuringSmoothness = true;
    // Keep the loaded window constant and avoid haptic/housekeeping side
    // effects. Actual row layout, clip, landscape and scrolling still run.
    _diagnosticScrolling = true;
    binding.pointerRouter.addGlobalRoute(pointer);
    try {
      try {
        trace.start();
        await Future<void>.delayed(const Duration(milliseconds: 400));
        initialNotes = _model.notes.length;
        if (scroll) {
          final extents = <double>[];
          double viewport = 0;
          for (final landscape in states) {
            if (!await prepare(landscape)) {
              interrupted = true;
              break;
            }
            final pos = _scroll.position;
            extents.add(pos.maxScrollExtent - pos.minScrollExtent);
            viewport = viewport == 0
                ? pos.viewportDimension
                : math.min(viewport, pos.viewportDimension);
          }
          if (!interrupted) {
            distance = nexCommonScrollDistance(extents, viewport);
            insufficient = distance == null;
          }
        }
        // Each configuration gets its own warm-up, followed by 4 real runs.
        // Keep the checked landscape mounted throughout its repeated samples.
        for (final landscape in states) {
          if (interrupted || insufficient) break;
          if (!await prepare(landscape)) {
            interrupted = true;
            break;
          }
          final scene = sceneKey(landscape);
          for (var pass = 0; pass <= 4 && !interrupted; pass++) {
            if (!homeReady()) {
              interrupted = true;
              break;
            }
            if (scroll) {
              final pos = _scroll.position;
              final top = pos.minScrollExtent;
              final bottom = top + distance!;
              if (pos.maxScrollExtent + 1 < bottom ||
                  (pos.pixels - top).abs() > 2) {
                interrupted = true;
                break;
              }
              final down = await _measureScrollWindow(bottom, homeReady);
              await Future<void>.delayed(_betweenSamples);
              final up = down == null
                  ? null
                  : await _measureScrollWindow(top, homeReady);
              if (down == null || up == null) {
                interrupted = true;
                break;
              }
              if (pass > 0) {
                add('$scene / DOWN', down);
                add('$scene / UP', up);
              }
              await Future<void>.delayed(_betweenSamples);
            } else {
              // Alternate destination order within each configuration.
              for (final page in pass.isEven ? pages : pages.reversed) {
                if (!homeReady()) {
                  interrupted = true;
                  break;
                }
                final route = _diagnosticPageRoute(page, landscape);
                final pair = await _measurePageWindow(navigator, route, active);
                if (pair == null) {
                  interrupted = true;
                  break;
                }
                if (pass > 0) {
                  add('$scene / $page OPEN', pair.open);
                  add('$scene / $page BACK', pair.close);
                }
                await Future<void>.delayed(_betweenSamples);
              }
            }
          }
        }
        // Sample native display rate before the idle flush delay so
        // adaptive/LTPO panels do not read an idle rate, then allow
        // release-mode engine timing batches to arrive.
        if (!interrupted && !insufficient) {
          if (active()) {
            nativeActive = await NexDisplayDiagnostics.snapshot();
          }
          await Future<void>.delayed(const Duration(milliseconds: 1600));
        }
      } on Object {
        interrupted = true;
      } finally {
        trace.stop();
        lifecycle.dispose();
        binding.pointerRouter.removeGlobalRoute(pointer);
        // Restore the real landscape preference (never changed), position and
        // dock, even if a diagnostic was cancelled or a route was interrupted.
        if (mounted) {
          _rebuild(() => _diagnosticLandscape = null);
          try {
            await _finishPendingFrame();
          } on Object {
            // The app may have moved to background and stopped producing frames.
          }
          if (mounted &&
              _scroll.positions.length == 1 &&
              _scroll.position.hasContentDimensions) {
            final pos = _scroll.position;
            _scroll.jumpTo(
              originalOffset.clamp(pos.minScrollExtent, pos.maxScrollExtent),
            );
            _dockTravel = originalDockTravel;
            _lastTickOffset = originalTickOffset;
            _setDockAway(originalDockAway);
          }
        }
        _diagnosticScrolling = false;
      }
      if (!mounted || widget.locked || !home.isCurrent) return;
      final expected = scroll ? 4 : 12;
      if (insufficient) {
        nexShowBanner(context, message: l10n.smoothnessLabScrollUnavailable);
        return;
      }
      if (interrupted ||
          samples.length != expected ||
          samples.values.any((windows) => windows.length != 4)) {
        nexShowBanner(context, message: l10n.smoothnessLabMeasureInterrupted);
        return;
      }
      final nativeEnd = await NexDisplayDiagnostics.snapshot();
      if (!mounted || widget.locked || !home.isCurrent) return;
      final budget = nexDiagnosticBudgetRefreshRate(
        active: nativeActive,
        start: nativeStart,
        end: nativeEnd,
        fallbackHz: refreshRate,
      );
      final mode = kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug';
      final prefs = widget.preferences;
      final report = StringBuffer()
        ..writeln(
          'Nex $nexAppVersion ${scroll ? 'scroll' : 'page transition'} frame diagnostic ($mode)',
        )
        ..writeln(
          'Home: ${prefs.timelineGrid ? 'grid' : 'list'} (${prefs.cardDensity.name}), '
          'theme ${prefs.effectiveThemePreset}/${Theme.of(context).brightness.name}, '
          'loaded notes $initialNotes',
        )
        ..writeln(
          'Display reported: ${refreshRate.toStringAsFixed(1)} Hz '
          '(end: ${View.of(context).display.refreshRate.toStringAsFixed(1)} Hz); '
          'captured ${trace.totalFrames} frames',
        );
      if (nativeStart != null) {
        report.writeln('Start ${nativeStart.compactLine}');
      }
      if (nativeActive != null) {
        report.writeln('Active ${nativeActive.compactLine}');
      }
      if (nativeEnd != null) {
        report.writeln('End ${nativeEnd.compactLine}');
      }
      report
        ..writeln(nexFormatBudgetRefreshLine(budget))
        ..writeln(
          '4 repeats per case, warm-up excluded; landscape varied in memory only.',
        )
        ..writeln(
          scroll
              ? 'Programmatic linear scroll: ${distance!.toStringAsFixed(1)} logical px per direction / ${_scrollDuration.inMilliseconds} ms. Existing loaded window only; not a finger/fling or network test.'
              : 'Real Settings, Library and Plan route animations. Housekeeping and post-return refresh excluded; no edits or sync.',
        )
        ..writeln(
          'UI/raster over nominal refresh budget, not display FPS. '
          'Long gaps: vsync >1.5 nominal refresh intervals. '
          'F1 sched = request to buildStart; F2 sched = vsyncStart to buildStart. '
          'Raster output uses completion intervals within each run. Screen presentation is unknown.',
        );
      for (final (label, windows) in samples.entries.map(
        (e) => (e.key, e.value),
      )) {
        report
          ..writeln()
          ..writeln(
            '$label: ${trace.stats(windows, budget.refreshRate).summary}',
          );
      }
      final result = report.toString();
      await nexShowDialog<void>(
        context: context,
        builder: (dialogContext) => NexAlertDialog(
          title: Text(title),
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
                if (mounted) await nexCopy(context, result);
              },
              child: Text(l10n.copy),
            ),
          ],
        ),
      );
    } finally {
      _diagnosticScrolling = false;
      _measuringSmoothness = false;
    }
  }

  Future<NexFrameWindow?> _measureScrollWindow(
    double target,
    bool Function() ready,
  ) async {
    if (!ready()) return null;
    final watch = Stopwatch()..start();
    final start = DateTime.now().microsecondsSinceEpoch;
    final pos = _scroll.position;
    await pos
        .animateTo(target, duration: _scrollDuration, curve: Curves.linear)
        .timeout(const Duration(seconds: 4));
    await _finishPendingFrame();
    watch.stop();
    if (!ready() ||
        !identical(pos, _scroll.position) ||
        (pos.pixels - target).abs() > 2) {
      return null;
    }
    return (
      startWallUs: start,
      endWallUs: DateTime.now().microsecondsSinceEpoch,
      elapsedUs: watch.elapsedMicroseconds,
    );
  }

  NexPageRoute<void> _diagnosticPageRoute(String page, bool landscape) {
    final screen = switch (page) {
      'Settings' => SettingsSheet(
        services: widget.services,
        preferences: widget.preferences,
        updates: widget.updates,
      ),
      'Library' => LibraryScreen(
        services: widget.services,
        preferences: widget.preferences,
      ),
      'Plan' => RecurringScreen(
        services: widget.services,
        asPlan: true,
        diagnosticReadOnly: true,
      ),
      _ => throw ArgumentError.value(page),
    };
    Widget builder(BuildContext _) => AbsorbPointer(child: screen);
    return page == 'Settings'
        ? _HomeSettingsRoute(
            builder: builder,
            preferences: widget.preferences,
            landscapeOverride: landscape,
          )
        : NexPageRoute<void>(builder: builder);
  }

  Future<({NexFrameWindow open, NexFrameWindow close})?> _measurePageWindow(
    NavigatorState navigator,
    NexPageRoute<void> route,
    bool Function() active,
  ) async {
    final openWatch = Stopwatch()..start();
    final openStart = DateTime.now().microsecondsSinceEpoch;
    final pushed = navigator.push<void>(route);
    try {
      // A freshly installed PageRoute can still report dismissed before its
      // first frame. Keep that frame in the open window, then observe the
      // actual running animation instead of treating its initial value as a pop.
      await _finishPendingFrame();
      final animation = route.animation;
      if (animation == null || !active()) return null;
      final opened = Completer<bool>();
      void status(AnimationStatus status) {
        if (opened.isCompleted) return;
        if (status == AnimationStatus.completed) {
          opened.complete(true);
        } else if (status == AnimationStatus.reverse ||
            status == AnimationStatus.dismissed) {
          opened.complete(false);
        }
      }

      animation.addStatusListener(status);
      status(animation.status);
      bool complete;
      try {
        complete = await Future.any<bool>([
          opened.future,
          pushed.then((_) => false),
        ]).timeout(const Duration(seconds: 5));
      } finally {
        animation.removeStatusListener(status);
      }
      if (!complete || !active() || !route.isCurrent) return null;
      await _finishPendingFrame();
      openWatch.stop();
      final openEnd = DateTime.now().microsecondsSinceEpoch;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (!active() ||
          !route.isCurrent ||
          animation.status != AnimationStatus.completed) {
        return null;
      }
      final closeWatch = Stopwatch()..start();
      final closeStart = DateTime.now().microsecondsSinceEpoch;
      navigator.pop();
      await route.completed.timeout(const Duration(seconds: 5));
      await _finishPendingFrame();
      closeWatch.stop();
      if (!active()) return null;
      return (
        open: (
          startWallUs: openStart,
          endWallUs: openEnd,
          elapsedUs: openWatch.elapsedMicroseconds,
        ),
        close: (
          startWallUs: closeStart,
          endWallUs: DateTime.now().microsecondsSinceEpoch,
          elapsedUs: closeWatch.elapsedMicroseconds,
        ),
      );
    } finally {
      // Only remove the route we own, never another screen or OS intent.
      if (route.isCurrent && navigator.mounted) {
        navigator.pop();
        await route.completed.timeout(const Duration(seconds: 5));
      }
    }
  }
}
