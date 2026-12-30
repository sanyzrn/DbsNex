part of 'planner_month_sheet.dart';

// Exclusions keep new sources visible by default. Advance alerts belong
// to their originating series, including those in a different month.
String _monthSource(PlanAgendaEntry entry) => switch (entry.kind) {
  PlanEntryKind.moduleDue => entry.moduleDue!.moduleId,
  PlanEntryKind.loanDue => 'lent_borrowed',
  _ => entry.kind.name,
};

PlanMonthDays _visibleMonth(PlanMonthDays loaded, Set<String> hidden) {
  if (hidden.isEmpty) return loaded;
  final days = <DateTime, List<PlanAgendaEntry>>{};
  for (final day in loaded.entries) {
    final visible = day.value
        .where((e) => !hidden.contains(_monthSource(e)))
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
    final sources = <String, String>{
      PlanEntryKind.noteReminder.name: l.planReminders,
      PlanEntryKind.recurring.name: l.planRecurringItems,
      PlanEntryKind.scheduledNote.name: l.planScheduledNotes,
      PlanEntryKind.archiveReturn.name: l.planArchiveReturn,
      for (final m in nexModulesInOrder(nexModulesOn(prefs), prefs))
        if (m is NexStoredModule && !_undated.contains(m.id)) m.id: m.title(l),
    };
    final off = sources.keys.where(_hidden.contains).length;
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
              padding: const EdgeInsets.only(bottom: NexSpacing.sm),
              children: [
                CheckboxListTile(
                  key: const ValueKey('month-sources-all'),
                  title: Text(l.all),
                  tristate: true,
                  value: off == 0
                      ? true
                      : off == sources.length
                      ? false
                      : null,
                  onChanged: _saving
                      ? null
                      : (_) => setState(() {
                          if (off == 0) {
                            _hidden.addAll(sources.keys);
                          } else {
                            _hidden.removeAll(sources.keys);
                          }
                        }),
                ),
                for (final source in sources.entries)
                  CheckboxListTile(
                    key: ValueKey('month-source-${source.key}'),
                    title: Text(source.value),
                    value: !_hidden.contains(source.key),
                    onChanged: _saving
                        ? null
                        : (show) => setState(() {
                            if (show == true) {
                              _hidden.remove(source.key);
                            } else {
                              _hidden.add(source.key);
                            }
                          }),
                  ),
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
