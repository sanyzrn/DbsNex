part of 'plan_hub.dart';

extension _PlanHubCards on _PlanHubState {
  String _monthChipTitle(BuildContext context, DateTime day, bool persian) {
    if (_solar) {
      final p = nexPersianDate(day);
      return '${nexCalendarMonthName(p.month, solar: true, persian: persian)} '
          '${nexDigits('${p.year}', persian: persian)}';
    }
    return nexDigits(
      MaterialLocalizations.of(context).formatMonthYear(day),
      persian: persian,
    );
  }

  Widget _calendarDock(
    BuildContext context, {
    required AppLocalizations l10n,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
    required bool persian,
    required String monthTitle,
    required String? monthSubtitle,
    required VoidCallback onOpenMonth,
    required VoidCallback onAdd,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 360;
    final scale = MediaQuery.textScalerOf(context);
    final controlHeight = math.max(
      nexMinTapTarget,
      scale.scale(theme.textTheme.labelMedium?.fontSize ?? 12) * 1.4 +
          (monthSubtitle == null
              ? 0
              : scale.scale(theme.textTheme.labelSmall?.fontSize ?? 11) * 1.4) +
          NexSpacing.sm,
    );
    // A real scaffold bottom bar reserves its height in the agenda viewport.
    // It never overlays the last row, even with gesture/three-button insets.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.xs,
          NexSpacing.md,
          NexSpacing.sm,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: NexSurface(
              key: const ValueKey('plan-calendar-dock'),
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(NexRadius.xl),
              padding: const EdgeInsets.all(NexSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _weekRibbon(context, byDay, persian),
                  Divider(height: NexSpacing.lg, color: scheme.outlineVariant),
                  SizedBox(
                    height: controlHeight,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _monthButton(
                            context,
                            l10n: l10n,
                            title: monthTitle,
                            subtitle: monthSubtitle,
                            compact: compact,
                            scheme: scheme,
                            theme: theme,
                            onTap: onOpenMonth,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        Expanded(
                          flex: 2,
                          child: Tooltip(
                            message: l10n.plannerJumpToToday,
                            child: TextButton(
                              key: const ValueKey('plan-jump-today'),
                              style: TextButton.styleFrom(
                                backgroundColor: scheme.primaryContainer,
                                foregroundColor: scheme.onPrimaryContainer,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: NexSpacing.xs,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NexRadius.lg,
                                  ),
                                ),
                              ),
                              onPressed: _jumpToday,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!compact) ...[
                                    const Icon(Icons.today_outlined, size: 18),
                                    const SizedBox(width: NexSpacing.xs),
                                  ],
                                  Flexible(
                                    child: Text(
                                      l10n.plannerJumpToToday,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        SizedBox(
                          width: nexMinTapTarget,
                          child: Tooltip(
                            message: l10n.plannerQuickAddTitle,
                            child: FilledButton(
                              key: const ValueKey('plan-quick-add-fab'),
                              style: FilledButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: EdgeInsets.zero,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NexRadius.lg,
                                  ),
                                ),
                              ),
                              onPressed: onAdd,
                              child: const Icon(Icons.add),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _monthButton(
    BuildContext context, {
    required AppLocalizations l10n,
    required String title,
    required String? subtitle,
    required bool compact,
    required ColorScheme scheme,
    required ThemeData theme,
    required VoidCallback onTap,
  }) => Tooltip(
    message: l10n.plannerExpandCalendar,
    child: Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: InkWell(
        key: const ValueKey('plan-month-button'),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
          child: Row(
            children: [
              if (!compact) ...[
                Icon(
                  Icons.calendar_month_outlined,
                  size: 18,
                  color: scheme.primary,
                ),
                const SizedBox(width: NexSpacing.xs),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.0,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.expand_more, size: 18, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _weekRibbon(
    BuildContext context,
    Map<DateTime, List<PlanAgendaEntry>> byDay,
    bool persian,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final start = _ribbonStart;
    final labels = MaterialLocalizations.of(context).narrowWeekdays;

    return _PlanWeekRibbon(
      start: start,
      selected: _selected,
      onStep: _stepDay,
      cells: [
        // Prebuild one neighbouring date on either side. The clipped strip
        // slides by exactly one cell, so these dates enter naturally.
        for (var i = -1; i <= 7; i++)
          () {
            final day = _offsetDay(start, i);
            final cell = _ribbonCell(
              context,
              day: day,
              weekday: labels[day.weekday % 7],
              entries: byDay[day] ?? const [],
              persian: persian,
              scheme: scheme,
              theme: theme,
            );
            return Expanded(
              key: ValueKey(day),
              child: i < 0 || i > 6
                  ? ExcludeSemantics(child: IgnorePointer(child: cell))
                  : cell,
            );
          }(),
      ],
    );
  }

  Widget _ribbonCell(
    BuildContext context, {
    required DateTime day,
    required String weekday,
    required List<PlanAgendaEntry> entries,
    required bool persian,
    required ColorScheme scheme,
    required ThemeData theme,
  }) {
    final isSelected = DateUtils.isSameDay(day, _selected);
    final isToday = DateUtils.isSameDay(day, _today);
    final load = planDayLoad(entries);
    final hasConflict = planDetectConflicts(entries, day: day).isNotEmpty;
    final num = _solar ? nexPersianDate(day).day : day.day;
    final bg = isSelected
        ? scheme.primary
        : isToday
        ? scheme.primaryContainer
        : Colors.transparent;
    final fg = isSelected
        ? scheme.onPrimary
        : isToday
        ? scheme.onPrimaryContainer
        : scheme.onSurface;
    final barColor = isSelected
        ? scheme.onPrimary
        : hasConflict || load.level == PlanLoadLevel.busy
        ? NexHue.amber.on(context)
        : load.level == PlanLoadLevel.light
        ? NexHue.teal.on(context)
        : scheme.primary;

    return Semantics(
      key: ValueKey('plan-ribbon-day-${day.toIso8601String()}'),
      button: true,
      excludeSemantics: true,
      selected: isSelected,
      label:
          '${nexDigits('$num', persian: persian)}, '
          '${nexDigits('${load.totalCount}', persian: persian)}',
      onTap: () => _selectDay(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => _selectDay(day),
        child: Container(
          constraints: const BoxConstraints(minHeight: nexMinTapTarget),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs + 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                weekday,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg.withValues(alpha: isSelected ? 0.85 : 0.65),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                nexDigits('$num', persian: persian),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: fg,
                  fontWeight: isSelected || isToday ? FontWeight.w700 : null,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: 22,
                height: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? scheme.onPrimary.withValues(alpha: 0.28)
                        : scheme.outlineVariant.withValues(
                            alpha: load.totalCount > 0 ? 0.35 : 0,
                          ),
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                  child: load.totalCount == 0
                      ? null
                      : FractionallySizedBox(
                          alignment: AlignmentDirectional.centerStart,
                          widthFactor: load.barRatio,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static final _weekdayFormats = <String, DateFormat>{};

  Widget _compactPulseRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanDayLoad load,
    required bool complete,
    required List<PlanAgendaEntry> selectedAll,
    required bool persian,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context).languageCode;
    final weekday = (_weekdayFormats[locale] ??= DateFormat.EEEE(
      locale,
    )).format(_selected);
    final persianSelected = _solar ? nexPersianDate(_selected) : null;
    final primaryNum = persianSelected?.day ?? _selected.day;
    final primaryMonth = persianSelected != null
        ? nexCalendarMonthName(
            persianSelected.month,
            solar: true,
            persian: persian,
          )
        : nexCalendarMonthName(_selected.month, solar: false, persian: persian);
    final secondary = _showSecondary
        ? planSecondaryDateLabel(
            _selected,
            primarySolar: _solar,
            persian: persian,
          )
        : null;
    final loadText = switch (load.level) {
      PlanLoadLevel.free => l10n.plannerLoadFree,
      PlanLoadLevel.light => l10n.plannerLoadLight,
      PlanLoadLevel.balanced => l10n.plannerLoadBalanced,
      PlanLoadLevel.busy => l10n.plannerLoadHeavy,
    };
    final loadColor = switch (load.level) {
      PlanLoadLevel.free || PlanLoadLevel.light => NexHue.teal.on(context),
      PlanLoadLevel.balanced => scheme.primary,
      PlanLoadLevel.busy => NexHue.amber.on(context),
    };
    final nextUp = planNextUp(selectedAll, _now, selectedDay: _selected);

    final lensSwitch = NexAdaptiveSegments<bool>(
      key: const ValueKey('plan-lens-toggle'),
      segments: [
        ButtonSegment(value: false, label: Text(l10n.plannerViewFlow)),
        ButtonSegment(value: true, label: Text(l10n.plannerViewTimeline)),
      ],
      selected: {_timelineMode},
      onSelectionChanged: (next) =>
          _setHubState(() => _timelineMode = next.first),
    );

    final dateHeadline =
        '$weekday${persian ? '، ' : ', '}'
        '${nexDigits('$primaryNum', persian: persian)} $primaryMonth';

    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      padding: const EdgeInsets.all(NexSpacing.sm + 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                label: l10n.plannerProgressLabel(
                  load.doneCount,
                  load.totalCount,
                ),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: load.totalCount == 0 ? 0 : load.progress,
                        strokeWidth: 3,
                        backgroundColor: scheme.outlineVariant.withValues(
                          alpha: 0.4,
                        ),
                        color: loadColor,
                      ),
                      Text(
                        nexDigits(
                          load.totalCount == 0
                              ? '0'
                              : '${load.doneCount}/${load.totalCount}',
                          persian: persian,
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: NexSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            dateHeadline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (complete &&
                            (load.totalCount > 0 ||
                                !selectedAll.any((e) => !e.isOptional))) ...[
                          const SizedBox(width: NexSpacing.xs + 2),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.xs + 2,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: loadColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                            child: Text(
                              loadText,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: loadColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (secondary != null)
                      Text(
                        secondary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          nextUp == null
              ? Text(
                  l10n.plannerNoTimedItems,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              : InkWell(
                  borderRadius: BorderRadius.circular(NexRadius.sm),
                  onTap: () => unawaited(_openEntry(nextUp)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: NexSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.xs + 2),
                        Expanded(
                          child: Text(
                            '${l10n.plannerNextUp}: '
                            '${nexDueClock(context, nextUp.at)} · '
                            '${nexPlanEntryTitle(l10n, nextUp)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: nexDirectionOf(
                              nexPlanEntryTitle(l10n, nextUp),
                            ),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          const SizedBox(height: NexSpacing.sm),
          lensSwitch,
        ],
      ),
    );
  }

  Widget _alertStrip(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanOverdueBuckets overdue,
    required PlanConflicts conflicts,
    required bool moduleErrors,
    required VoidCallback retryModules,
    required Map<DateTime, List<PlanAgendaEntry>> byDay,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final amber = NexHue.amber.on(context);
    return Wrap(
      spacing: NexSpacing.sm,
      runSpacing: NexSpacing.xs,
      children: [
        if (overdue.totalCount > 0)
          ActionChip(
            key: const ValueKey('plan-overdue-pill'),
            avatar: Icon(Icons.history_outlined, size: 16, color: scheme.error),
            backgroundColor: scheme.errorContainer,
            label: Text(
              l10n.plannerOverdueCount(overdue.totalCount),
              style: TextStyle(color: scheme.onErrorContainer),
            ),
            onPressed: () => unawaited(
              nexShowPlannerOverdueSheet(
                context,
                buckets: overdue,
                today: _today,
                solar: _solar,
                onBulkMoveConfirmed: (entries, {required toTomorrow}) =>
                    _bulkMoveOverdue(
                      entries,
                      toTomorrow: toTomorrow,
                      byDay: byDay,
                    ),
                onOpenEntry: _openEntry,
                onOpenPrivateGroup: _openPrivateGroup,
              ),
            ),
          ),
        if (conflicts.isNotEmpty)
          ActionChip(
            key: const ValueKey('plan-conflict-pill'),
            avatar: Icon(Icons.warning_amber_rounded, size: 16, color: amber),
            backgroundColor: amber.withValues(alpha: 0.14),
            label: Text(
              l10n.plannerConflictCount(conflicts.pairs.length),
              style: TextStyle(color: amber),
            ),
            onPressed: () => unawaited(
              nexShowPlannerConflictSheet(
                context,
                conflicts: conflicts,
                solar: _solar,
                onMoveConfirmed: _moveSingleAndReport,
                onOpenEntry: _openEntry,
              ),
            ),
          ),
        if (_notesFailed)
          ActionChip(
            avatar: Icon(Icons.refresh, size: 16, color: scheme.onSurface),
            label: Text(l10n.planNotesRetry),
            onPressed: () => unawaited(_reloadCore()),
          ),
        if (moduleErrors)
          ActionChip(
            avatar: Icon(Icons.refresh, size: 16, color: scheme.onSurface),
            label: Text(l10n.plannerModulesRetry),
            onPressed: retryModules,
          ),
      ],
    );
  }

  Widget _filterRow(
    BuildContext context,
    AppLocalizations l10n,
    List<PlanAgendaEntry> selectedAll,
    String? activeFilter,
  ) {
    final keys = <String>[];
    final seen = <String>{};
    for (final e in selectedAll) {
      if (e.isOptional) continue;
      final k = _entryFilterKey(e);
      if (seen.add(k)) keys.add(k);
    }
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            key: const ValueKey('plan-filter-all'),
            label: Text(l10n.all),
            selected: activeFilter == null,
            onSelected: (_) => _setHubState(() => _filterKey = null),
          ),
          for (final key in keys) ...[
            const SizedBox(width: NexSpacing.xs + 2),
            () {
              final sample = selectedAll.firstWhere(
                (e) => !e.isOptional && _entryFilterKey(e) == key,
              );
              final label = nexPlanEntrySourceLabel(context, sample);
              final color = sample.moduleDue != null
                  ? nexModuleAccent(context, sample.moduleDue!.moduleId)
                  : nexPlanKindStyle(context, sample.kind).color;
              final selected = activeFilter == key;
              return ChoiceChip(
                key: ValueKey('plan-filter-$key'),
                avatar: Icon(
                  nexPlanEntryIcon(sample, context),
                  size: 15,
                  color: selected ? scheme.onPrimaryContainer : color,
                ),
                label: Text(label),
                selected: selected,
                onSelected: (_) =>
                    _setHubState(() => _filterKey = selected ? null : key),
              );
            }(),
          ],
        ],
      ),
    );
  }
}
