part of 'planner_month_sheet.dart';

// A separate switch preserves individual choices while modules are hidden.
const _modulesOff = 'modules:off';

bool _isModuleEvent(PlanAgendaEntry entry) =>
    entry.kind == PlanEntryKind.moduleDue ||
    entry.kind == PlanEntryKind.loanDue;

// Exclusions keep new sources visible by default. Advance alerts belong
// to their originating series, including those in a different month.
String _monthSource(PlanAgendaEntry entry) => switch (entry.kind) {
  PlanEntryKind.moduleDue => entry.moduleDue!.moduleId,
  PlanEntryKind.loanDue => 'lent_borrowed',
  _ => entry.kind.name,
};

PlanMonthDays _visibleMonth(PlanMonthDays loaded, Set<String> hidden) {
  if (hidden.isEmpty) return loaded;
  final hideModules = hidden.contains(_modulesOff);
  final days = <DateTime, List<PlanAgendaEntry>>{};
  for (final day in loaded.entries) {
    final visible = day.value
        .where(
          (e) =>
              !(hideModules && _isModuleEvent(e)) &&
              !hidden.contains(_monthSource(e)),
        )
        .toList();
    if (visible.isNotEmpty) days[day.key] = visible;
  }
  return days;
}

class _MonthFilters extends StatefulWidget {
  const _MonthFilters({
    required this.services,
    required this.hidden,
    required this.onSave,
  });

  final NexServices services;
  final Set<String> hidden;
  final Future<bool> Function(Set<String>) onSave;

  @override
  State<_MonthFilters> createState() => _MonthFiltersState();
}

class _MonthFiltersState extends State<_MonthFilters> {
  late final _hidden = {...widget.hidden};
  bool _saving = false, _failed = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (await widget.onSave(_hidden)) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context);
        }
        return;
      }
    } catch (_) {
      // Keep choices available to retry if the preference store is busy.
    }
    if (mounted) {
      setState(() {
        _failed = true;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final prefs = widget.services.preferences;
    final sources = {
      PlanEntryKind.noteReminder.name: (
        l.planReminders,
        Icons.notifications_none_rounded,
      ),
      PlanEntryKind.recurring.name: (
        l.planRecurringItems,
        Icons.repeat_rounded,
      ),
      PlanEntryKind.scheduledNote.name: (
        l.planScheduledNotes,
        Icons.calendar_today_outlined,
      ),
      PlanEntryKind.archiveReturn.name: (
        l.planArchiveReturn,
        Icons.unarchive_outlined,
      ),
    };
    final modules = [
      for (final m in nexModulesInOrder(nexModulesOn(prefs), prefs))
        if (m is NexStoredModule && !_undated.contains(m.id)) m,
    ];
    final showModules = !_hidden.contains(_modulesOff);
    final all =
        sources.keys.every((id) => !_hidden.contains(id)) &&
        (modules.isEmpty ||
            showModules && modules.every((m) => !_hidden.contains(m.id)));
    final theme = Theme.of(context);
    Widget option(
      String id,
      String label,
      IconData icon, {
      bool compact = false,
    }) {
      final picked = !_hidden.contains(id);
      return NexFilterPill(
        key: ValueKey('month-source-${id == _modulesOff ? "modules" : id}'),
        label: label,
        icon: icon,
        picked: picked,
        compact: compact,
        master: id == _modulesOff,
        onTap: _saving
            ? null
            : () => setState(() {
                if (picked) {
                  _hidden.add(id);
                } else {
                  _hidden.remove(id);
                }
              }),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.planMonthEvents,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  key: const ValueKey('month-sources-save'),
                  onPressed: _saving ? null : _save,
                  child: Text(_failed ? l.retry : l.save),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(NexSpacing.md),
              children: [
                NexFilterPill(
                  key: const ValueKey('month-sources-all'),
                  label: l.all,
                  icon: Icons.select_all_rounded,
                  picked: all,
                  onTap: _saving
                      ? null
                      : () => setState(() {
                          if (all) {
                            _hidden.addAll(sources.keys);
                            _hidden.add(_modulesOff);
                          } else {
                            _hidden.removeAll([
                              ...sources.keys,
                              _modulesOff,
                              for (final m in modules) m.id,
                            ]);
                          }
                        }),
                ),
                for (final entry in sources.entries) ...[
                  const SizedBox(height: NexSpacing.sm),
                  option(entry.key, entry.value.$1, entry.value.$2),
                ],
                if (modules.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.lg),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(NexRadius.lg),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(NexSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          option(
                            _modulesOff,
                            l.modulesTitle,
                            Icons.layers_outlined,
                          ),
                          if (showModules) ...[
                            const SizedBox(height: NexSpacing.sm),
                            Wrap(
                              runSpacing: NexSpacing.xs,
                              spacing: NexSpacing.sm,
                              children: [
                                for (final m in modules)
                                  option(
                                    m.id,
                                    m.title(l),
                                    m.icon,
                                    compact: true,
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Stored utilities that don't publish Plan dates.
  static const _undated = {
    'assets',
    'converter',
    'gold',
    'price_lens',
    'prompt_studio',
    'security_tools',
    'smoke_free',
  };
}
