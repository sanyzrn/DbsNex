import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/timeline_shelves.dart';

part 'home_layout_shortcuts.dart';

enum _LayoutKey { sections, view, arrange, density, randomTheme }

// Density is a second row under Display; it also remains available in the
// existing profile shortcuts, but no longer needs its own console key.
const _consoleKeys = [
  _LayoutKey.sections,
  _LayoutKey.view,
  _LayoutKey.arrange,
  _LayoutKey.randomTheme,
];

typedef _Choice = ({
  String key,
  String label,
  Widget face,
  bool active,
  VoidCallback select,
});

/// Live Home controls. The readouts stay in place while just one set of
/// options opens above them. No settings are held in the sheet itself.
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
      _LayoutKey.randomTheme => const [],
    };
  }

  String caption(AppLocalizations l) => switch (this) {
    _LayoutKey.sections => l.layoutConsoleSections,
    _LayoutKey.view => l.timelineView,
    _LayoutKey.arrange => l.timelineArrange,
    _LayoutKey.density => l.cardDensity,
    _LayoutKey.randomTheme => l.layoutRandomTheme,
  };
}

class _HomeLayoutSheetState extends State<HomeLayoutSheet> {
  _LayoutKey? _open;

  String _fullCaption(_LayoutKey key, AppLocalizations l) => switch (key) {
    _LayoutKey.sections => l.layoutShowSection,
    _ => key.caption(l),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.preferences,
    builder: (context, _) {
      final l = AppLocalizations.of(context);
      final theme = Theme.of(context);
      final open = _open;
      final options = {
        for (final k in _LayoutKey.values)
          k: k.choices(widget.preferences, l, context),
      };
      final largeText = MediaQuery.textScalerOf(context).scale(12) >= 19;

      final duration = NexMotion.of(context, NexMotion.standard);
      final well = open == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: largeText
                  ? const EdgeInsets.only(top: NexSpacing.xs)
                  : const EdgeInsets.only(bottom: NexSpacing.xs),
              child: _ChoiceWell(
                key: ValueKey(open),
                title: _fullCaption(open, l),
                footnote: open == _LayoutKey.arrange
                    ? l.timelineArrangeHint(
                        widget.preferences.timelineArrangement.name,
                      )
                    : null,
                sections: open == _LayoutKey.sections,
                choices: options[open]!,
                secondTitle: open == _LayoutKey.view ? l.cardDensity : null,
                secondChoices: open == _LayoutKey.view
                    ? options[_LayoutKey.density]!
                    : const [],
              ),
            );
      final panel = duration == Duration.zero
          ? well
          : AnimatedSize(
              alignment: largeText
                  ? Alignment.topCenter
                  : Alignment.bottomCenter,
              duration: duration,
              curve: NexMotion.curve,
              child: well,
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
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: nexMinTapTarget),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  l.layoutTitle,
                  style: largeText
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.titleLarge,
                ),
              ),
            ),
            if (!largeText) panel,
            DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.58,
                ),
                borderRadius: BorderRadius.circular(NexRadius.lg),
              ),
              child: Padding(
                padding: const EdgeInsets.all(NexSpacing.xs),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = NexSpacing.xs;
                    final width = constraints.maxWidth;
                    final wide =
                        width >=
                            (nexMinTapTarget + gap) * _consoleKeys.length -
                                gap &&
                        MediaQuery.textScalerOf(context).scale(12) < 21;
                    final columns = wide
                        ? _consoleKeys.length
                        : width < (nexMinTapTarget + gap) * 2 - gap
                        ? 1
                        : largeText
                        ? 2
                        : 3;
                    final tileWidth = (width - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final key in _consoleKeys)
                          SizedBox(
                            width: tileWidth,
                            child: _readout(
                              context,
                              key,
                              l,
                              options[key]!,
                              options[_LayoutKey.density]!,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (largeText) panel,
          ],
        ),
      );
    },
  );

  Widget _readout(
    BuildContext context,
    _LayoutKey key,
    AppLocalizations l,
    List<_Choice> choices,
    List<_Choice> densities,
  ) {
    if (key == _LayoutKey.randomTheme) {
      return _ConsoleButton(
        key: const ValueKey('layout-console-randomTheme'),
        label: l.layoutRandomTheme,
        action: true,
        onTap: () {
          if (_open != null) setState(() => _open = null);
          unawaited(
            widget.preferences.randomizeTheme(
              MediaQuery.platformBrightnessOf(context),
            ),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.shuffle_rounded, size: 20),
            const SizedBox(height: NexSpacing.xs),
            _ConsoleLabel(l.layoutRandomTheme, centered: true),
          ],
        ),
      );
    }
    final selected = choices.where((choice) => choice.active);
    final active = selected.firstOrNull;
    final value = switch (key) {
      _LayoutKey.sections => nexDigits(
        '${selected.length}',
        persian: l.localeName == 'fa',
      ),
      _LayoutKey.view => [
        if (active case final choice?) choice.label,
        densities.firstWhere((choice) => choice.active).label,
      ].join(' · '),
      _ => active?.label ?? '',
    };
    final face = switch (key) {
      _LayoutKey.view => NexIconTurn(
        icon: widget.preferences.timelineGrid
            ? Icons.grid_view_outlined
            : Icons.view_agenda_outlined,
        size: 20,
      ),
      _LayoutKey.sections => _ScaleMark(value),
      _ => active?.face ?? _ScaleMark(value),
    };
    final label = _ConsoleLabel(key.caption(l), centered: true);
    return _ConsoleButton(
      key: ValueKey('layout-console-${key.name}'),
      label: '${_fullCaption(key, l)}: $value',
      expanded: _open == key,
      onTap: () => setState(() => _open = _open == key ? null : key),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          face,
          const SizedBox(height: NexSpacing.xs),
          label,
        ],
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

class _ScaleMark extends StatelessWidget {
  const _ScaleMark(this.mark);

  final String mark;

  @override
  Widget build(BuildContext context) => Text(
    mark,
    textDirection: TextDirection.ltr,
    style: Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w700),
  );
}

class _ChoiceWell extends StatelessWidget {
  const _ChoiceWell({
    super.key,
    required this.title,
    required this.footnote,
    required this.sections,
    required this.choices,
    this.secondTitle,
    this.secondChoices = const [],
  });

  final String title;
  final String? footnote;
  final bool sections;
  final List<_Choice> choices;
  final String? secondTitle;
  final List<_Choice> secondChoices;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        color: theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!sections) Text(title, style: theme.textTheme.labelLarge),
            if (!sections) const SizedBox(height: NexSpacing.xs),
            _ChoiceOptions(choices: choices, sections: sections),
            if (secondTitle case final text?) ...[
              const SizedBox(height: NexSpacing.sm),
              Text(text, style: theme.textTheme.labelLarge),
              const SizedBox(height: NexSpacing.xs),
              _ChoiceOptions(choices: secondChoices, sections: false),
            ],
            if (footnote case final text?) ...[
              const SizedBox(height: NexSpacing.xs),
              Text(text, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChoiceOptions extends StatelessWidget {
  const _ChoiceOptions({required this.choices, required this.sections});

  final List<_Choice> choices;
  final bool sections;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = NexSpacing.xs;
      final width = constraints.maxWidth;
      final largeText = MediaQuery.textScalerOf(context).scale(12) >= 19;
      final singleRow = !sections && !largeText && width >= choices.length * 64;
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
    this.expanded,
    this.active = false,
    this.toggle = false,
    this.sliding = false,
    this.action = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool? expanded;
  final bool active;
  final bool toggle;
  final bool sliding;
  final bool action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = expanded ?? active;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final radius = BorderRadius.circular(NexRadius.md);
    return Semantics(
      button: true,
      label: label,
      expanded: expanded,
      toggled: toggle ? active : null,
      selected: expanded == null && !toggle && !action ? active : null,
      onTap: onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.fast),
          curve: NexMotion.curve,
          decoration: sliding
              ? null
              : _choiceFill(
                  context,
                  selected,
                  option: expanded == null && !action,
                ),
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
