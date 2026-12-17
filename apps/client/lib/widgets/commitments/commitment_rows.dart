part of '../commitments_sheet.dart';

/// A heading over one run of the list, with how many are in it.
///
/// Overdue takes the danger colour and the others do not: it is the only one
/// of the three that is about something having gone wrong.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.label,
    required this.urgent,
    required this.count,
  });

  final String label;
  final bool urgent;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = urgent
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
            textDirection: nexDirectionOf(label),
          ),
          const SizedBox(width: NexSpacing.sm),
          Text(
            nexDigits(
              '$count',
              persian: Localizations.localeOf(context).languageCode == 'fa',
            ),
            style: theme.textTheme.labelMedium?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Three numbers at the top of the page — what has slipped, what is due
/// today, what is due this week — each of them also the way to see just
/// those.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.view,
    required this.counts,
    required this.persian,
    required this.onView,
  });

  final String view;
  final Map<String, int> counts;
  final bool persian;
  final ValueChanged<String> onView;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Each its own colour, as the shelves in Tools and the Library are: a
    // number read from its colour before its label.
    final hues = {
      'today': NexHue.amber.of(theme.brightness),
      'week': NexHue.sky.of(theme.brightness),
    };
    return Row(
      children: [
        for (final (id, en, fa, icon, urgent) in [
          ('overdue', 'Overdue', 'عقب‌افتاده', Icons.error_outline, true),
          ('today', 'Today', 'امروز', Icons.today_outlined, false),
          ('week', 'Next 7 days', '۷ روز آینده', Icons.date_range, false),
        ]) ...[
          if (id != 'overdue') const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: _Stat(
              key: ValueKey('recurring-stat-$id'),
              icon: icon,
              label: nexLabel(context, en, fa),
              value: nexDigits('${counts[id] ?? 0}', persian: persian),
              selected: view == id,
              color: urgent
                  ? ((counts[id] ?? 0) > 0 ? scheme.error : scheme.outline)
                  : hues[id]!,
              onTap: () => onView(id),
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Color.alphaBlend(
          color.withValues(alpha: selected ? 0.2 : 0.08),
          scheme.surfaceContainerHighest,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexRadius.lg),
          side: context.nexVisualStyle.minimal
              ? BorderSide.none
              : BorderSide(
                  color: selected ? color : Colors.transparent,
                  width: 1.5,
                ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.sm + 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return NexViewportCard(radius: NexRadius.lg, child: card);
  }
}

/// What the paying ones add up to over the next thirty days.
class _Payments extends StatelessWidget {
  const _Payments({required this.totals});

  final Map<String, int> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final card = Container(
      padding: const EdgeInsets.all(NexSpacing.md),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(NexRadius.lg),
      ),
      child: Row(
        children: [
          Icon(Icons.payments_outlined, color: scheme.onPrimaryContainer),
          const SizedBox(width: NexSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nexLabel(
                    context,
                    'Payments in the next 30 days',
                    'پرداخت‌های ۳۰ روز آینده',
                  ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                for (final e in totals.entries)
                  Text(
                    nexRecurringAmount(context, e.value, e.key),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return NexViewportCard(radius: NexRadius.lg, child: card);
  }
}

/// Nothing here yet — said as an invitation rather than as a state, with
/// the one thing to do about it.
class _Empty extends StatelessWidget {
  const _Empty({required this.l10n, required this.onAdd});

  final AppLocalizations l10n;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xl),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(NexSpacing.lg),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_repeat_outlined,
              size: 48,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: NexSpacing.lg),
          // Two lines in the string: what this is, then three examples. The
          // examples are the part that does the work — "recurring item" is
          // a category nobody thinks in, and "the rent" is not.
          Text(
            l10n.commitmentsEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
            textDirection: nexDirectionOf(l10n.commitmentsEmpty),
          ),
          const SizedBox(height: NexSpacing.lg),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: Text(l10n.commitmentAdd),
          ),
        ],
      ),
    );
  }
}

IconData _cadenceIcon(NexCadence cadence) => switch (cadence) {
  NexCadence.hours => Icons.schedule,
  NexCadence.days => Icons.wb_sunny_outlined,
  NexCadence.weeks => Icons.view_week_outlined,
  NexCadence.months => Icons.calendar_month_outlined,
  NexCadence.years => Icons.cake_outlined,
};

class _CommitmentRow extends StatelessWidget {
  const _CommitmentRow({
    required this.commitment,
    required this.now,
    required this.solarCalendar,
    required this.onMet,
    required this.onEdit,
    required this.onActions,
  });

  final NexCommitment commitment;
  final DateTime now;
  final bool solarCalendar;
  final VoidCallback onMet;
  final VoidCallback onEdit;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overdue = commitment.isOverdue(now);
    // Whether this occurrence may be ticked off yet. The page already redraws
    // on its own minute clock, so the button opens by itself when the window
    // does — nobody has to reopen the page for the tick to start working.
    final open = commitment.canComplete(now);
    final accent = overdue
        ? scheme.error
        : commitment.paused
        ? scheme.onSurfaceVariant
        : scheme.primary;
    final attached =
        RecurringAttachments.noteIdsOf(commitment.details).isNotEmpty ||
        RecurringAttachments.vaultCardOf(commitment.details) != null;
    final card = Material(
      key: ValueKey('recurring-card-${commitment.id}'),
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        side: context.nexVisualStyle.minimal
            ? BorderSide.none
            : BorderSide(
                color: overdue
                    ? scheme.error.withValues(alpha: 0.6)
                    : scheme.outlineVariant,
              ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.md,
            vertical: NexSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(NexRadius.md),
                    ),
                    child: Icon(
                      _cadenceIcon(commitment.cadence),
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: NexSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                commitment.title,
                                style: theme.textTheme.titleMedium,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // It carries a receipt, a note or a card.
                            if (attached) ...[
                              const SizedBox(width: NexSpacing.xs),
                              Icon(
                                Icons.attach_file,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          commitment.paused || commitment.timesPerDay != null
                              ? nexCommitmentSubtitle(l10n, commitment, now)
                              : nexCadenceLabel(
                                  l10n,
                                  commitment.cadence,
                                  commitment.every,
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            // Overdue is the one state worth colouring.
                            color: overdue
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        if (!commitment.paused) ...[
                          const SizedBox(height: NexSpacing.sm),
                          Padding(
                            padding: EdgeInsets.zero,
                            child: Wrap(
                              spacing: NexSpacing.md,
                              runSpacing: NexSpacing.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  nexRecurringCountdown(
                                    l10n,
                                    commitment.dueAt,
                                    now,
                                  ),
                                  key: ValueKey(
                                    'recurring-countdown-${commitment.id}',
                                  ),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: accent,
                                  ),
                                ),
                                Text(
                                  nexDueExact(
                                    context,
                                    commitment.dueAt,
                                    solarCalendar: solarCalendar,
                                  ),
                                  key: ValueKey(
                                    'recurring-due-${commitment.id}',
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                if (commitment.amountMinor case final amount?
                                    when amount > 0)
                                  Text(
                                    nexRecurringAmount(
                                      context,
                                      amount,
                                      commitment.currency,
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                if (commitment.details['scheduledDue'] != null)
                                  Text(
                                    l10n.commitmentSnoozed,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                // When the tick opens again. Only while it is
                                // shut: a permanent line saying "you may do
                                // this now" is noise on every other row. A
                                // span rather than a date on purpose — this
                                // shares a wrapping row with the countdown on
                                // a narrow card at large text, and a full
                                // "Today at 18:30" is what used to overflow
                                // it. The tooltip carries the exact time.
                                if (!open && !commitment.paused)
                                  Tooltip(
                                    message: nexDueExact(
                                      context,
                                      commitment.completionOpensAt,
                                      solarCalendar: solarCalendar,
                                    ),
                                    child: Text(
                                      nexLabel(
                                        context,
                                        'Done ${nexRelativeSpan(l10n, commitment.completionOpensAt.difference(now))}',
                                        'انجام تا ${nexRelativeSpan(l10n, commitment.completionOpensAt.difference(now))}',
                                      ),
                                      key: ValueKey(
                                        'recurring-opens-${commitment.id}',
                                      ),
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('recurring-complete-${commitment.id}'),
                    // Worth saying even while shut: the row already says
                    // from when, and this keeps the action recognizable.
                    tooltip: l10n.commitmentMarkOccurrence,
                    // Null disables it: a tick that stays live and then
                    // explains itself in a banner is a worse answer than one
                    // that is visibly not available yet.
                    onPressed: open ? onMet : null,
                    color: accent,
                    icon: const Icon(Icons.check_circle_outline),
                  ),
                  IconButton(
                    key: ValueKey('recurring-more-${commitment.id}'),
                    tooltip: nexLabel(context, 'More actions', 'بیشتر'),
                    onPressed: onActions,
                    icon: const Icon(Icons.more_horiz),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return NexViewportCard(radius: NexRadius.lg, child: card);
  }
}

/// "every month · due in 2 days", or "every 2h · 3 of 7 today".
///
/// Top-level rather than a method, so the row and the editor's preview say the
/// same sentence about the same commitment without one of them drifting.
String nexCommitmentSubtitle(
  AppLocalizations l10n,
  NexCommitment commitment,
  DateTime now,
) {
  final cadence = nexCadenceLabel(l10n, commitment.cadence, commitment.every);
  if (commitment.paused) return '$cadence · ${l10n.commitmentPaused}';
  final tally = commitment.timesPerDay;
  if (tally != null) {
    return '$cadence · ${l10n.commitmentTally(commitment.metOn(now), tally)}';
  }
  final away = commitment.dueAt.difference(now);
  final when = away.isNegative
      ? l10n.commitmentOverdue(nexRelativeSpan(l10n, -away))
      : l10n.commitmentDueIn(nexRelativeSpan(l10n, away));
  return '$cadence · $when';
}

String nexCadenceLabel(AppLocalizations l10n, NexCadence cadence, int every) =>
    switch (cadence) {
      NexCadence.hours => l10n.cadenceHours(every),
      NexCadence.days => l10n.cadenceDays(every),
      NexCadence.weeks => l10n.cadenceWeeks(every),
      NexCadence.months => l10n.cadenceMonths(every),
      NexCadence.years => l10n.cadenceYears(every),
    };

extension _CommitmentList on _RecurringScreenState {
  Future<void> _actions(NexCommitment c) async {
    final choice = await nexShowSheet<String>(
      context: context,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: NexSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (id, en, fa, icon) in [
              ('hour', 'In one hour', 'یک ساعت دیگر', Icons.snooze),
              (
                'tomorrow',
                'Tomorrow, same time',
                'فردا همین ساعت',
                Icons.event,
              ),
              ('custom', 'Choose a time', 'زمان دلخواه', Icons.schedule),
              ('skip', 'Skip this occurrence', 'رد این نوبت', Icons.skip_next),
              ('history', 'Completion history', 'سابقهٔ انجام', Icons.history),
            ])
              ListTile(
                leading: Icon(icon),
                title: Text(nexLabel(ctx, en, fa)),
                onTap: () => Navigator.pop(ctx, id),
              ),
            ListTile(
              leading: Icon(
                Icons.delete_outline,
                color: Theme.of(ctx).colorScheme.error,
              ),
              title: Text(
                AppLocalizations.of(ctx).delete,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'history') {
      await _history(c);
      return;
    }
    if (choice == 'delete') {
      await _delete(c);
      return;
    }
    final now = DateTime.now();
    if (choice == 'skip') {
      await _applyOccurrence(c, c.skipped(now));
      return;
    }
    DateTime? date;
    if (choice == 'hour') date = now.add(const Duration(hours: 1));
    if (choice == 'tomorrow') {
      date = DateTime(
        now.year,
        now.month,
        now.day + 1,
        c.dueAt.hour,
        c.dueAt.minute,
      );
    }
    if (choice == 'custom') {
      final d = await nexPickDate(
        context,
        solar: widget.services.solarCalendar,
        initial: c.dueAt.isAfter(now) ? c.dueAt : now,
        first: now,
        last: DateTime(2100),
      );
      if (!mounted || d == null) return;
      final defaultTime = c.dueAt.isAfter(now)
          ? c.dueAt
          : now.add(const Duration(hours: 1));
      final t = await nexPickTime(
        context,
        initial: TimeOfDay.fromDateTime(defaultTime),
      );
      if (!mounted || t == null) return;
      date = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }
    if (date == null) return;
    if (!date.isAfter(DateTime.now())) {
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).remindPast,
        kind: NexBannerKind.failed,
      );
      return;
    }
    await _applyOccurrence(
      c,
      c.copyWith(
        dueAt: date,
        details: {
          ...c.details,
          'scheduledDue': c.scheduledDue.toIso8601String(),
        },
        updatedAt: now,
      ),
    );
  }

  Future<void> _openInitialPlanEntry() async {
    final id = widget.initialPlanEntryId;
    if (!mounted || id == null || !widget.asPlan) return;
    final now = DateTime.now();
    final day = PlanWidgetSnapshot.day(now);
    final services = widget.services;
    final data = await PlanWidgetSnapshot.load(
      services,
      from: day,
      until: PlanWidgetSnapshot.day(day, 1),
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final prefs = services.preferences;
    if (prefs.appLockEnabled && prefs.appLockClosed) return;
    final entries = buildPlanCalendarEntries(
      data,
      from: day,
      to: day,
      now: now,
    );
    final entry = entries[day]?.where((entry) => entry.id == id).firstOrNull;
    if (entry == null) return;
    switch (entry.kind) {
      case PlanEntryKind.recurring:
        await _edit(entry.commitment!);
      case PlanEntryKind.scheduledNote:
        await _openPlanScheduled(entry.scheduledNote!);
      case PlanEntryKind.noteReminder:
      case PlanEntryKind.archiveReturn:
        await _openPlanNote(entry.note!);
      case PlanEntryKind.dailyNudge:
        await _openPlanNudge();
      case PlanEntryKind.loanDue:
        break; // Loans are never included in the widget snapshot.
    }
  }

  Future<void> _openPlanScheduled(ScheduledNote note) async {
    final changed = await nexShowScheduledNoteSheet(
      context,
      services: widget.services,
      note: note,
    );
    if (changed && mounted) await _load();
  }

  Future<void> _openPlanNote(Note note) async {
    await nexOpenPlanNote(context, services: widget.services, note: note);
    if (mounted) await _load();
  }

  Future<void> _openPlanNudge() => nexShowDailyNudgeSheet(
    context,
    services: widget.services,
    preferences: widget.services.preferences,
  );

  Widget _buildPlanCalendar(List<NexCommitment> shown) => PlanLoanDues(
    services: widget.services,
    builder: (context, dues, open) => RecurringCalendar(
      loanDues: dues,
      onOpenLoanDue: open,
      commitments: shown,
      scheduledNotes: _scheduledNotes,
      loadNotes: widget.services.planNotes,
      notesRevision: _planNotesRevision,
      dailyNudgeEnabled: widget.services.preferences.dailyNudge,
      dailyNudgeMinutes: widget.services.preferences.dailyNudgeMinutes,
      dailyNudgeMemories: widget.services.preferences.dailyNudgeMemories,
      solar: widget.services.solarCalendar,
      onActions: (c) => unawaited(_actions(c)),
      onOpenCommitment: (c) => unawaited(_edit(c)),
      onOpenScheduledNote: (note) => unawaited(_openPlanScheduled(note)),
      onOpenReminderNote: (note) => unawaited(_openPlanNote(note)),
      onOpenArchiveNote: (note) => unawaited(_openPlanNote(note)),
      onOpenDailyNudge: () => unawaited(_openPlanNudge()),
    ),
  );

  List<Widget> _grouped(
    AppLocalizations l10n,
    List<NexCommitment> all,
    DateTime now,
  ) {
    final overdue = [
      for (final c in all)
        if (c.isOverdue(now)) c,
    ];
    final upcoming = [
      for (final c in all)
        if (!c.paused && !c.isOverdue(now)) c,
    ];
    final paused = [
      for (final c in all)
        if (c.paused) c,
    ];
    int byDate(NexCommitment a, NexCommitment b) => a.dueAt.compareTo(b.dueAt);
    overdue.sort(byDate);
    upcoming.sort(byDate);
    paused.sort(byDate);

    Widget row(NexCommitment c) => _CommitmentRow(
      commitment: c,
      now: now,
      solarCalendar: widget.services.solarCalendar,
      onMet: () => unawaited(_markMet(c)),
      onEdit: () => unawaited(_edit(c)),
      onActions: () => unawaited(_actions(c)),
    );

    return [
      for (final (label, group, urgent) in [
        (l10n.commitmentsOverdue, overdue, true),
        (l10n.commitmentsComingUp, upcoming, false),
        (l10n.commitmentsRested, paused, false),
      ])
        if (group.isNotEmpty) ...[
          _GroupLabel(label: label, urgent: urgent, count: group.length),
          for (final c in group) ...[
            row(c),
            const SizedBox(height: NexSpacing.sm),
          ],
          const SizedBox(height: NexSpacing.md),
        ],
    ];
  }
}
