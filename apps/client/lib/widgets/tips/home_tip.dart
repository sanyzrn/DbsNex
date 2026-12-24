import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/route_observer.dart';
import '../route_probe.dart';
import 'nex_tips.dart';
import 'tip_schedule.dart';

/// The home screen's tip, when the schedule has one (2.8.4): one small card
/// above the notes, in the tip's own colour, with a button when the tip
/// leads somewhere and a close. Nothing at all the rest of the time.
///
/// The catalogue is [nexTips]; when one appears is [NexTipSchedule].
class NexHomeTip extends StatefulWidget {
  const NexHomeTip({
    super.key,
    required this.preferences,
    required this.notes,
    required this.onOpen,
    this.hidden = false,
    this.compactBuilder,
    this.tips,
    this.clock,
  });

  final NexPreferences preferences;

  /// The home screen's notes, for the tips that only fit some libraries.
  final List<Note> notes;

  /// Takes the person where a tip's button points.
  final void Function(NexTipTarget target) onOpen;

  /// While a search is running: tips are about the home screen.
  final bool hidden;
  final Widget Function()? compactBuilder;

  /// For tests: another catalogue, another clock.
  final List<NexTip>? tips;
  final DateTime Function()? clock;

  @override
  State<NexHomeTip> createState() => _NexHomeTipState();
}

class _NexHomeTipState extends State<NexHomeTip>
    with WidgetsBindingObserver, RouteAware {
  NexTip? _tip;
  late NexTipState _state = NexTipState.parse(widget.preferences.tipState);
  Timer? _recheck;
  ModalRoute<Object?>? _route;
  bool _routeCurrent = true;
  bool _evaluatedOnce = false;

  DateTime get _now => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.preferences.addListener(_evaluate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_evaluatedOnce) {
      _evaluatedOnce = true;
      _evaluate(rebuild: false);
    }
  }

  void _attachRoute(ModalRoute<Object?>? route) {
    if (identical(route, _route)) return;
    if (_route != null) nexRouteObserver.unsubscribe(this);
    _route = route;
    if (route is ModalRoute<void>) {
      nexRouteObserver.subscribe(this, route);
    }
    final current = route?.isCurrent ?? true;
    if (_routeCurrent == current) return;
    _routeCurrent = current;
    _evaluate();
  }

  @override
  void didPushNext() {
    _routeCurrent = false;
    _recheck?.cancel();
  }

  @override
  void didPopNext() {
    _routeCurrent = true;
    final route = _route;
    final exit = route == null ? null : nexRouteObserver.exitAbove(route);
    void refresh() {
      if (!mounted || !_routeCurrent) return;
      if (widget.compactBuilder != null) {
        // The panel may have dismissed or acted on this same scheduled tip.
        _state = NexTipState.parse(widget.preferences.tipState);
      }
      _evaluate();
    }

    if (exit != null) {
      unawaited(exit.then<void>((_) => refresh()));
    } else {
      refresh();
    }
  }

  @override
  void didUpdateWidget(NexHomeTip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final preferencesChanged = oldWidget.preferences != widget.preferences;
    if (preferencesChanged) {
      oldWidget.preferences.removeListener(_evaluate);
      widget.preferences.addListener(_evaluate);
      _state = NexTipState.parse(widget.preferences.tipState);
    }
    if (preferencesChanged ||
        oldWidget.hidden != widget.hidden ||
        !identical(oldWidget.notes, widget.notes) ||
        oldWidget.tips != widget.tips) {
      _evaluate(rebuild: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _evaluate();
    } else {
      _recheck?.cancel();
    }
  }

  @override
  void dispose() {
    _recheck?.cancel();
    if (_route != null) nexRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    widget.preferences.removeListener(_evaluate);
    super.dispose();
  }

  void _evaluate({bool rebuild = true}) {
    _recheck?.cancel();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!_routeCurrent ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }

    NexTip? tip;
    if (!widget.hidden && widget.preferences.showTips) {
      final now = _now;
      final (picked, state, nextCheck) = NexTipSchedule.pick(
        tips: widget.tips ?? nexTips,
        state: _state,
        context: NexTipContext(
          notes: widget.notes,
          preferences: widget.preferences,
          platform: defaultTargetPlatform,
        ),
        now: now,
      );
      tip = picked;
      _save(state);
      if (nextCheck != null) {
        _recheck = Timer(nextCheck.difference(now), _evaluate);
      }
    }
    if (identical(tip, _tip)) return;
    if (rebuild) {
      setState(() => _tip = tip);
    } else {
      _tip = tip;
    }
  }

  void _save(NexTipState state) {
    if (identical(state, _state)) return;
    _state = state;
    unawaited(widget.preferences.setTipState(state.toJson()));
  }

  void _close(NexTip tip, {bool acted = false}) {
    if (_tip?.id != tip.id || widget.hidden || !_routeCurrent) return;
    _save(NexTipSchedule.closed(_state, now: _now, acted: acted));
    _evaluate();
    if (acted) {
      if (tip.target case final target?) widget.onOpen(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tip = widget.hidden ? null : _tip;
    final Widget body;
    if (widget.compactBuilder case final compact?) {
      body = NexAnimatedSize(
        child: tip == null ? const SizedBox.shrink() : compact(),
      );
    } else {
      body = NexAnimatedSize(
        duration: NexMotion.standard,
        reverseDuration: NexMotion.standard,
        child: AnimatedSwitcher(
          duration: NexMotion.of(context, NexMotion.standard),
          child: tip == null
              ? const SizedBox(width: double.infinity)
              : _TipCard(
                  key: ValueKey('home-tip-${tip.id}'),
                  tip: tip,
                  // Someone who keeps closing them is offered a way out.
                  offerOff: _state.ignored >= 2,
                  onClose: () => _close(tip),
                  onAction: tip.target == null
                      ? null
                      : () => _close(tip, acted: true),
                  onTurnOff: () {
                    _close(tip);
                    unawaited(widget.preferences.setShowTips(false));
                  },
                ),
        ),
      );
    }
    return NexRouteProbe(onRoute: _attachRoute, child: body);
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    super.key,
    required this.tip,
    required this.offerOff,
    required this.onClose,
    required this.onAction,
    required this.onTurnOff,
  });

  final NexTip tip;
  final bool offerOff;
  final VoidCallback onClose;
  final VoidCallback? onAction;
  final VoidCallback onTurnOff;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final color = tip.hue.of(theme.brightness);
    final action = tip.action;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.sm,
      ),
      child: Semantics(
        container: true,
        label: l10n.tipLabel,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(NexRadius.lg),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.xs,
              NexSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: NexSpacing.xs),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(NexRadius.md),
                    ),
                    child: Icon(tip.icon, size: 20, color: color),
                  ),
                ),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip.title(l10n),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tip.body(l10n),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                        if (onAction != null || offerOff)
                          Wrap(
                            spacing: NexSpacing.xs,
                            children: [
                              if (action != null && onAction != null)
                                TextButton(
                                  key: const ValueKey('home-tip-action'),
                                  onPressed: onAction,
                                  style: TextButton.styleFrom(
                                    foregroundColor: color,
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 40),
                                  ),
                                  child: Text(action(l10n)),
                                ),
                              if (offerOff)
                                TextButton(
                                  key: const ValueKey('home-tip-off'),
                                  onPressed: onTurnOff,
                                  style: TextButton.styleFrom(
                                    foregroundColor: scheme.onSurfaceVariant,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: NexSpacing.sm,
                                    ),
                                    minimumSize: const Size(0, 40),
                                  ),
                                  child: Text(l10n.tipTurnOff),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('home-tip-close'),
                  tooltip: l10n.tipClose,
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, size: 20),
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
