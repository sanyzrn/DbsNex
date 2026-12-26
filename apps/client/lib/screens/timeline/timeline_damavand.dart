part of '../timeline_screen.dart';

// The list owns one fixed slot. Neither a late summary nor the number of
// pins, dates or lines in it can move a note under the user's finger.
double _homeHeight(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final extra = (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(
    0.0,
    20.0,
  );
  if (size.height < 500) return 148 + extra;
  return (size.width * .43).clamp(168.0, 206.0) + extra * 2;
}

enum _LandscapeInkAspect { colors, amount }

// Keep the Scaffold and its focus tree mounted as the scene comes and goes.
// Only the toolbar and the greeting subscribe, never the note list.
class _LandscapeInk extends InheritedModel<_LandscapeInkAspect> {
  const _LandscapeInk({
    required this.colors,
    required this.amount,
    this.ringInk,
    this.visibility = 0,
    required super.child,
  });
  final ({Color toolbar, Color greeting, Color date})? colors;
  final double amount;
  // Unlike toolbar contrast, the ring follows continuous scene opacity.
  final double visibility;
  final Color? ringInk;
  BorderSide profileRing(Color surface) => BorderSide(
    color: Color.lerp(surface, ringInk ?? surface, visibility)!,
    width: ringInk == null ? 4 : 1.5,
  );
  List<Shadow>? get shadows => nexSkyShadows(colors?.toolbar, visibility);

  static _LandscapeInk of(BuildContext context) =>
      InheritedModel.inheritFrom<_LandscapeInk>(context)!;

  static ({Color toolbar, Color greeting, Color date})? colorsOf(
    BuildContext context,
  ) => InheritedModel.inheritFrom<_LandscapeInk>(
    context,
    aspect: _LandscapeInkAspect.colors,
  )!.colors;

  @override
  bool updateShouldNotify(_LandscapeInk oldWidget) =>
      colors != oldWidget.colors ||
      amount != oldWidget.amount ||
      visibility != oldWidget.visibility ||
      ringInk != oldWidget.ringInk;

  @override
  bool updateShouldNotifyDependent(
    _LandscapeInk oldWidget,
    Set<_LandscapeInkAspect> dependencies,
  ) {
    if (dependencies.contains(_LandscapeInkAspect.colors) &&
        colors != oldWidget.colors) {
      return true;
    }
    if (dependencies.contains(_LandscapeInkAspect.amount) &&
        amount != oldWidget.amount) {
      return true;
    }
    return false;
  }

  // Choose the higher contrast endpoint. The two contrast ratios coincide
  // at (L + .05)² = .05 × 1.05. Avoid a grey-on-grey midpoint on inversion.
  static Color on(Color ground) =>
      ground.computeLuminance() + .05 > math.sqrt(.0525)
      ? Colors.black
      : Colors.white;

  Color toolbar(Color normal) =>
      Color.lerp(normal, colors?.toolbar ?? normal, amount)!;
}

/// The inverse of the rounded sheet under the scene. The app background
/// (including its original texture) shows through the cutout unmodified.
class _SkyClip extends CustomClipper<Path> {
  const _SkyClip(this.edge, this.radius);
  final double edge, radius;
  @override
  Path getClip(Size size) {
    final r = math.min(radius, size.width / 2);
    return Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, edge + r)
      ..arcToPoint(
        Offset(size.width - r, edge),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..lineTo(r, edge)
      ..arcToPoint(
        Offset(0, edge + r),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..close();
  }

  @override
  bool shouldReclip(_SkyClip old) => edge != old.edge || radius != old.radius;
}

class _HomeLandscape extends StatefulWidget {
  const _HomeLandscape({
    this.edges,
    required this.scroll,
    required this.options,
    this.preview = false,
    required this.height,
    required this.clock,
    required this.locked,
    required this.enabled,
    required this.searching,
    required this.radius,
    required this.child,
  });
  final landscape.LandscapeEdges? edges;
  final ScrollController scroll;
  final LandscapeOptions? options;
  final bool preview;
  final double height;
  final DateTime Function() clock;
  final bool locked, enabled, searching;
  final double radius;
  final Widget child;

  @override
  State<_HomeLandscape> createState() => _HomeLandscapeState();
}

class _HomeLandscapeState extends State<_HomeLandscape>
    with WidgetsBindingObserver {
  final travel = ValueNotifier<double>(0);
  bool visible = true;
  bool foreground =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  ScrollPosition? position;
  bool scrolling = false;
  bool current = true;
  Timer? wake;
  late DateTime now;
  bool get active =>
      widget.enabled &&
      !widget.searching &&
      visible &&
      current &&
      foreground &&
      !widget.locked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.enabled) widget.scroll.addListener(_scroll);
    now = widget.clock().toLocal();
    // Start the minute clock even when the initial route is already current.
    _sync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scroll();
    });
  }

  void _onRouteCurrent(bool next) {
    if (current == next) return;
    current = next;
    _sync();
  }

  @override
  void didUpdateWidget(_HomeLandscape old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll || old.enabled != widget.enabled) {
      old.scroll.removeListener(_scroll);
      _listen(null);
      if (widget.enabled) widget.scroll.addListener(_scroll);
    }
    if (old.height != widget.height ||
        old.scroll != widget.scroll ||
        old.enabled != widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scroll();
      });
    }
    if (old.options?.custom != widget.options?.custom ||
        old.locked != widget.locked ||
        old.clock != widget.clock ||
        old.enabled != widget.enabled ||
        old.searching != widget.searching) {
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    setState(_sync);
  }

  void _sync() {
    wake?.cancel();
    if (!active) return;
    now = widget.clock().toLocal();
    final manual = widget.options?.custom == true;
    if (manual && !widget.preview) return;
    // Even when light is fixed, the sample date belongs to today.
    final next = manual
        ? DateTime(now.year, now.month, now.day + 1).difference(now)
        : Duration(seconds: 60 - now.second);
    wake = Timer(next, () {
      if (mounted) setState(_sync);
    });
  }

  void _listen(ScrollPosition? next) {
    if (position == next) return;
    position?.isScrollingNotifier.removeListener(_motion);
    position = next;
    position?.isScrollingNotifier.addListener(_motion);
    _motion();
  }

  // A ballistic scroll can stop during viewport layout, e.g. when search
  // replaces a long list. Coalesce start/end and update outside layout.
  bool motionPending = false;
  void _motion() {
    if (motionPending) return;
    motionPending = true;
    scheduleMicrotask(() {
      motionPending = false;
      if (!mounted) return;
      final moving = position?.isScrollingNotifier.value ?? false;
      if (moving == scrolling) return;
      if (active) {
        setState(() => scrolling = moving);
      } else {
        scrolling = moving;
      }
    });
  }

  void _scroll() {
    if (!widget.enabled) return;
    final pos = widget.scroll.positions.firstOrNull;
    _listen(pos);
    final pixels = pos != null && pos.hasPixels ? pos.pixels : 0.0;
    travel.value = pixels.clamp(0.0, widget.height);
    if (visible != (pixels < widget.height)) {
      setState(() {
        visible = !visible;
        _sync();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.scroll.removeListener(_scroll);
    position?.isScrollingNotifier.removeListener(_motion);
    travel.dispose();
    wake?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return ValueListenableBuilder<double>(
        valueListenable: travel,
        child: widget.child,
        builder: (_, _, child) => _LandscapeInk(
          colors: null,
          amount: 0,
          child: Stack(fit: StackFit.expand, children: [child!]),
        ),
      );
    }
    return _LandscapeRouteGate(
      onCurrentChanged: _onRouteCurrent,
      child: widget.child,
      builder: (context, routeCurrent, returning, home) {
        final bar = MediaQuery.paddingOf(context).top + kToolbarHeight;
        final extent = bar + widget.height;
        final config = widget.options?.custom == true
            ? widget.options!
            : LandscapeOptions.automatic(now);
        final season = config.season;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final reduce = MediaQuery.disableAnimationsOf(context);
        final hour = config.hour;
        final weather = config.weather;
        final light = landscape.homeLandscapeLight(hour, season, weather);
        final base = context.nexVisualStyle.baseColor;
        final original = _LandscapeInk.on(base);
        final ringInk = _LandscapeInk.on(light.zenith);
        final greeting = _LandscapeInk.on(light.greeting);
        final date = _LandscapeInk.on(light.date);
        final canRun =
            widget.enabled &&
            !widget.searching &&
            visible &&
            foreground &&
            !widget.locked &&
            !scrolling;
        final scenicChild = Transform.flip(
          flipX: !rtl,
          child: landscape.Damavand(
            edges: widget.edges,
            key: ValueKey(
              widget.preview ? 'preview-damavand' : 'home-damavand',
            ),
            wind: config.wind,
            motionScale: config.speed,
            home: true,
            running: canRun && routeCurrent,
            // Keep clock and appearance current on the first revealed
            // frame, and keep the scene snapshotted across scrolling so
            // Impeller composites one texture instead of re-rasterizing the
            // full vector scene on every scroll frame.
            holdFrame:
                !widget.preview &&
                visible &&
                foreground &&
                !widget.searching &&
                !widget.locked &&
                (!routeCurrent || returning || scrolling),
            hour: hour,
            season: season,
            weather: weather,
          ),
        );
        return ValueListenableBuilder<double>(
          valueListenable: travel,
          child: widget.edges == null
              ? scenicChild
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        constraints.maxWidth *
                        (1 + 2 * landscape.homeLandscapeBleed);
                    return OverflowBox(
                      minWidth: width,
                      maxWidth: width,
                      child: scenicChild,
                    );
                  },
                ),
          builder: (context, offset, scene) {
            final remaining = widget.height - offset;
            final hidden = widget.searching || remaining <= 0;
            final amount = hidden
                ? 0.0
                : reduce
                ? 1.0
                : Curves.easeInOut.transform(
                    (remaining / kToolbarHeight).clamp(0.0, 1.0),
                  );
            final shift = reduce ? 0.0 : -offset * .26;
            widget.edges?.configure(
              height: bar + remaining,
              corner: widget.radius,
              shift: shift,
              opacity: amount,
              base: base,
              flip: !rtl,
            );
            final foreground = _LandscapeInk.on(
              Color.lerp(base, light.zenith, amount)!,
            );
            // Keep full contrast until the fading sky can carry the theme ink.
            return _LandscapeInk(
              colors: hidden
                  ? null
                  : (toolbar: foreground, greeting: greeting, date: date),
              visibility: hidden ? 0 : amount,
              ringInk: ringInk,
              amount: foreground == original ? amount : 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: extent + widget.radius,
                    child: IgnorePointer(
                      child: Offstage(
                        offstage: hidden,
                        child: ClipPath(
                          key: const ValueKey('home-sky-clip'),
                          clipper: widget.preview
                              ? _SkyClip(extent + widget.radius, 0)
                              : _SkyClip(bar + remaining, widget.radius),
                          child: Opacity(
                            opacity: amount,
                            child: Transform.translate(
                              offset: Offset(0, shift),
                              child: scene,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.preview)
                    KeyedSubtree(
                      key: ValueKey(DateUtils.dateOnly(now)),
                      child: home,
                    )
                  else
                    home,
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Observes route/ticker activity only when the landscape is enabled. Passing
/// [child] through preserves Home's subtree while immediately refreshing the
/// sky's clock, season, and pause state on route changes.
class _LandscapeRouteGate extends StatefulWidget {
  const _LandscapeRouteGate({
    required this.onCurrentChanged,
    required this.child,
    required this.builder,
  });

  final ValueChanged<bool> onCurrentChanged;
  final Widget child;
  final Widget Function(
    BuildContext context,
    bool routeCurrent,
    bool returning,
    Widget child,
  )
  builder;

  @override
  State<_LandscapeRouteGate> createState() => _LandscapeRouteGateState();
}

class _LandscapeRouteGateState extends State<_LandscapeRouteGate> {
  bool _routeCurrent = true;
  Future<void>? _exit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _routeCurrent =
        route?.isCurrent != false && TickerMode.valuesOf(context).enabled;
    widget.onCurrentChanged(_routeCurrent);
    // Also register when Landscape is first enabled under Settings.
    final pending = route == null ? null : nexRouteObserver.exitAbove(route);
    final exit = _routeCurrent ? pending : null;
    if (identical(exit, _exit)) return;
    _exit = exit;
    if (exit == null) return;
    unawaited(
      exit.then((_) {
        if (mounted && identical(_exit, exit)) setState(() => _exit = null);
      }),
    );
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _routeCurrent, _exit != null, widget.child);
}

extension _TimelineDamavand on TimelineScreenState {
  Widget _liveBrief(AppLocalizations l, {bool scenic = false}) =>
      ListenableBuilder(
        listenable: _model,
        builder: (context, _) => _briefCard(l, scenic: scenic),
      );

  Widget _mountainHeader(AppLocalizations l, bool summary, double height) {
    final prefs = widget.preferences;
    final greeting = prefs.showGreeting;
    if (!greeting || !summary) _mountainPage = 0;
    return SizedBox(
      height: height,
      child: _MountainPages(
        initialPage: _mountainPage,
        onPage: (value) => _mountainPage = value,
        greeting: greeting ? _mountainGreeting(l) : null,
        brief: summary ? _liveBrief(l, scenic: true) : null,
        actions: _mountainActions(l),
      ),
    );
  }

  Widget _mountainGreeting(AppLocalizations l) {
    final now = widget.clock().toLocal();
    final persian = l.localeName.startsWith('fa');
    final name = widget.preferences.shortDisplayName
        ?.trim()
        .split(RegExp(r'\s+'))
        .first;
    final byHour = switch (now.hour) {
      >= 5 && < 12 => l.homeMorning,
      >= 17 && < 23 => l.homeEvening,
      >= 23 || < 5 => l.homeNight,
      _ => l.cycleGreetingAfternoon,
    };
    final options = [l.homeHi, byHour, l.homeHey];
    final phrase = _greetingPhrase();
    final local = options[_greetingVariant % options.length];
    final hello = phrase != null && phrase.characters.length <= 32
        ? _greeting(l, aiPhrase: phrase, firstName: name)!
        : name == null || name.isEmpty
        ? local
        : '$local${persian ? '،' : ','} $name';
    return _scenicGreeting(
      context,
      l,
      hello: hello,
      now: now,
      solar: widget.services.solarCalendar,
      loading: _aiHeadlineLoading,
      refresh: _refreshHeadline,
    );
  }
}

Widget _scenicGreeting(
  BuildContext context,
  AppLocalizations l, {
  required String hello,
  required DateTime now,
  required bool solar,
  required bool loading,
  required VoidCallback refresh,
}) {
  final theme = Theme.of(context);
  final persian = l.localeName.startsWith('fa');
  final compact = MediaQuery.sizeOf(context).height < 700;
  return LayoutBuilder(
    builder: (context, box) {
      final ink = _LandscapeInk.colorsOf(context);
      final high = MediaQuery.highContrastOf(context);
      final large = MediaQuery.textScalerOf(context).scale(16) > 20;
      final width = large ? box.maxWidth - NexSpacing.xl : box.maxWidth * .55;
      return Align(
        alignment: const AlignmentDirectional(-1, -.28),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: NexSpacing.md),
          child: SizedBox(
            width: width,
            child: NexTappable(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NexRadius.lg),
              ),
              onTap: () {},
              onLongPress: refresh,
              semanticLabel: l.aiHeadlineRefresh,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: high
                      ? theme.colorScheme.surface.withValues(alpha: .94)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.sm,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: SizedBox(
                      width: width - NexSpacing.md,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _GreetingLine(
                            text: hello,
                            loading: loading,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFamily: persian ? 'DastkhatBar' : 'Fraunces',
                              fontFamilyFallback: const ['Vazirmatn', 'Inter'],
                              fontSize: persian
                                  ? (compact ? 23 : 26)
                                  : (compact ? 24 : 28),
                              fontWeight: FontWeight.w400,
                              height: 1.28,
                              shadows: high
                                  ? null
                                  : nexSkyShadows(ink?.greeting),
                              color: high
                                  ? theme.colorScheme.onSurface
                                  : ink?.greeting,
                            ),
                          ),
                          const SizedBox(height: NexSpacing.xs),
                          _TodayLine(
                            solar: solar,
                            now: now,
                            scenic: true,
                            ink: high ? null : ink?.date,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MountainPages extends StatefulWidget {
  const _MountainPages({
    required this.initialPage,
    required this.onPage,
    required this.greeting,
    required this.brief,
    required this.actions,
  });
  final int initialPage;
  final ValueChanged<int> onPage;
  final Widget? greeting, brief;
  final Widget actions;
  @override
  State<_MountainPages> createState() => _MountainPagesState();
}

class _MountainPagesState extends State<_MountainPages> {
  late final controller = PageController(
    initialPage: widget.initialPage,
    keepPage: false,
  );
  late int page = widget.initialPage;
  @override
  void didUpdateWidget(_MountainPages old) {
    super.didUpdateWidget(old);
    if (widget.brief == null || widget.greeting == null) page = 0;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _switch() {
    if (!controller.hasClients) return;
    final target = 1 - page;
    final duration = NexMotion.of(context, NexMotion.enter);
    if (duration == Duration.zero) {
      controller.jumpToPage(target);
    } else {
      unawaited(
        controller.animateToPage(
          target,
          duration: duration,
          curve: NexMotion.moveCurve,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final two = widget.greeting != null && widget.brief != null;
    return Column(
      children: [
        Expanded(
          child: two
              ? PageView(
                  key: const ValueKey('home-pages'),
                  controller: controller,
                  allowImplicitScrolling: true,
                  onPageChanged: (value) {
                    if (page == value) return;
                    widget.onPage(value);
                    setState(() => page = value);
                  },
                  children: [widget.greeting!, widget.brief!],
                )
              : widget.greeting ?? widget.brief ?? const SizedBox.shrink(),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: NexSpacing.xs),
          child: Stack(
            alignment: Alignment.center,
            children: [
              widget.actions,
              if (two)
                Tooltip(
                  message: page == 0 ? l.aiDaySummaryTitle : l.layoutGreeting,
                  child: NexTappable(
                    key: const ValueKey('home-page-switch'),
                    onTap: _switch,
                    shape: const CircleBorder(),
                    child: SizedBox.square(
                      dimension: nexMinTapTarget,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (int i = 0; i < 2; i++)
                            AnimatedContainer(
                              duration: NexMotion.of(
                                context,
                                NexMotion.standard,
                              ),
                              curve: NexMotion.curve,
                              margin: const EdgeInsets.symmetric(
                                horizontal: NexSpacing.xs / 2,
                              ),
                              height: 6,
                              width: page == i ? NexSpacing.md : 6,
                              decoration: BoxDecoration(
                                color: page == i
                                    ? Colors.white
                                    : Colors.white54,
                                borderRadius: BorderRadius.circular(
                                  NexRadius.pill,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
