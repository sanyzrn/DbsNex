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

class _HomeLandscape extends StatefulWidget {
  const _HomeLandscape({
    required this.scroll,
    required this.height,
    required this.clock,
    required this.locked,
  });
  final ScrollController scroll;
  final double height;
  final DateTime Function() clock;
  final bool locked;

  @override
  State<_HomeLandscape> createState() => _HomeLandscapeState();
}

class _HomeLandscapeState extends State<_HomeLandscape>
    with WidgetsBindingObserver {
  final travel = ValueNotifier<double>(0);
  bool visible = true;
  bool foreground = true;
  bool current = true;
  Timer? wake;
  late DateTime now;
  bool get active => visible && current && foreground && !widget.locked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.scroll.addListener(_scroll);
    now = widget.clock().toLocal();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scroll();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    current =
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didUpdateWidget(_HomeLandscape old) {
    super.didUpdateWidget(old);
    if (old.scroll != widget.scroll) {
      old.scroll.removeListener(_scroll);
      widget.scroll.addListener(_scroll);
    }
    if (old.height != widget.height || old.scroll != widget.scroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scroll();
      });
    }
    if (old.locked != widget.locked || old.clock != widget.clock) _sync();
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
    wake = Timer(Duration(seconds: 60 - now.second), () {
      if (mounted) setState(_sync);
    });
  }

  void _scroll() {
    final pos = widget.scroll.positions.firstOrNull;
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
    travel.dispose();
    wake?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ground = theme.scaffoldBackgroundColor;
    final bar = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final extent = bar + widget.height;
    final month = nexPersianDate(now).month;
    final season = landscape.Season.values[(month - 1) ~/ 3];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final high = MediaQuery.highContrastOf(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final mist = ground.withValues(alpha: high ? .98 : .72);
    final clear = ground.withValues(alpha: 0);
    return IgnorePointer(
      child: ColoredBox(
        color: ground,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: extent + NexRadius.xl,
            child: ValueListenableBuilder<double>(
              valueListenable: travel,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Transform.flip(
                    flipX: !rtl,
                    child: landscape.Damavand(
                      key: const ValueKey('home-damavand'),
                      home: true,
                      running: active,
                      hour: now.hour + now.minute / 60,
                      season: season,
                      weather: (now.day + month) % 3 == 0
                          ? landscape.Weather.scattered
                          : landscape.Weather.clear,
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, bar / (extent + NexRadius.xl), .48, .82, 1],
                        colors: [
                          mist,
                          ground.withValues(alpha: .50),
                          clear,
                          Colors.black.withValues(alpha: .34),
                          Colors.black87,
                        ],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const AlignmentDirectional(-.66, -.14),
                        radius: .68,
                        stops: const [0, .38, .7, 1],
                        colors: [
                          mist,
                          ground.withValues(alpha: high ? .97 : .68),
                          ground.withValues(alpha: .2),
                          clear,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              builder: (context, offset, scene) {
                final t = offset / widget.height;
                return ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Offstage(
                        offstage: !visible,
                        child: Transform.translate(
                          offset: Offset(0, reduce ? 0 : -offset * .26),
                          child: scene,
                        ),
                      ),
                      if (!reduce && t > 0)
                        ColoredBox(color: ground.withValues(alpha: t * t)),
                      Positioned(
                        top: extent - offset,
                        bottom: -NexRadius.xl,
                        left: 0,
                        right: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: ground,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(NexRadius.xl),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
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
    final theme = Theme.of(context);
    final now = widget.clock().toLocal();
    final persian = l.localeName.startsWith('fa');
    final compact = MediaQuery.sizeOf(context).height < 700;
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
    return LayoutBuilder(
      builder: (context, box) {
        final large = MediaQuery.textScalerOf(context).scale(16) > 20;
        final width = large ? box.maxWidth - NexSpacing.xl : box.maxWidth * .55;
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: NexSpacing.md),
            child: SizedBox(
              width: width,
              child: NexTappable(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                ),
                onTap: () {},
                onLongPress: _refreshHeadline,
                semanticLabel: l.aiHeadlineRefresh,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: large || MediaQuery.highContrastOf(context)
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
                              loading: _aiHeadlineLoading,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontFamily: persian
                                    ? 'DastkhatBar'
                                    : 'Fraunces',
                                fontFamilyFallback: const [
                                  'Vazirmatn',
                                  'Inter',
                                ],
                                fontSize: persian
                                    ? (compact ? 23 : 26)
                                    : (compact ? 24 : 28),
                                fontWeight: FontWeight.w400,
                                height: 1.28,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: NexSpacing.xs),
                            _TodayLine(
                              solar: widget.services.solarCalendar,
                              now: now,
                              scenic: true,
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
