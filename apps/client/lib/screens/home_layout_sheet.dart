import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/timeline_shelves.dart';
import '../widgets/choice_cards.dart';
import 'home_control_center_settings.dart';

enum _LayoutKey { theme, sections, view, arrange, density }

typedef _Choice = ({
  String key,
  String label,
  Widget face,
  bool active,
  VoidCallback select,
});

/// Live, customizable Home controls. All visible groups stay open so their
/// changes can be seen immediately in the underlying Home.
class HomeLayoutSheet extends StatefulWidget {
  const HomeLayoutSheet({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  State<HomeLayoutSheet> createState() => _HomeLayoutSheetState();
}

extension _LayoutOptions on _LayoutKey {
  List<_Choice> choices(
    NexPreferences p,
    AppLocalizations l,
    BuildContext context,
  ) {
    _Choice toggle(
      String key,
      String label,
      IconData icon,
      bool active,
      Future<void> Function(bool) set,
    ) => (
      key: key,
      label: label,
      face: Icon(icon, size: 18),
      active: active,
      select: () => unawaited(set(!active)),
    );

    return switch (this) {
      _LayoutKey.theme => [
        for (final (mode, label) in [
          (NexAppearanceMode.light, l.themeLight),
          (NexAppearanceMode.dark, l.themeDark),
          (NexAppearanceMode.night, l.themeNight),
        ])
          (
            key: 'theme-${mode.wireName}',
            label: label,
            face: NexThemeSwatch(
              mode: mode,
              comfort: p.comfortMode,
              preset: p.effectiveThemePreset,
              accent: nexParseTagColor(p.accentSeed),
            ),
            active:
                p.appearanceMode.resolve(
                  MediaQuery.platformBrightnessOf(context),
                ) ==
                mode,
            select: () => unawaited(p.setAppearanceMode(mode)),
          ),
      ],
      _LayoutKey.sections => [
        toggle(
          'greeting',
          l.layoutGreeting,
          Icons.waving_hand_outlined,
          p.showGreeting,
          p.setShowGreeting,
        ),
        toggle(
          'summary',
          l.layoutDaySummary,
          Icons.auto_awesome_outlined,
          p.showDaySummary,
          p.setShowDaySummary,
        ),
        toggle(
          'search',
          l.layoutSearchField,
          Icons.search,
          p.showSearchField,
          p.setShowSearchField,
        ),
        toggle(
          'tags',
          l.layoutTagRow,
          Icons.sell_outlined,
          p.showTagRow,
          p.setShowTagRow,
        ),
        toggle(
          'tips',
          l.layoutTips,
          Icons.lightbulb_outline_rounded,
          p.showTips,
          p.setShowTips,
        ),
        toggle(
          'tool_dates',
          l.layoutToolDates,
          Icons.event_note_outlined,
          p.showToolDates,
          p.setShowToolDates,
        ),
      ],
      _LayoutKey.view => [
        for (final grid in [false, true])
          (
            key: grid ? 'view-grid' : 'view-list',
            label: grid ? l.timelineViewGrid : l.timelineViewList,
            face: Icon(
              grid ? Icons.grid_view_outlined : Icons.view_agenda_outlined,
              size: 20,
            ),
            active: p.timelineGrid == grid,
            select: () => unawaited(p.setTimelineGrid(grid)),
          ),
      ],
      _LayoutKey.arrange => [
        for (final by in NexTimelineArrangement.values)
          (
            key: 'arrange-${by.name}',
            label: switch (by) {
              NexTimelineArrangement.time => l.timelineArrangeTime,
              NexTimelineArrangement.type => l.timelineArrangeType,
              NexTimelineArrangement.tag => l.timelineArrangeTag,
            },
            face: Icon(switch (by) {
              NexTimelineArrangement.time => Icons.schedule_rounded,
              NexTimelineArrangement.type => Icons.category_outlined,
              NexTimelineArrangement.tag => Icons.sell_outlined,
            }, size: 20),
            active: p.timelineArrangement == by,
            select: () => unawaited(p.setTimelineArrangement(by)),
          ),
      ],
      _LayoutKey.density => [
        for (final density in NexCardDensity.values)
          (
            key: 'density-${density.name}',
            label: switch (density) {
              NexCardDensity.compact => l.cardDensityCompact,
              NexCardDensity.standard => l.cardDensityStandard,
              NexCardDensity.readable => l.cardDensityReadable,
            },
            face: Icon(switch (density) {
              NexCardDensity.compact => Icons.density_small,
              NexCardDensity.standard => Icons.density_medium,
              NexCardDensity.readable => Icons.density_large,
            }, size: 20),
            active: p.cardDensity == density,
            select: () => unawaited(p.setCardDensity(density)),
          ),
      ],
    };
  }
}

class _HomeLayoutSheetState extends State<HomeLayoutSheet> {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.preferences,
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final preferences = widget.preferences;
      final options = {
        for (final k in _LayoutKey.values)
          k: k.choices(preferences, l, context),
      };
      final visible = preferences.homeControlCenter.where(
        (entry) => entry.visible,
      );
      return SingleChildScrollView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          0,
          NexSpacing.md,
          NexSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l.layoutTitle, style: theme.textTheme.titleLarge),
                ),
                IconButton(
                  key: const ValueKey('layout-manage-controls'),
                  tooltip: l.controlCenterCustomizeHint,
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () => Navigator.of(context).push<void>(
                    NexPageRoute<void>(
                      builder: (_) =>
                          HomeControlCenterSettings(preferences: preferences),
                    ),
                  ),
                ),
              ],
            ),
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.all(NexSpacing.sm),
                child: Text(l.controlCenterEmpty),
              ),
            for (final entry in visible)
              Padding(
                key: ValueKey('layout-console-${entry.control.name}'),
                padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                child: switch (entry.control) {
                  NexHomeControl.theme => _ControlGroup(
                    title: l.appearanceModeSetting,
                    child: _ChoiceOptions(
                      choices: options[_LayoutKey.theme]!,
                      sections: false,
                    ),
                  ),
                  NexHomeControl.view => _ControlGroup(
                    title: l.controlCenterDisplay,
                    framed: false,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final largeText =
                            MediaQuery.textScalerOf(context).scale(12) >= 19;
                        final view = _ControlFrame(
                          key: const ValueKey('layout-view-frame'),
                          child: _ChoiceOptions(
                            choices: options[_LayoutKey.view]!,
                            sections: false,
                            compact: true,
                          ),
                        );
                        final density = _ControlFrame(
                          key: const ValueKey('layout-density-frame'),
                          child: _ChoiceOptions(
                            choices: options[_LayoutKey.density]!,
                            sections: false,
                            compact: true,
                          ),
                        );
                        if (largeText || constraints.maxWidth < 280) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              view,
                              const SizedBox(height: NexSpacing.sm),
                              density,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 2, child: view),
                            const SizedBox(width: NexSpacing.sm),
                            Expanded(flex: 3, child: density),
                          ],
                        );
                      },
                    ),
                  ),
                  NexHomeControl.arrange => _ControlGroup(
                    title: l.timelineArrange,
                    child: _ChoiceOptions(
                      choices: options[_LayoutKey.arrange]!,
                      sections: false,
                    ),
                  ),
                  NexHomeControl.sections => _ControlGroup(
                    title: l.controlCenterSections,
                    child: _ChoiceOptions(
                      choices: options[_LayoutKey.sections]!,
                      sections: true,
                    ),
                  ),
                  NexHomeControl.randomTheme => _ConsoleButton(
                    label: l.layoutRandomTheme,
                    action: true,
                    onTap: () => unawaited(
                      preferences.randomizeTheme(
                        MediaQuery.platformBrightnessOf(context),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.shuffle_rounded, size: 20),
                        const SizedBox(width: NexSpacing.sm),
                        Flexible(child: Text(l.layoutRandomTheme)),
                      ],
                    ),
                  ),
                },
              ),
          ],
        ),
      );
    },
  );
}

class _ControlGroup extends StatelessWidget {
  const _ControlGroup({
    required this.title,
    required this.child,
    this.framed = true,
  });

  final String title;
  final Widget child;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: NexSpacing.xs),
        if (framed) _ControlFrame(child: child) else child,
      ],
    );
  }
}

class _ControlFrame extends StatelessWidget {
  const _ControlFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.58,
        ),
        borderRadius: BorderRadius.circular(NexRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.xs),
        child: child,
      ),
    );
  }
}

class _ConsoleLabel extends StatelessWidget {
  const _ConsoleLabel(this.label, {this.centered = false});

  final String label;
  final bool centered;

  @override
  Widget build(BuildContext context) => Text(
    label,
    textAlign: centered ? TextAlign.center : TextAlign.start,
    style: Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: DefaultTextStyle.of(context).style.color),
  );
}

class _ChoiceOptions extends StatelessWidget {
  const _ChoiceOptions({
    required this.choices,
    required this.sections,
    this.compact = false,
  });

  final List<_Choice> choices;
  final bool sections;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = NexSpacing.xs;
      final width = constraints.maxWidth;
      final largeText = MediaQuery.textScalerOf(context).scale(12) >= 19;
      final minWidth = compact ? nexMinTapTarget : 64.0;
      final singleRow =
          !sections &&
          !largeText &&
          width >= choices.length * minWidth + (choices.length - 1) * gap;
      if (singleRow) {
        return _SlidingChoices(choices: choices);
      }
      final columns = width < 160 || (sections && largeText)
          ? 1
          : sections && width >= 270 && !largeText
          ? 3
          : 2;
      final tileWidth = (width - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final choice in choices)
            SizedBox(
              width: tileWidth,
              child: _ChoiceTile(choice: choice, toggle: sections),
            ),
        ],
      );
    },
  );
}

/// A single highlight follows the selected choice on a row. At larger text
/// sizes the choices wrap and each paints its own highlight.
class _SlidingChoices extends StatelessWidget {
  const _SlidingChoices({required this.choices});

  final List<_Choice> choices;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = NexSpacing.xs;
      final selected = choices.indexWhere((choice) => choice.active);
      final tileWidth =
          (constraints.maxWidth - gap * (choices.length - 1)) / choices.length;
      return Stack(
        children: [
          if (selected >= 0)
            AnimatedPositionedDirectional(
              start: selected * (tileWidth + gap),
              width: tileWidth,
              top: 0,
              bottom: 0,
              duration: NexMotion.of(context, NexMotion.standard),
              curve: NexMotion.moveCurve,
              child: DecoratedBox(decoration: _choiceFill(context, true)),
            ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, choice) in choices.indexed) ...[
                  if (index > 0) const SizedBox(width: gap),
                  Expanded(child: _ChoiceTile(choice: choice, sliding: true)),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.choice,
    this.toggle = false,
    this.sliding = false,
  });

  final _Choice choice;
  final bool toggle;
  final bool sliding;

  @override
  Widget build(BuildContext context) => _ConsoleButton(
    key: ValueKey('layout-${choice.key}'),
    label: choice.label,
    active: choice.active,
    toggle: toggle,
    sliding: sliding,
    onTap: choice.select,
    child: toggle
        ? Row(
            children: [
              choice.face,
              const SizedBox(width: NexSpacing.xs),
              Expanded(child: _ConsoleLabel(choice.label)),
              // Reserve the mark's space so toggling cannot rewrap the label.
              Opacity(
                opacity: choice.active ? 1 : 0,
                child: const Icon(Icons.check_rounded, size: 13),
              ),
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              choice.face,
              const SizedBox(height: NexSpacing.xs),
              _ConsoleLabel(choice.label, centered: true),
            ],
          ),
  );
}

BoxDecoration _choiceFill(
  BuildContext context,
  bool selected, {
  bool option = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: selected
        ? scheme.primaryContainer
        : option
        ? scheme.surfaceContainerHighest.withValues(alpha: 0.62)
        : Colors.transparent,
    borderRadius: BorderRadius.circular(NexRadius.md),
    border: Border.all(color: selected ? scheme.primary : Colors.transparent),
  );
}

class _ConsoleButton extends StatelessWidget {
  const _ConsoleButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.active = false,
    this.toggle = false,
    this.sliding = false,
    this.action = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool active;
  final bool toggle;
  final bool sliding;
  final bool action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = active;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final radius = BorderRadius.circular(NexRadius.md);
    return Semantics(
      button: true,
      label: label,
      toggled: toggle ? active : null,
      selected: !toggle && !action ? active : null,
      onTap: onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.fast),
          curve: NexMotion.curve,
          decoration: sliding
              ? null
              : _choiceFill(context, selected, option: !action),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              // The animated selection already gives visual feedback on tap.
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              excludeFromSemantics: true,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: nexMinTapTarget),
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.xs),
                  child: Center(
                    child: ExcludeSemantics(
                      child: IconTheme.merge(
                        data: IconThemeData(color: foreground),
                        child: DefaultTextStyle.merge(
                          style: TextStyle(color: foreground),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
