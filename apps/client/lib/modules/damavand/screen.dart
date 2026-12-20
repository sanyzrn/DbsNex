import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'strings.dart';

class DamavandScreen extends StatefulWidget {
  const DamavandScreen({super.key});
  @override
  State<DamavandScreen> createState() => _DamavandScreenState();
}

class _DamavandScreenState extends State<DamavandScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const zones = {'tehran': 210, 'dubai': 240, 'tokyo': 540, 'utc': 0};
  static const weatherIcons = [
    Icons.wb_sunny_outlined,
    Icons.wb_cloudy_outlined,
    Icons.cloud_rounded,
    Icons.water_drop_outlined,
    Icons.ac_unit_rounded,
    Icons.air_rounded,
    Icons.foggy,
    Icons.thunderstorm_outlined,
  ];
  Season season = Season.autumn;
  Weather weather = Weather.clear;
  String zone = 'tehran';
  double wind = .28, pan = 0, speed = 1;
  bool full = false, moving = true, playing = false;
  bool reduced = false;
  int start = 18 * 60 - 210;
  final utc = ValueNotifier<int>(18 * 60 - 210);
  late final cycle = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..addListener(tick);
  final scroll = ScrollController(keepScrollOffset: true);
  final pictureKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced || !TickerMode.valuesOf(context).enabled) {
      cycle.stop();
      playing = false;
    } else if (moving && !cycle.isAnimating) {
      restart();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      cycle.stop();
    } else if (moving && !reduced && TickerMode.valuesOf(context).enabled) {
      restart();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    cycle.dispose();
    scroll.dispose();
    utc.dispose();
    super.dispose();
  }

  void tick() {
    if (playing) {
      utc.value = (start + (cycle.value * 1440).floor()) % 1440;
    }
    if (cycle.value >= 1) {
      setState(() {
        playing = false;
        moving = false;
      });
    }
  }

  // One minute of ambient movement after opening. Playback is explicit and
  // covers exactly 24 hours. A finished preview rests until the next input.
  void restart() {
    start = utc.value;
    cycle.forward(from: 0);
  }

  void change(VoidCallback update, {bool manual = false}) {
    setState(() {
      update();
      if (manual) playing = false;
      if (!reduced) {
        moving = true;
        if (!playing) restart();
      }
    });
  }

  void toggleMotion() {
    setState(() {
      moving = !moving;
      if (!moving) {
        playing = false;
        cycle.stop();
      } else {
        restart();
      }
    });
  }

  void toggleTime() {
    setState(() {
      moving = true;
      playing = !playing;
      restart();
    });
  }

  String s(String key) => damavandStrings(context, key);
  String digits(String value) =>
      nexDigits(value, persian: NexModuleStrings.persian(context));
  String clock(int m) => digits(
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
  );
  String phase(int minutes) {
    final h = 12 + (minutes / 60 - 12) * [.955, .82, 1.045, 1.18][season.index];
    return s(switch (h) {
      < 3 => 'midnight',
      < 4.9 => 'night',
      < 5.7 => 'dawn',
      < 6.65 => 'sunrise',
      < 11 => 'morning',
      < 14 => 'noon',
      < 17.25 => 'afternoon',
      < 18.4 => 'sunset',
      < 19.25 => 'dusk',
      < 22 => 'night',
      _ => 'midnight',
    });
  }

  Widget view() {
    return ValueListenableBuilder<int>(
      valueListenable: utc,
      builder: (context, instant, _) {
        final m = (instant + zones[zone]!) % 1440;
        return Semantics(
          label: damavandStrings(context, 'scene', {
            'season': s(season.name),
            'phase': phase(m),
            'weather': s(weather.name),
          }),
          child: GestureDetector(
            onTap: () => setState(() => full = !full),
            onHorizontalDragUpdate: reduced
                ? null
                : (event) => setState(
                    () => pan = (pan + event.delta.dx / 110).clamp(-1.0, 1.0),
                  ),
            onHorizontalDragEnd: (_) => setState(() => pan = 0),
            onHorizontalDragCancel: () => setState(() => pan = 0),
            child: Damavand(
              key: pictureKey,
              hour: m / 60,
              season: season,
              weather: weather,
              wind: wind,
              parallax: pan,
              running: moving && !reduced,
              motionScale: speed,
            ),
          ),
        );
      },
    );
  }

  Widget timePanel() {
    return ValueListenableBuilder<int>(
      valueListenable: utc,
      builder: (context, instant, _) {
        final m = (instant + zones[zone]!) % 1440;
        return NexModuleHero(
          moduleId: 'damavand',
          icon: Icons.schedule_rounded,
          eyebrow: '${s(zone)}  ·  ${phase(m)}',
          headline: clock(m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (!reduced)
                    IconButton.filled(
                      key: const ValueKey('day-cycle'),
                      tooltip: s(playing ? 'stop' : 'play'),
                      onPressed: toggleTime,
                      icon: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                    ),
                  Expanded(
                    child: Semantics(
                      label: s('hour'),
                      child: Slider(
                        key: const ValueKey('local-minute'),
                        value: m.toDouble(),
                        max: 1439,
                        semanticFormatterCallback: (v) => clock(v.round()),
                        onChanged: (v) => change(
                          () => utc.value = (v.round() - zones[zone]!) % 1440,
                          manual: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (reduced)
                Text(s('still'), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        );
      },
    );
  }

  Widget caption(String key) => Padding(
    padding: const EdgeInsetsDirectional.only(
      top: NexSpacing.md,
      bottom: NexSpacing.xs,
    ),
    child: Text(s(key), style: Theme.of(context).textTheme.titleSmall),
  );
  Widget options<T>(
    Iterable<T> choices,
    T selected,
    String Function(T) label,
    ValueChanged<T> select, {
    IconData Function(T)? icon,
  }) {
    return Wrap(
      spacing: NexSpacing.sm,
      children: [
        for (final item in choices)
          ChoiceChip(
            showCheckmark: false,
            avatar: icon == null ? null : Icon(icon(item), size: 18),
            selected: item == selected,
            label: Text(label(item)),
            onSelected: (_) => change(() => select(item)),
          ),
      ],
    );
  }

  Widget controls() => NexScrollFrame(
    cardRadius: NexRadius.xl,
    child: SingleChildScrollView(
      key: const PageStorageKey<String>('damavand-controls'),
      controller: scroll,
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        0,
        NexSpacing.md,
        NexSpacing.lg + nexBottomInset(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          timePanel(),
          caption('season'),
          options(Season.values, season, (x) => s(x.name), (x) => season = x),
          caption('weather'),
          options(
            Weather.values,
            weather,
            (x) => s(x.name),
            (x) => weather = x,
            icon: (x) => weatherIcons[x.index],
          ),
          caption('wind'),
          Row(
            children: [
              const Icon(Icons.air_rounded),
              Expanded(
                child: Slider(
                  value: wind,
                  semanticFormatterCallback: (v) =>
                      digits('${(v * 100).round()}%'),
                  onChanged: (v) => change(() => wind = v),
                ),
              ),
              Text(digits('${(wind * 100).round()}%')),
            ],
          ),
          if (!reduced) ...[
            caption('speed'),
            options(
              const [.5, 1.0, 2.0],
              speed,
              (x) => digits(
                '${x == 1
                    ? '1'
                    : x == 2
                    ? '2'
                    : '0.5'}×',
              ),
              (x) => speed = x,
            ),
          ],
          caption('zone'),
          options(zones.keys, zone, s, (x) => zone = x),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final exit = IconButton(
      tooltip: s(full ? 'close' : 'expand'),
      icon: Icon(
        full ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
      ),
      onPressed: () => setState(() => full = !full),
    );
    return PopScope(
      canPop: !full,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && full) setState(() => full = false);
      },
      child: Scaffold(
        appBar: full
            ? null
            : NexAppBar(
                title: Text(s('title')),
                actions: [
                  if (!reduced)
                    IconButton(
                      tooltip: s(moving ? 'motionOff' : 'motionOn'),
                      onPressed: toggleMotion,
                      icon: Icon(
                        moving
                            ? Icons.motion_photos_on_outlined
                            : Icons.motion_photos_paused_outlined,
                      ),
                    ),
                  exit,
                ],
              ),
        body: SafeArea(
          bottom: full,
          top: full,
          child: LayoutBuilder(
            builder: (context, box) {
              if (full) {
                return Stack(
                  children: [
                    Center(child: AspectRatio(aspectRatio: 1.8, child: view())),
                    PositionedDirectional(
                      top: NexSpacing.sm,
                      end: NexSpacing.sm,
                      child: Material(
                        color: Theme.of(context).colorScheme.surface
                            .withValues(alpha: .84),
                        shape: const CircleBorder(),
                        child: exit,
                      ),
                    ),
                  ],
                );
              }
              final wide = box.maxWidth > box.maxHeight * 1.35;
              final art = ClipRRect(
                borderRadius: BorderRadius.circular(NexRadius.xl),
                child: AspectRatio(aspectRatio: 1.8, child: view()),
              );
              if (wide) {
                return Row(
                  children: [
                    const SizedBox(width: NexSpacing.md),
                    Expanded(child: Center(child: art)),
                    Expanded(child: controls()),
                  ],
                );
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          NexSpacing.md,
                          0,
                          NexSpacing.md,
                          NexSpacing.sm,
                        ),
                        child: SizedBox(
                          width: math.min(box.maxWidth, box.maxHeight * .75),
                          child: art,
                        ),
                      ),
                      Expanded(child: controls()),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
