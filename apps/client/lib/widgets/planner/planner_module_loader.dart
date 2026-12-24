import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_registry.dart';
import '../../modules/module_shared.dart';
import '../../modules/nex_module_store.dart';
import '../../modules/nex_stored_module.dart';
import '../../platform/nex_services.dart';
import '../plan_calendar_model.dart';
import 'planner_logic.dart';

/// Extensible loader gathering `duesBetween()` from every active
/// [NexStoredModule] into [PlanModuleDue] entries for the Hybrid Planner.
///
/// - Any module added to `nexModules` that implements `dues()` appears
///   automatically without modifying Planner UI code.
/// - Only the module that actually changed is re-read (debounced), matching
///   `NexToolDates`.
/// - Failures are isolated per module so one broken store never hides the rest.
/// - Sensitive modules ([nexSensitivePlanModuleIds]) and `private: true` dues
///   are strictly flagged so their titles and amounts stay masked.
class PlanModuleDuesLoader extends StatefulWidget {
  const PlanModuleDuesLoader({
    super.key,
    required this.services,
    required this.from,
    required this.to,
    required this.builder,
  });

  final NexServices services;
  final DateTime from;
  final DateTime to;
  final Widget Function(
    BuildContext context,
    List<PlanModuleDue> dues,
    bool hasErrors,
    VoidCallback retry,
  )
  builder;

  @override
  State<PlanModuleDuesLoader> createState() => _PlanModuleDuesLoaderState();
}

class _PlanModuleDuesLoaderState extends State<PlanModuleDuesLoader> {
  final Map<String, List<ModuleDue>> _rawByModule = {};
  final Set<String> _failedModules = {};
  final Set<String> _pendingModules = {};
  StreamSubscription<String>? _changes;
  Timer? _debounce;
  String _activeIds = '';
  int _loads = 0;

  @override
  void initState() {
    super.initState();
    _attach();
    unawaited(_loadAll());
  }

  @override
  void didUpdateWidget(covariant PlanModuleDuesLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services) {
      _detach(oldWidget.services);
      _attach();
      unawaited(_loadAll());
    } else if (oldWidget.from != widget.from || oldWidget.to != widget.to) {
      unawaited(_loadAll());
    }
  }

  void _attach() {
    widget.services.preferences.addListener(_onPrefsChanged);
    _changes = widget.services.moduleChanges.listen(_onModuleChanged);
    _activeIds = _currentModuleIds();
  }

  void _detach(NexServices services) {
    _debounce?.cancel();
    unawaited(_changes?.cancel());
    services.preferences.removeListener(_onPrefsChanged);
  }

  @override
  void dispose() {
    _detach(widget.services);
    super.dispose();
  }

  String _currentModuleIds() => [
    for (final m in nexModulesOn(widget.services.preferences))
      if (m is NexStoredModule) m.id,
  ].join(',');

  void _onPrefsChanged() {
    final ids = _currentModuleIds();
    if (ids == _activeIds) return;
    _activeIds = ids;
    unawaited(_loadAll());
  }

  void _onModuleChanged(String moduleId) {
    _pendingModules.add(moduleId);
    _debounce?.cancel();
    _debounce = Timer(NexMotion.pop, () {
      final ids = List.of(_pendingModules);
      _pendingModules.clear();
      if (mounted) unawaited(_loadSubset(ids));
    });
  }

  List<NexStoredModule> _modules() => [
    for (final m in nexModulesOn(widget.services.preferences))
      if (m is NexStoredModule) m,
  ];

  Future<void> _loadAll() async {
    final load = ++_loads;
    final modules = _modules();
    final results = await Future.wait([
      for (final m in modules) _readOne(m, widget.from, widget.to),
    ]);
    if (!mounted || load != _loads) return;
    setState(() {
      _rawByModule.clear();
      _failedModules.clear();
      for (var i = 0; i < modules.length; i++) {
        final (:dues, :failed) = results[i];
        if (failed) {
          _failedModules.add(modules[i].id);
        } else if (dues.isNotEmpty) {
          _rawByModule[modules[i].id] = dues;
        }
      }
    });
  }

  Future<void> _loadSubset(List<String> ids) async {
    final load = ++_loads;
    final active = {for (final m in _modules()) m.id: m};
    final updates = <String, ({List<ModuleDue> dues, bool failed})>{};
    await Future.wait([
      for (final id in ids)
        if (active[id] case final module?)
          _readOne(module, widget.from, widget.to).then((r) {
            updates[id] = r;
          }),
    ]);
    if (!mounted || load != _loads) return;
    setState(() {
      for (final id in ids) {
        _rawByModule.remove(id);
        _failedModules.remove(id);
        if (!active.containsKey(id)) continue;
        final result = updates[id];
        if (result == null) continue;
        if (result.failed) {
          _failedModules.add(id);
        } else if (result.dues.isNotEmpty) {
          _rawByModule[id] = result.dues;
        }
      }
    });
  }

  Future<({List<ModuleDue> dues, bool failed})> _readOne(
    NexStoredModule module,
    DateTime from,
    DateTime to,
  ) async {
    try {
      final list = await module.dues(
        NexModuleStore(widget.services, module.id),
        from,
        to,
      );
      return (dues: list, failed: false);
    } catch (_) {
      return (dues: const <ModuleDue>[], failed: true);
    }
  }

  List<PlanModuleDue> _project(AppLocalizations l10n) {
    final persian = l10n.localeName.startsWith('fa');
    final out = <PlanModuleDue>[];
    for (final module in _modules()) {
      final dues = _rawByModule[module.id];
      if (dues == null || dues.isEmpty) continue;
      final moduleTitle = module.title(l10n);
      final moduleSensitive = nexSensitivePlanModuleIds.contains(module.id);
      for (final due in dues) {
        final localAt = due.at.toLocal();
        final label =
            module.dueLabel(l10n, due.kind) ?? due.labelFor(persian: persian);
        final sensitive = moduleSensitive || due.private;
        out.add(
          PlanModuleDue(
            id: due.id,
            moduleId: module.id,
            moduleTitle: moduleTitle,
            recordKind: due.recordKind,
            recordId: due.recordId,
            at: localAt,
            kind: due.kind,
            // Never pass sensitive titles into the planner projection.
            title: sensitive ? '' : due.title,
            label: label,
            isSensitive: sensitive,
            isDateOnly: localAt.hour == 0 && localAt.minute == 0,
            done: due.done,
            passes: due.passes,
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return widget.builder(
      context,
      _project(l10n),
      _failedModules.isNotEmpty,
      () => unawaited(_loadAll()),
    );
  }
}
