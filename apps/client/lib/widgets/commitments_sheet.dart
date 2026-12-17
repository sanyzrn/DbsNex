import 'feature_label.dart';
import '../platform/plan_widget_snapshot.dart';
import 'plan_calendar_model.dart';
import 'plan_loan_dues.dart';
import 'plan_calendar_sheets.dart';
import 'recurring_attachments.dart';
import 'recurring_calendar.dart';
import 'recurring_options.dart';

import 'dart:convert';
import 'dart:async';

import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'nex_shelf.dart';
import '../l10n/app_localizations.dart';
import '../l10n/relative_span.dart';
import '../platform/capture_failure.dart' show openCaptureSettings;
import '../platform/nex_services.dart';
import '../platform/notification_settings.dart';
import '../platform/reminders.dart';
import '../screens/scheduled_screen.dart';
import 'nex_dialog.dart';
import 'nex_text_field.dart';
import 'nex_banner.dart';
import 'draft_guard.dart';
import 'nex_time_picker.dart';
import 'due_label.dart';
import 'recurring_timing.dart';

part 'commitments/commitment_editor.dart';
part 'commitments/commitment_rows.dart';

enum _PlanAction { addRecurring, recurring, scheduled }

/// The standing obligations: the insurance every year, the rent every month,
/// the tablet every eight hours, the glass of water every two.
///
/// A screen of its own, and that is the point rather than an implementation
/// detail. These deliberately do not appear on the timeline — a tablet three
/// times a day is ninety rows a month in a stream whose whole claim is that
/// it is worth scrolling. They surface where they are actually useful: in the
/// daily brief, each one from its own lead time, and here when somebody wants
/// to see the whole list.
///
class RecurringScreen extends StatefulWidget {
  const RecurringScreen({
    super.key,
    required this.services,
    this.asPlan = false,
    this.initialPlanEntryId,
  });

  final NexServices services;
  final bool asPlan;
  final String? initialPlanEntryId;

  static Future<void> show(
    BuildContext context, {
    required NexServices services,
  }) => Navigator.of(context).push<void>(
    NexPageRoute<void>(builder: (_) => RecurringScreen(services: services)),
  );

  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen>
    with WidgetsBindingObserver {
  List<NexCommitment>? _all;
  List<ScheduledNote> _scheduledNotes = const [];
  int _planNotesRevision = 0;
  late String _view = widget.asPlan ? 'calendar' : 'all';
  bool _working = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.services.preferences.addListener(_onPrefs);
    _startClock();
    unawaited(_load().then((_) => _openInitialPlanEntry()));
  }

  void _onPrefs() {
    if (mounted) setState(() {});
  }

  // One clock for the visible page, never one per card or a database poll.
  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startClock();
      unawaited(_load());
    } else {
      _clock?.cancel();
    }
  }

  @override
  void dispose() {
    widget.services.preferences.removeListener(_onPrefs);
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final services = widget.services;
    await services.releaseDueNotes();
    final (commitments, scheduled) = await (
      services.commitments(),
      services.scheduledNotes(),
    ).wait;
    if (!mounted) return;
    setState(() {
      _all = commitments;
      _scheduledNotes = scheduled;
      _planNotesRevision++;
    });
  }

  Future<void> _edit([NexCommitment? existing]) async {
    final saved = await CommitmentEditor.show(
      context,
      existing: existing,
      services: widget.services,
    );
    if (saved == true) await _load();
  }

  Future<void> _openPlanMenu(BuildContext anchor, AppLocalizations l10n) async {
    final action = await nexShowMenuAbove<_PlanAction>(
      context: anchor,
      items: [
        nexMenuItem(
          value: _PlanAction.addRecurring,
          icon: Icons.add,
          label: l10n.commitmentAdd,
        ),
        nexMenuItem(
          value: _PlanAction.recurring,
          icon: Icons.event_repeat_outlined,
          label: l10n.commitmentsTitle,
        ),
        nexMenuItem(
          value: _PlanAction.scheduled,
          icon: Icons.schedule_send_outlined,
          label: l10n.scheduledTitle,
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _PlanAction.addRecurring:
        await _edit();
        return;
      case _PlanAction.recurring:
        await RecurringScreen.show(context, services: widget.services);
      case _PlanAction.scheduled:
        await Navigator.of(context).push<void>(
          NexPageRoute<void>(
            builder: (_) => ScheduledScreen(services: widget.services),
          ),
        );
    }
    if (mounted) await _load();
  }

  /// Ticks one off, which rolls it forward rather than finishing it.
  ///
  /// The difference between a commitment and a reminder, in one line: a note's
  /// reminder is spent once it has rung, and this one is due again — the
  /// useful thing the app can do at that moment is work out when.
  ///
  /// It goes through the database's own `markCommitmentMet`, which re-reads the
  /// item before moving it. That is what makes a second tap on a stale row — or
  /// a tap landing at the same moment as **Done** in the shade — find the date
  /// already moved rather than complete the following occurrence as well. The
  /// early window is checked here first only so the answer can be a sentence
  /// instead of a silent no-op; the rule itself lives in the model and the
  /// repository.
  Future<void> _markMet(NexCommitment commitment) async {
    if (_working) return;
    final now = DateTime.now();
    if (!commitment.canComplete(now)) {
      _sayNotYet(commitment);
      return;
    }
    _working = true;
    try {
      final saved = await widget.services.markCommitmentMet(
        commitment.id,
        at: now,
      );
      await _load();
      if (!mounted) return;
      if (saved == null) {
        // The row was read before something else completed or edited it. The
        // fresh list is on screen; say why nothing moved.
        _sayNotYet(commitment);
        return;
      }
      nexShowBanner(
        context,
        message: commitment.isEarlyCompletion(now)
            ? nexLabel(
                context,
                'Done ahead of its date',
                'پیش از سررسید انجام شد',
              )
            : nexLabel(context, 'Recurring item updated', 'تعهد به‌روز شد'),
        actionLabel: AppLocalizations.of(context).undo,
        onAction: () => unawaited(_restore(commitment, saved.rev)),
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
        );
      }
    } finally {
      _working = false;
    }
  }

  /// "Not yet — from nine." The window is a rule of the feature, so the page
  /// says when it opens rather than leaving a button that does nothing.
  void _sayNotYet(NexCommitment commitment) {
    if (!mounted) return;
    nexShowBanner(
      context,
      message: nexLabel(
        context,
        'Done opens ${nexDueExact(context, commitment.completionOpensAt, solarCalendar: widget.services.solarCalendar)}',
        'ثبت انجام از ${nexDueExact(context, commitment.completionOpensAt, solarCalendar: widget.services.solarCalendar)} ممکن است',
      ),
    );
  }

  /// Undo for a completion: the item as it was, if nothing else has moved it
  /// since.
  Future<void> _restore(NexCommitment before, int expectedRev) async {
    final latest = (await widget.services.commitments())
        .where((c) => c.id == before.id)
        .firstOrNull;
    if (latest == null || latest.rev != expectedRev) return;
    await widget.services.saveCommitment(
      NexCommitment(
        id: before.id,
        title: before.title,
        cadence: before.cadence,
        every: before.every,
        dueAt: before.dueAt,
        createdAt: before.createdAt,
        updatedAt: DateTime.now(),
        lead: before.lead,
        windowStart: before.windowStart,
        windowEnd: before.windowEnd,
        lastMetAt: before.lastMetAt,
        metToday: before.metToday,
        metTodayOn: before.metTodayOn,
        paused: before.paused,
        notify: before.notify,
        details: before.details,
        rev: latest.rev + 1,
      ),
    );
    await _load();
  }

  Future<void> _delete(NexCommitment commitment) async {
    final l10n = AppLocalizations.of(context);
    final sure = await nexShowDialog<bool>(
      context: context,
      builder: (ctx) => NexAlertDialog(
        title: Text(l10n.commitmentDeleteTitle),
        content: NexDialogBody(child: Text(commitment.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (sure != true) return;
    if (!mounted) return;
    await widget.services.deleteCommitment(commitment.id);
    await _load();
  }

  Future<void> _applyOccurrence(
    NexCommitment before,
    NexCommitment next,
  ) async {
    if (_working) return;
    _working = true;
    try {
      final current = (await widget.services.commitments())
          .where((c) => c.id == before.id)
          .firstOrNull;
      if (current == null || current.rev != before.rev) {
        await _load();
        return;
      }
      final saved = await widget.services.saveCommitment(next);
      await _load();
      if (!mounted) return;
      nexShowBanner(
        context,
        message: nexLabel(context, 'Recurring item updated', 'تعهد به‌روز شد'),
        actionLabel: AppLocalizations.of(context).undo,
        onAction: () async {
          final latest = (await widget.services.commitments())
              .where((c) => c.id == before.id)
              .firstOrNull;
          if (latest == null || latest.rev != saved.rev) return;
          await widget.services.saveCommitment(
            NexCommitment(
              id: before.id,
              title: before.title,
              cadence: before.cadence,
              every: before.every,
              dueAt: before.dueAt,
              createdAt: before.createdAt,
              updatedAt: DateTime.now(),
              lead: before.lead,
              windowStart: before.windowStart,
              windowEnd: before.windowEnd,
              lastMetAt: before.lastMetAt,
              metToday: before.metToday,
              metTodayOn: before.metTodayOn,
              paused: before.paused,
              notify: before.notify,
              details: before.details,
              rev: saved.rev + 1,
            ),
          );
          await _load();
        },
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
        );
      }
    } finally {
      _working = false;
    }
  }

  Future<void> _actions(NexCommitment c) async {
    // The app's own sheet (2.1.6): the handle, the glass and the swipe to
    // close that every other sheet has, and the safe area it supplies.
    final choice = await nexShowSheet<String>(
      context: context,
      builder: (ctx) => Padding(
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
      // Past the occurrence being skipped, not merely past the tap: skipping
      // the day before a weekly item is due must land on the *following*
      // week, or the skip does nothing and the item stays where it was.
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
        initial: now,
        first: now,
        last: DateTime(2100),
      );
      if (!mounted || d == null) return;
      final t = await nexPickTime(
        context,
        initial: TimeOfDay.fromDateTime(now),
      );
      if (!mounted || t == null) return;
      date = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }
    if (date == null || !date.isAfter(now)) return;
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

  Future<void> _history(NexCommitment c) async {
    await nexShowSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.only(top: NexSpacing.xs),
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .65,
          child: ListView(
            padding: const EdgeInsets.all(NexSpacing.lg),
            children: [
              Text(
                nexLabel(
                  ctx,
                  'Completion history · latest 500',
                  'سابقهٔ انجام · ۵۰۰ نوبت آخر',
                ),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              if (c.history.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(NexSpacing.lg),
                  child: Text(
                    nexLabel(ctx, 'No history yet', 'هنوز سابقه‌ای نیست'),
                  ),
                ),
              for (final item in c.history.reversed)
                ListTile(
                  leading: Icon(
                    item['action'] == 'done'
                        ? Icons.check_circle_outline
                        : Icons.skip_next,
                  ),
                  title: Text(
                    nexDisplayDate(
                      DateTime.parse(item['at'] as String),
                      solar: widget.services.solarCalendar,
                      persian: Localizations.localeOf(ctx).languageCode == 'fa',
                      time: true,
                    ),
                  ),
                  // Both times, and whether it was ahead of its date. The
                  // list used to show only when the button was pressed, which
                  // made an early completion and a late one read the same.
                  subtitle: Text(
                    [
                      if (item['early'] == true)
                        nexLabel(ctx, 'done early', 'پیش از سررسید'),
                      if (item['due'] case final String due)
                        nexLabel(
                          ctx,
                          'due ${nexDisplayDate(DateTime.parse(due), solar: widget.services.solarCalendar, persian: Localizations.localeOf(ctx).languageCode == 'fa', time: true)}',
                          'سررسید ${nexDisplayDate(DateTime.parse(due), solar: widget.services.solarCalendar, persian: Localizations.localeOf(ctx).languageCode == 'fa', time: true)}',
                        ),
                      if ((item['note'] as String? ?? '').isNotEmpty)
                        item['note'] as String,
                    ].join(' · '),
                  ),
                  trailing: const Icon(Icons.edit_note),
                  onTap: () async {
                    final controller = TextEditingController(
                      text: item['note'] as String? ?? '',
                    );
                    final note = await nexShowDialog<String>(
                      context: ctx,
                      builder: (dialog) => NexAlertDialog(
                        title: Text(
                          nexLabel(
                            dialog,
                            'Occurrence note',
                            'یادداشت این نوبت',
                          ),
                        ),
                        content: NexTextField(
                          controller: controller,
                          maxLength: 300,
                          minLines: 1,
                          maxLines: 3,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialog),
                            child: Text(AppLocalizations.of(dialog).cancel),
                          ),
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialog, controller.text.trim()),
                            child: Text(AppLocalizations.of(dialog).save),
                          ),
                        ],
                      ),
                    );
                    // Controller is kept until the dialog's exit animation has finished.
                    Future<void>.delayed(
                      const Duration(milliseconds: 350),
                      controller.dispose,
                    );
                    if (note == null || !mounted) return;
                    final latest = (await widget.services.commitments())
                        .where((v) => v.id == c.id)
                        .firstOrNull;
                    if (latest == null) return;
                    await widget.services.saveCommitment(
                      latest.copyWith(
                        details: {
                          ...latest.details,
                          'history': [
                            for (final h in latest.history)
                              if (h['at'] == item['at'] &&
                                  h['due'] == item['due'])
                                {...h, 'note': note}
                              else
                                h,
                          ],
                        },
                        updatedAt: DateTime.now(),
                      ),
                    );
                    await _load();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// What the paying ones add up to over the next thirty days, per
  /// currency.
  Map<String, int> _paymentsAhead(List<NexCommitment> all, DateTime now) {
    final end = DateTime(now.year, now.month, now.day + 30);
    final totals = <String, int>{};
    for (final c in all.where(
      (c) => !c.paused && c.amountMinor != null && c.amountMinor! > 0,
    )) {
      var due = c.dueAt.isBefore(now)
          ? nexAdvance(c, after: now.subtract(const Duration(microseconds: 1)))
          : c.dueAt;
      for (var count = 0; due.isBefore(end) && count < 1000; count++) {
        if (!due.isBefore(now)) {
          totals[c.currency] = (totals[c.currency] ?? 0) + c.amountMinor!;
        }
        due = nexAdvance(
          c.copyWith(dueAt: due, details: {...c.details, 'scheduledDue': null}),
          after: due,
        );
      }
    }
    return totals;
  }

  bool _inView(NexCommitment c, String view, DateTime now) {
    final today = DateUtils.dateOnly(now);
    return switch (view) {
      'today' => !c.paused && DateUtils.isSameDay(c.dueAt, today),
      'overdue' => c.isOverdue(now),
      'week' =>
        !c.paused &&
            !c.dueAt.isBefore(today) &&
            c.dueAt.isBefore(today.add(const Duration(days: 7))),
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final source = _all;
    final now = DateTime.now();
    final calendar = _view == 'calendar';
    final shown = source
        ?.where((c) => calendar || _inView(c, _view, now))
        .toList();
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.asPlan ? l10n.planTitle : l10n.commitmentsTitle),
      ),
      floatingActionButton: widget.asPlan
          ? Builder(
              builder: (anchor) => FloatingActionButton(
                heroTag: null,
                tooltip: l10n.moreActions,
                onPressed: () => unawaited(_openPlanMenu(anchor, l10n)),
                child: const Icon(Icons.more_horiz),
              ),
            )
          : source == null || (source.isEmpty && !calendar)
          ? null
          : FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => unawaited(_edit()),
              icon: const Icon(Icons.add),
              label: Text(l10n.commitmentAdd),
            ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
            sliver: SliverList.list(
              children: [
                if (!widget.asPlan)
                  Text(
                    l10n.commitmentsAbout,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                    textDirection: nexDirectionOf(l10n.commitmentsAbout),
                  ),
                if (!widget.asPlan && source != null && source.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.md),
                  Text(
                    l10n.commitmentsCount(source.length),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  _Summary(
                    view: _view,
                    counts: {
                      for (final view in const ['overdue', 'today', 'week'])
                        view: source.where((c) => _inView(c, view, now)).length,
                    },
                    persian: persian,
                    onView: (view) =>
                        setState(() => _view = _view == view ? 'all' : view),
                  ),
                  if (_paymentsAhead(source, now) case final totals
                      when totals.isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.sm),
                    _Payments(totals: totals),
                  ],
                  const SizedBox(height: NexSpacing.md),
                  _viewPicker(context, calendar),
                  if (!calendar) ...[
                    const SizedBox(height: NexSpacing.sm),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final (id, en, fa) in [
                          ('all', 'All', 'همه'),
                          ('today', 'Today', 'امروز'),
                          ('overdue', 'Overdue', 'عقب‌افتاده'),
                          ('week', 'Next 7 days', '۷ روز آینده'),
                        ])
                          ChoiceChip(
                            label: Text(nexLabel(context, en, fa)),
                            selected: _view == id,
                            onSelected: (_) => setState(() => _view = id),
                          ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: NexSpacing.md),
                NexSegmentSwap(
                  selection: _view,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (shown == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: NexSpacing.xl,
                          ),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (calendar)
                        _buildPlanCalendar(shown)
                      else if (source!.isEmpty)
                        _Empty(l10n: l10n, onAdd: () => unawaited(_edit()))
                      else if (shown.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: NexSpacing.xl,
                          ),
                          child: Text(
                            nexLabel(
                              context,
                              'Nothing in this view.',
                              'در این نما چیزی نیست.',
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        ..._grouped(l10n, shown, now),
                    ],
                  ),
                ),
                // Room for the button floating over the end of the list.
                SizedBox(height: 96 + nexBottomInset(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewPicker(BuildContext context, bool calendar) =>
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.view_agenda_outlined),
            label: Text(nexLabel(context, 'List', 'فهرست')),
          ),
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(nexLabel(context, 'Calendar', 'تقویم')),
          ),
        ],
        selected: {calendar},
        onSelectionChanged: (value) =>
            setState(() => _view = value.first ? 'calendar' : 'all'),
      );
}
