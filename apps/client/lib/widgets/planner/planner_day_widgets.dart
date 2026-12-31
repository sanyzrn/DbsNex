part of 'plan_hub.dart';

extension _PlanHubDay on _PlanHubState {
  Widget _buildDayBody(
    BuildContext context, {
    required AppLocalizations l10n,
    required List<PlanAgendaEntry> selectedAll,
    required List<PlanAgendaEntry> selectedFiltered,
    required bool loading,
    required bool incomplete,
    required PlanConflicts conflicts,
  }) {
    final allDayEntries = [
      for (final e in selectedFiltered)
        if (isPlanAllDay(e)) e,
    ];
    final timedEntries = [
      for (final e in selectedFiltered)
        if (!isPlanAllDay(e)) e,
    ];
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(timedEntries);
    final allDayPart = planPartitionPrivacy(allDayEntries);
    final allDayTotal =
        allDayPart.publicEntries.length + allDayPart.privateGroups.length;
    final showAllDay = _allDayTouched ? _allDayExpanded : allDayTotal <= 3;

    final allDayTray = allDayTotal == 0
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.sm),
            child: _allDaySection(
              context,
              l10n: l10n,
              publicEntries: allDayPart.publicEntries,
              privateGroups: allDayPart.privateGroups,
              expanded: showAllDay,
            ),
          );

    if (timedEntries.isEmpty) {
      if (allDayTotal > 0) return allDayTray;
      if (loading || incomplete || selectedAll.any((e) => !e.isOptional)) {
        return Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Text(
            loading
                ? l10n.planMonthLoading
                : incomplete
                ? l10n.planMonthIncomplete
                : l10n.plannerFilteredEmpty,
            textAlign: TextAlign.center,
          ),
        );
      }
      return SizedBox(
        width: double.infinity,
        child: _emptyState(context, l10n),
      );
    }

    if (_timelineMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          allDayTray,
          PlannerTimelineView(
            day: _selected,
            now: _now,
            entries: timedEntries,
            conflictIds: conflicts.entryIds,
            onOpenEntry: (e) => unawaited(_openEntry(e)),
            onOpenPrivateGroup: (g) => unawaited(_openPrivateGroup(g)),
            onToggleDone: (e) => unawaited(_toggleDone(e)),
            onMoveEntry: (e) => unawaited(_moveEntryFlow(e, selectedAll)),
            onAddAtSlot: (slot) => unawaited(_openQuickAdd(presetTime: slot)),
          ),
        ],
      );
    }

    Widget group(String label, List<PlanAgendaEntry> list) {
      if (list.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: NexSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.xs,
                bottom: NexSpacing.xs,
              ),
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final e in list)
              Padding(
                padding: const EdgeInsets.only(bottom: NexSpacing.xs + 2),
                child: _flowRow(
                  context,
                  l10n: l10n,
                  entry: e,
                  hasConflict: conflicts.entryIds.contains(e.id) && !e.isDone,
                  dayEntries: selectedAll,
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        allDayTray,
        for (final g in privateGroups)
          Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.xs + 2),
            child: _privateRow(context, l10n, g, showTime: true),
          ),
        group(l10n.plannerMorning, [
          for (final e in publicEntries)
            if (e.at.hour < 12) e,
        ]),
        group(l10n.plannerAfternoon, [
          for (final e in publicEntries)
            if (e.at.hour >= 12 && e.at.hour < 17) e,
        ]),
        group(l10n.plannerEvening, [
          for (final e in publicEntries)
            if (e.at.hour >= 17) e,
        ]),
      ],
    );
  }

  Widget _allDaySection(
    BuildContext context, {
    required AppLocalizations l10n,
    required List<PlanAgendaEntry> publicEntries,
    required List<PlanPrivateGroup> privateGroups,
    required bool expanded,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = publicEntries.length + privateGroups.length;
    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('plan-allday-toggle'),
            borderRadius: BorderRadius.circular(NexRadius.lg),
            onTap: () => _setHubState(() {
              _allDayTouched = true;
              _allDayExpanded = !expanded;
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Icon(Icons.widgets_outlined, size: 16, color: scheme.primary),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      l10n.plannerAllDayModules,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    nexDigits(
                      '$total',
                      persian: l10n.localeName.startsWith('fa'),
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          NexAnimatedSize(
            duration: NexMotion.standard,
            reverseDuration: NexMotion.exit,
            child: !expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.sm,
                      0,
                      NexSpacing.sm,
                      NexSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final g in privateGroups)
                          Padding(
                            padding: const EdgeInsets.only(top: NexSpacing.xs),
                            child: _privateRow(
                              context,
                              l10n,
                              g,
                              showTime: false,
                            ),
                          ),
                        for (final e in publicEntries)
                          Padding(
                            padding: const EdgeInsets.only(top: NexSpacing.xs),
                            child: _flowRow(
                              context,
                              l10n: l10n,
                              entry: e,
                              hasConflict: false,
                              dayEntries: const [],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _flowRow(
    BuildContext context, {
    required AppLocalizations l10n,
    required PlanAgendaEntry entry,
    required bool hasConflict,
    required List<PlanAgendaEntry> dayEntries,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = hasConflict
        ? NexHue.amber.on(context)
        : nexPlanEntryColor(context, entry);
    final title = nexPlanEntryTitle(l10n, entry);
    final sourceLabel = nexPlanEntrySourceLabel(context, entry);
    final canComplete =
        !entry.isDone &&
        !entry.isAdvanceAlert &&
        ((entry.kind == PlanEntryKind.recurring &&
                entry.isNextOccurrence &&
                entry.commitment != null) ||
            (entry.kind == PlanEntryKind.noteReminder && entry.note != null));
    final canMove = canMoveEntryIndividually(entry);

    return NexSurface(
      key: ValueKey('plan-entry-${entry.id}'),
      color: hasConflict
          ? accent.withValues(alpha: 0.1)
          : scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: () => unawaited(_openEntry(entry)),
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.sm),
          child: Row(
            children: [
              if (canComplete)
                Semantics(
                  button: true,
                  label: l10n.plannerActionDone,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                    onTap: () => unawaited(_toggleDone(entry)),
                    child: Padding(
                      padding: const EdgeInsets.all(NexSpacing.xs + 2),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accent, width: 1.8),
                        ),
                      ),
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(NexSpacing.xs + 2),
                  child: Icon(
                    entry.isDone
                        ? Icons.check_circle
                        : nexPlanEntryIcon(entry, context),
                    size: 20,
                    color: entry.isDone ? scheme.onSurfaceVariant : accent,
                  ),
                ),
              const SizedBox(width: NexSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textDirection: nexDirectionOf(title),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: entry.isDone
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                        decoration: entry.isDone
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.xs + 2),
                        Flexible(
                          child: Text(
                            entry.isAdvanceAlert
                                ? '$sourceLabel · ${l10n.planAdvanceAlert}'
                                : entry.isSnoozed
                                ? '$sourceLabel · ${l10n.commitmentSnoozed}'
                                : sourceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (!entry.isDateOnly)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: NexSpacing.sm,
                  ),
                  child: Text(
                    nexDueClock(context, entry.at),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: hasConflict ? accent : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (canMove)
                IconButton(
                  tooltip: l10n.planMoveOrSnooze,
                  icon: const Icon(Icons.more_time, size: 20),
                  onPressed: () => unawaited(_moveEntryFlow(entry, dayEntries)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _privateRow(
    BuildContext context,
    AppLocalizations l10n,
    PlanPrivateGroup group, {
    required bool showTime,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nexModuleAccent(context, group.moduleId);
    return NexSurface(
      key: ValueKey('plan-private-${group.moduleId}'),
      color: scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(NexRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: () => unawaited(_openPrivateGroup(group)),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.sm + 2,
            vertical: NexSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: accent),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.moduleTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      l10n.plannerPrivateCount(group.count),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (showTime && !group.isDateOnly)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
                  child: Text(
                    nexDueClock(context, group.earliestAt),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              Icon(Icons.navigate_next, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tomorrowPeek(
    BuildContext context,
    AppLocalizations l10n,
    List<PlanAgendaEntry> tomorrowEntries,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final load = planDayLoad(tomorrowEntries);
    final (:publicEntries, :privateGroups) = planPartitionPrivacy(
      tomorrowEntries,
    );
    final countLabel = l10n.planAgendaCount(tomorrowEntries.length);

    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('plan-tomorrow-toggle'),
            borderRadius: BorderRadius.circular(NexRadius.lg),
            onTap: () => _setHubState(() => _tomorrowOpen = !_tomorrowOpen),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm + 2,
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: load.level == PlanLoadLevel.busy
                          ? NexHue.amber.on(context)
                          : load.level == PlanLoadLevel.free
                          ? scheme.outlineVariant
                          : scheme.primary,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      DateUtils.isSameDay(_selected, _today)
                          ? l10n.plannerTomorrowPeek
                          : l10n.plannerNextDay,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    nexDigits(
                      countLabel,
                      persian: l10n.localeName.startsWith('fa'),
                    ),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Icon(
                    _tomorrowOpen ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          NexAnimatedSize(
            duration: NexMotion.standard,
            reverseDuration: NexMotion.exit,
            child: !_tomorrowOpen
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.md,
                      0,
                      NexSpacing.md,
                      NexSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final g in privateGroups.take(2))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: NexSpacing.xs,
                            ),
                            child: Text(
                              '${g.moduleTitle} · '
                              '${l10n.plannerPrivateCount(g.count)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        for (final e in publicEntries.take(3))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: NexSpacing.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    nexPlanEntryTitle(l10n, e),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: nexDirectionOf(
                                      nexPlanEntryTitle(l10n, e),
                                    ),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                if (!e.isDateOnly)
                                  Text(
                                    nexDueClock(context, e.at),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexSurface(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      padding: const EdgeInsets.all(NexSpacing.lg),
      child: Column(
        children: [
          Icon(
            Icons.wb_sunny_outlined,
            size: 28,
            color: NexHue.amber.on(context),
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(
            l10n.plannerQuietDay,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            l10n.plannerQuietDayHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
