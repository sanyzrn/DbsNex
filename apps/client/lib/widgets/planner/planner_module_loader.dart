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

/// Shared helper to fetch `duesBetween()` from all active [NexStoredModule]s
/// for an arbitrary date range (reused by both live loader and month sheet).
Future<List<PlanModuleDue>> nexLoadPlanModuleDues(
  NexServices services,
  AppLocalizations l10n, {
  required DateTime from,
  required DateTime to,
  DateTime? now,
  VoidCallback? onIncomplete,
  bool forMonth = false,
}) async {
  final at = now ?? DateTime.now();
  final modules = [
    for (final m in nexModulesOn(services.preferences))
      if (m is NexStoredModule) m,
  ];
  final rawResults = await Future.wait([
    for (final module in modules)
      _safeReadModule(services, module, from, to, at, forMonth: forMonth),
  ]);
  final persian = l10n.localeName.startsWith('fa');
  final out = <PlanModuleDue>[];
  for (var i = 0; i < modules.length; i++) {
    final (:dues, :failed) = rawResults[i];
    if (failed) onIncomplete?.call();
    if (dues.isEmpty) continue;
    out.addAll(
      _projectModuleDues(
        modules[i],
        dues,
        l10n,
        persian: persian,
        forMonth: forMonth,
      ),
    );
  }
  return out;
}

Future<({List<ModuleDue> dues, bool failed})> _safeReadModule(
  NexServices services,
  NexStoredModule module,
  DateTime from,
  DateTime to,
  DateTime now, {
  bool forMonth = false,
}) async {
  try {
    final store = NexModuleStore(services, module.id);
    final list = forMonth
        ? await module.monthDues(store, from, to, now)
        : await module.duesAt(store, from, to, now);
    return (dues: list, failed: false);
  } catch (_) {
    return (dues: const <ModuleDue>[], failed: true);
  }
}

List<PlanModuleDue> _projectModuleDues(
  NexStoredModule module,
  List<ModuleDue> dues,
  AppLocalizations l10n, {
  required bool persian,
  bool forMonth = false,
}) {
  final moduleTitle = module.title(l10n);
  final moduleSensitive = nexSensitivePlanModuleIds.contains(module.id);
  final out = <PlanModuleDue>[];
  for (final due in dues) {
    final localAt = due.at.toLocal();
    final label =
        module.dueLabel(l10n, due.kind) ?? due.labelFor(persian: persian);
    final sensitive = moduleSensitive || due.private;
    // These sources store a clock time even when it falls at midnight.
    final timed =
        forMonth &&
        ((module.id == 'medicine' && due.kind == 'dose') ||
            (module.id == 'parking' && due.kind == 'paid-until'));
    out.add(
      PlanModuleDue(
        id: due.id,
        moduleId: module.id,
        moduleTitle: moduleTitle,
        recordKind: due.recordKind,
        recordId: due.recordId,
        at: localAt,
        kind: due.kind,
        // Never retain sensitive titles inside Planner projections.
        title: sensitive ? '' : due.title,
        label: label,
        isSensitive: sensitive,
        isDateOnly: !timed && localAt.hour == 0 && localAt.minute == 0,
        done: due.done,
        passes: due.passes,
      ),
    );
  }
  return out;
}

/// Extensible loader gathering `duesBetween()` from every active
/// [NexStoredModule] into [PlanModuleDue] entries for the Hybrid Planner.
///
/// Uses both a range generation ([_rangeGen]) and per-module generations
/// ([_moduleGen]) so overlapping full loads, debounced partial writes, rapid
/// month/range changes, and enable/disable toggles never drop or resurrect
/// stale module data.
class PlanModuleDuesLoader extends StatefulWidget {
  const PlanModuleDuesLoader({
    super.key,
    required this.services,
    required this.from,
    required this.to,
    this.clock,
    required this.builder,
  });

  final NexServices services;
  final DateTime from;
  final DateTime to;
  final DateTime Function()? clock;
  final Widget Function(
    BuildContext context,
    List<PlanModuleDue> dues,
    bool hasErrors,
    bool loading,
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
  final Set<String> _reading = {};
  final Map<String, int> _moduleGen = {};
  Set<String> _activeIds = {};
  StreamSubscription<String>? _changes;
  Timer? _debounce;
  int _rangeGen = 0;
  int _projectionRevision = 0;
  (int, String)? _projectedKey;
  List<PlanModuleDue> _projected = const <PlanModuleDue>[];

  @override
  void initState() {
    super.initState();
    _attach();
    unawaited(_reloadRange(clearExisting: true));
  }

  @override
  void didUpdateWidget(covariant PlanModuleDuesLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.services != widget.services) {
      _detach(oldWidget.services);
      _attach();
      unawaited(_reloadRange(clearExisting: true));
    } else if (oldWidget.from != widget.from ||
        oldWidget.to != widget.to ||
        oldWidget.clock != widget.clock) {
      unawaited(_reloadRange(clearExisting: true));
    }
  }

  void _attach() {
    widget.services.preferences.addListener(_onPrefsChanged);
    _changes = widget.services.moduleChanges.listen(_onModuleChanged);
    _activeIds = _currentModuleIds();
  }

  void _detach(NexServices services) {
    _debounce?.cancel();
    _pendingModules.clear();
    unawaited(_changes?.cancel());
    services.preferences.removeListener(_onPrefsChanged);
  }

  @override
  void dispose() {
    _rangeGen++;
    _detach(widget.services);
    super.dispose();
  }

  List<NexStoredModule> _modules() => [
    for (final m in nexModulesOn(widget.services.preferences))
      if (m is NexStoredModule) m,
  ];

  Set<String> _currentModuleIds() => {for (final m in _modules()) m.id};

  void _onPrefsChanged() {
    final nextIds = _currentModuleIds();
    if (nextIds.length == _activeIds.length &&
        nextIds.containsAll(_activeIds)) {
      return;
    }
    final removed = _activeIds.difference(nextIds);
    final added = nextIds.difference(_activeIds);
    _activeIds = nextIds;

    if (removed.isNotEmpty) {
      setState(() {
        for (final id in removed) {
          _rawByModule.remove(id);
          _failedModules.remove(id);
          _pendingModules.remove(id);
          _reading.remove(id);
          _moduleGen[id] = (_moduleGen[id] ?? 0) + 1;
        }
        _projectionRevision++;
      });
    }
    if (added.isNotEmpty) {
      unawaited(_loadModules(added.toList()));
    }
  }

  void _onModuleChanged(String moduleId) {
    if (!_activeIds.contains(moduleId)) return;
    if (_reading.add(moduleId)) setState(() {});
    _pendingModules.add(moduleId);
    _debounce?.cancel();
    _debounce = Timer(NexMotion.pop, () {
      final ids = List.of(_pendingModules);
      _pendingModules.clear();
      if (mounted && ids.isNotEmpty) unawaited(_loadModules(ids));
    });
  }

  Future<void> _reloadRange({required bool clearExisting}) async {
    _debounce?.cancel();
    _pendingModules.clear();
    _rangeGen++;
    final rangeGen = _rangeGen;
    final modules = _modules();
    _reading
      ..clear()
      ..addAll(_activeIds);
    final from = widget.from;
    final to = widget.to;
    final now = widget.clock?.call() ?? DateTime.now();
    final services = widget.services;

    if (clearExisting &&
        (_rawByModule.isNotEmpty || _failedModules.isNotEmpty)) {
      setState(() {
        _rawByModule.clear();
        _failedModules.clear();
        _projectionRevision++;
      });
    }

    final expected = <String, int>{};
    for (final m in modules) {
      final gen = (_moduleGen[m.id] ?? 0) + 1;
      _moduleGen[m.id] = gen;
      expected[m.id] = gen;
    }

    final results = await Future.wait([
      for (final m in modules) _safeReadModule(services, m, from, to, now),
    ]);
    if (!mounted || rangeGen != _rangeGen) return;

    final updates = <String, ({List<ModuleDue> dues, bool failed})>{};
    for (var i = 0; i < modules.length; i++) {
      final id = modules[i].id;
      if (_moduleGen[id] == expected[id] && _activeIds.contains(id)) {
        updates[id] = results[i];
      }
    }
    _applyBatch(updates);
  }

  Future<void> _loadModules(List<String> ids) async {
    final rangeGen = _rangeGen;
    final from = widget.from;
    final to = widget.to;
    final now = widget.clock?.call() ?? DateTime.now();
    final services = widget.services;
    final active = {for (final m in _modules()) m.id: m};
    final targets = <(String, NexStoredModule)>[];
    final expected = <String, int>{};
    for (final id in ids) {
      final module = active[id];
      if (module == null) continue;
      final gen = (_moduleGen[id] ?? 0) + 1;
      _moduleGen[id] = gen;
      expected[id] = gen;
      targets.add((id, module));
    }

    if (!_reading.containsAll(expected.keys)) {
      setState(() => _reading.addAll(expected.keys));
    }
    final results = await Future.wait([
      for (final (_, module) in targets)
        _safeReadModule(services, module, from, to, now),
    ]);
    if (!mounted || rangeGen != _rangeGen) return;

    final updates = <String, ({List<ModuleDue> dues, bool failed})>{};
    for (var i = 0; i < targets.length; i++) {
      final id = targets[i].$1;
      if (_moduleGen[id] == expected[id] && _activeIds.contains(id)) {
        updates[id] = results[i];
      }
    }
    _applyBatch(updates);
  }

  bool _mutateModuleResult(
    String moduleId,
    ({List<ModuleDue> dues, bool failed}) result,
  ) {
    if (result.failed) {
      final removed = _rawByModule.remove(moduleId) != null;
      final addedFail = _failedModules.add(moduleId);
      return removed || addedFail;
    }
    final clearedFail = _failedModules.remove(moduleId);
    if (result.dues.isEmpty) {
      return _rawByModule.remove(moduleId) != null || clearedFail;
    }
    // Strip sensitive titles defensively at storage boundary too.
    final moduleSensitive = nexSensitivePlanModuleIds.contains(moduleId);
    _rawByModule[moduleId] = [
      for (final due in result.dues)
        if (moduleSensitive || due.private)
          ModuleDue(
            id: due.id,
            recordKind: due.recordKind,
            recordId: due.recordId,
            at: due.at,
            title: '',
            kind: due.kind,
            labelEn: due.labelEn,
            labelFa: due.labelFa,
            done: due.done,
            private: true,
            passes: due.passes,
          )
        else
          due,
    ];
    return true;
  }

  void _applyBatch(Map<String, ({List<ModuleDue> dues, bool failed})> updates) {
    if (updates.isEmpty) return;
    var changed = false;
    final wasLoading = _reading.isNotEmpty;
    for (final entry in updates.entries) {
      if (!_pendingModules.contains(entry.key)) _reading.remove(entry.key);
      if (_mutateModuleResult(entry.key, entry.value)) changed = true;
    }
    if (changed) _projectionRevision++;
    if (changed || (wasLoading && _reading.isEmpty)) setState(() {});
  }

  List<PlanModuleDue> _project(AppLocalizations l10n) {
    final key = (_projectionRevision, l10n.localeName);
    if (_projectedKey == key) return _projected;
    if (_rawByModule.isEmpty) {
      _projectedKey = key;
      return _projected = const <PlanModuleDue>[];
    }
    final persian = l10n.localeName.startsWith('fa');
    final out = <PlanModuleDue>[];
    for (final module in _modules()) {
      final dues = _rawByModule[module.id];
      if (dues == null || dues.isEmpty) continue;
      out.addAll(_projectModuleDues(module, dues, l10n, persian: persian));
    }
    _projectedKey = key;
    return _projected = out;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return widget.builder(
      context,
      _project(l10n),
      _failedModules.isNotEmpty,
      _reading.isNotEmpty,
      () => unawaited(_loadModules(_failedModules.toList())),
    );
  }
}
