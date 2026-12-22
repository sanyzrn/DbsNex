import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../platform/nex_preferences.dart';
import '../../widgets/nex_time_picker.dart';
import '../timeline_screen.dart' show HomeLandscapePreview;
import 'strings.dart';

class DamavandScreen extends StatefulWidget {
  const DamavandScreen({
    super.key,
    required this.preferences,
    this.clock = DateTime.now,
  });
  final NexPreferences preferences;
  final DateTime Function() clock;

  @override
  State<DamavandScreen> createState() => _DamavandScreenState();
}

enum _Panel { hour, weather, motion }

class _DamavandScreenState extends State<DamavandScreen>
    with WidgetsBindingObserver {
  late LandscapeOptions? saved = widget.preferences.landscapeOptions;
  late bool enabled = widget.preferences.showDamavand;
  _Panel panel = _Panel.hour;
  Timer? pending, redraw;
  String s(String key) => damavandStrings(context, key);
  String digits(String value) =>
      nexDigits(value, persian: NexModuleStrings.persian(context));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    redraw?.cancel();
    flush();
    super.dispose();
  }

  // Local feedback follows the thumb. Don't rebuild the covered timeline
  // or write to storage for every pointer event.
  void change(LandscapeOptions next, {bool dragging = false}) {
    pending?.cancel();
    if (dragging) {
      saved = next;
      // Coalesce fast drags, especially expensive clock/relief updates.
      redraw ??= Timer(Damavand.homeInterval, paintLatest);
      pending = Timer(NexMotion.slow, flush);
    } else {
      redraw?.cancel();
      redraw = null;
      setState(() => saved = next);
      pending = null;
      unawaited(widget.preferences.setLandscapeOptions(next));
    }
  }

  void paintLatest() {
    redraw?.cancel();
    redraw = null;
    setState(() {});
  }

  void flush() {
    if (pending == null) return;
    pending!.cancel();
    pending = null;
    unawaited(widget.preferences.setLandscapeOptions(saved!));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final custom = saved?.custom == true;
    final preview = Padding(
      padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
      child: MediaQuery(
        data: media,
        child: HomeLandscapePreview(
          options: saved,
          preferences: widget.preferences,
          clock: widget.clock,
        ),
      ),
    );
    final controls = NexScrollFrame(
      cardRadius: NexRadius.xl,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          NexSpacing.md,
          0,
          NexSpacing.md,
          NexSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NexSurface(
              color: scheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(NexRadius.xl),
              child: Column(
                children: [
                  NexSwitchTile(
                    key: const ValueKey('landscape-custom'),
                    title: Text(s('custom')),
                    subtitle: custom ? null : Text(s('auto')),
                    secondary: const Icon(Icons.tune_rounded),
                    value: custom,
                    onChanged: (value) => change(
                      (saved ??
                              LandscapeOptions.automatic(
                                widget.clock().toLocal(),
                              ))
                          .copyWith(custom: value),
                    ),
                  ),
                  const Divider(
                    height: 1,
                    indent: NexSpacing.md,
                    endIndent: NexSpacing.md,
                  ),
                  NexSwitchTile(
                    key: const ValueKey('landscape-enable'),
                    title: Text(l.landscapeEnable),
                    secondary: const Icon(Icons.home_outlined),
                    value: enabled,
                    onChanged: (value) {
                      setState(() => enabled = value);
                      unawaited(widget.preferences.setShowDamavand(value));
                    },
                  ),
                ],
              ),
            ),
            if (custom) ...[
              const SizedBox(height: NexSpacing.md),
              NexModuleTabs<_Panel>(
                selected: panel,
                tabs: [
                  for (final item in _Panel.values)
                    ButtonSegment(value: item, label: Text(s(item.name))),
                ],
                onChanged: (value) => setState(() => panel = value),
              ),
              const SizedBox(height: NexSpacing.sm),
              NexSurface(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(NexRadius.xl),
                padding: const EdgeInsets.all(NexSpacing.md),
                child: NexSegmentSwap(
                  selection: panel,
                  resize: true,
                  child: switch (panel) {
                    _Panel.hour => timePanel(saved!),
                    _Panel.weather => weatherPanel(saved!),
                    _Panel.motion => motionPanel(saved!),
                  },
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.sm,
                vertical: NexSpacing.md,
              ),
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
                      s('battery'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      appBar: NexAppBar(
        title: Text(l.settingsLandscape),
        actions: const [
          Padding(
            padding: EdgeInsetsDirectional.only(end: NexSpacing.md),
            child: Center(child: LandscapeBetaBadge()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth >= 640 && box.maxWidth > box.maxHeight) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: preview,
                    ),
                  ),
                  Expanded(child: controls),
                ],
              );
            }
            return Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: box.maxHeight * .42),
                  child: preview,
                ),
                const SizedBox(height: NexSpacing.sm),
                Expanded(child: controls),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget title(String key) =>
      Text(s(key), style: Theme.of(context).textTheme.titleSmall);

  Widget slider({
    required String key,
    required double value,
    required double max,
    required int steps,
    required String Function(double) format,
    required LandscapeOptions Function(double) update,
    VoidCallback? pick,
  }) {
    final theme = Theme.of(context);
    final readout = Text(
      format(value),
      textDirection: TextDirection.ltr,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: title(key)),
            const SizedBox(width: NexSpacing.sm),
            if (pick == null)
              readout
            else
              TextButton.icon(
                onPressed: pick,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: readout,
              ),
          ],
        ),
        Semantics(
          label: s(key),
          child: Slider(
            key: ValueKey('landscape-$key'),
            max: max,
            divisions: steps,
            value: value,
            semanticFormatterCallback: format,
            onChanged: (v) => change(update(v), dragging: true),
            onChangeEnd: (_) {
              if (redraw != null) paintLatest();
              flush();
            },
          ),
        ),
      ],
    );
  }

  String clockText(double value) {
    final minutes = value.round();
    return digits('${nexPad2(minutes ~/ 60)}:${nexPad2(minutes % 60)}');
  }

  Widget timePanel(LandscapeOptions options) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      slider(
        key: 'hour',
        value: options.minutes.toDouble(),
        max: 1439,
        steps: 1439,
        format: clockText,
        update: (v) => options.copyWith(minutes: v.round()),
        pick: () async {
          final result = await nexPickTime(
            context,
            initial: TimeOfDay(
              hour: options.minutes ~/ 60,
              minute: options.minutes % 60,
            ),
          );
          if (mounted && result != null) {
            change(options.copyWith(minutes: result.hour * 60 + result.minute));
          }
        },
      ),
      const SizedBox(height: NexSpacing.sm),
      title('season'),
      const SizedBox(height: NexSpacing.sm),
      choices(
        Season.values,
        options.season,
        (v) => change(options.copyWith(season: v)),
        label: (season) => s(season.name),
      ),
    ],
  );

  // Four equal cells per row when possible. Two (or one) give larger
  // type room without leaving the last weather option on its own.
  Widget choices<T extends Object>(
    List<T> values,
    T selected,
    ValueChanged<T> select, {
    required String Function(T) label,
    IconData Function(T)? icon,
  }) => LayoutBuilder(
    builder: (context, box) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final minWidth = (NexModuleStrings.persian(context) ? 70 : 82) * scale;
      const gap = NexSpacing.sm;
      final columns = box.maxWidth >= minWidth * 4 + gap * 3
          ? 4
          : box.maxWidth >= minWidth * 2 + gap
          ? 2
          : 1;
      final width = (box.maxWidth + gap) / columns - gap;
      final radius = BorderRadius.circular(NexRadius.md);
      Widget option(T item) {
        final active = selected == item;
        final ink = active ? scheme.onPrimary : scheme.onSurface;
        return SizedBox(
          width: width,
          child: NexTappable(
            key: ValueKey('landscape-${item is Enum ? item.name : item}'),
            selected: active,
            shape: RoundedRectangleBorder(borderRadius: radius),
            onTap: () => select(item),
            child: AnimatedContainer(
              duration: NexMotion.of(context, NexMotion.fast),
              constraints: const BoxConstraints(minHeight: nexMinTapTarget),
              width: width,
              padding: const EdgeInsets.symmetric(
                vertical: NexSpacing.sm,
                horizontal: NexSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: active ? scheme.primary : scheme.surface,
                borderRadius: radius,
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon(item), size: 20, color: ink),
                    const SizedBox(height: NexSpacing.xs),
                  ],
                  Text(
                    label(item),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: ink,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final value in values) option(value)],
      );
    },
  );

  Widget weatherPanel(LandscapeOptions options) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      slider(
        key: 'wind',
        value: options.wind,
        max: 1,
        steps: 100,
        format: (v) => digits(
          '${(v * 100).round()}${NexModuleStrings.persian(context) ? '٪' : '%'}',
        ),
        update: (v) => options.copyWith(wind: v),
      ),
      const SizedBox(height: NexSpacing.sm),
      choices(
        Weather.values,
        options.weather,
        (v) => change(options.copyWith(weather: v)),
        label: (weather) => s(weather.name),
        icon: (weather) => switch (weather) {
          Weather.clear => Icons.wb_sunny_outlined,
          Weather.scattered => Icons.wb_cloudy_outlined,
          Weather.cloudy => Icons.cloud_rounded,
          Weather.rain => Icons.water_drop_outlined,
          Weather.snow => Icons.ac_unit_rounded,
          Weather.windy => Icons.air_rounded,
          Weather.fog => Icons.foggy,
          Weather.storm => Icons.thunderstorm_outlined,
        },
      ),
    ],
  );

  String speedText(double value) =>
      value == 0 ? s('still') : digits('${value.toStringAsFixed(1)}×');

  Widget motionPanel(LandscapeOptions options) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      slider(
        key: 'speed',
        value: options.speed,
        max: 2,
        steps: 20,
        format: speedText,
        update: (v) => options.copyWith(speed: v),
      ),
      const SizedBox(height: NexSpacing.sm),
      choices(
        const [0.0, .5, 1.0, 2.0],
        options.speed,
        (v) => change(options.copyWith(speed: v)),
        label: speedText,
      ),
      if (MediaQuery.disableAnimationsOf(context))
        Padding(
          padding: const EdgeInsets.only(top: NexSpacing.sm),
          child: Text(
            s('reduced'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
    ],
  );
}

class LandscapeBetaBadge extends StatelessWidget {
  const LandscapeBetaBadge({super.key});
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: const StadiumBorder(),
      color: Theme.of(context).colorScheme.primaryContainer,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.sm,
        vertical: NexSpacing.xs,
      ),
      child: Text(
        damavandStrings(context, 'beta'),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer),
      ),
    ),
  );
}
