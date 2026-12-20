import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_calendar.dart';
import 'habit_log.dart';
import 'habit_visuals.dart';
import 'habit_edit_sheet.dart';
import 'habit_math.dart';
import 'habit_model.dart';
import 'habit_notes.dart';
import 'habit_notes_sheet.dart';
import 'habit_pause.dart';
import 'habit_reminder.dart';
import 'habit_stats.dart';
import 'module.dart';
import 'store_state.dart';
import 'record_bundle.dart';
import 'week_settings.dart';

/// One habit's whole story: its streak (and any forgiven interval, said out
/// loud), the last two weeks as a quiet row of marks, and every recent
/// check-in. Editing, archiving and deleting live here too.
class HabitDetailScreen extends StatefulWidget {
  const HabitDetailScreen({
    super.key,
    required this.store,
    required this.habitId,
    this.startLogAmount = false,
  });

  final NexModuleStore store;
  final String habitId;
  final bool startLogAmount;

  @override
  State<HabitDetailScreen> createState() => _HabitDetailScreenState();
}

class _HabitDetailScreenState extends State<HabitDetailScreen>
    with WidgetsBindingObserver, StoreState<HabitDetailScreen> {
  Habit? _habit;
  List<HabitCheck> _checks = const [];
  Map<String, String> _paperMarks = const {};
  Map<String, HabitDayNote> _notes = const {};
  StreamSubscription<void>? _changes;
  int _loadToken = 0;
  int _firstDay = DateTime.saturday;
  bool _writing = false;
  bool _initialProgressShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _load() => readRecords(_read);

  Future<void> _read() async {
    await RecordBundle.recover(widget.store);
    final token = ++_loadToken;
    final body = await widget.store.get('habit', widget.habitId);
    final checks = await widget.store.list('check');
    final settings = await widget.store.get('settings', 'week');
    final paperMarks = await widget.store.list('paperDay');
    final noteRecords = await widget.store.list(habitDayNoteKind);
    if (!mounted || token != _loadToken) return;
    if (body == null) {
      if (_writing) return;
      // The habit was deleted while this page was open — most likely by
      // this page. There is nothing left to show, so go back.
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _habit = Habit.fromBody(widget.habitId, body);
      _firstDay = readFirstDay(settings);
      _paperMarks = {
        for (final mark in paperMarks)
          if (mark.body['habit'] == widget.habitId &&
              mark.body['day'] is String &&
              const {'Missed', 'Off'}.contains(mark.body['mark']))
            mark.body['day'] as String: mark.body['mark'] as String,
      };
      _checks =
          checks
              .map(HabitCheck.fromRecord)
              .where((c) => c.habitId == widget.habitId)
              .toList()
            ..sort(newestCheckFirst);
      _notes = habitDayNotesOf(widget.habitId, [
        for (final record in noteRecords) HabitDayNote.fromRecord(record),
      ]);
    });
    if (widget.startLogAmount &&
        !_initialProgressShown &&
        _habit!.counted &&
        !_habit!.archived) {
      _initialProgressShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_toggleToday());
      });
    }
  }

  /// Today's check-in, from this page exactly as from Today — including the
  /// Undo snackbar when a check-in is taken back.
  Future<void> _toggleToday() => _toggleDay(dateKeyOf(DateTime.now()));

  /// A day's check-in: made if there is none, taken back (with Undo) if
  /// there is. The calendar uses it for any day up to today.
  Future<void> _toggleDay(String day, {bool addOne = false}) async {
    final habit = _habit;
    if (_writing || habit == null) return;
    setState(() => _writing = true);
    final messenger = NexBannerHost.of(context);
    final l10n = AppLocalizations.of(context);
    final errorMessage = habitsStrings(context, 'saveError');
    final removed = habitsStrings(context, 'checkinDeleted');
    final kept = habitsStrings(context, 'checkinKept');
    final log = HabitLog(widget.store, l10n);
    try {
      Map<String, Object?>? existing;
      String message;
      if (habit.counted) {
        final body = await widget.store.get(
          'check',
          HabitCheck.idFor(habit.id, day),
        );
        final amount = body == null
            ? 0
            : (body['amount'] is int ? body['amount'] as int : habit.goal);
        if (!mounted) return;
        final value = addOne
            ? amount + 1
            : await showHabitAmountSheet(
                context,
                habit: habit,
                current: amount,
              );
        if (value == null || value == amount || !mounted) return;
        final feedback = value == 0
            ? removed
            : habitAmountMessage(context, habit, value);
        existing = await log.setAmount(habit, day, value);
        message = feedback;
      } else {
        existing = await log.toggle(habit, day);
        message = existing == null ? kept : removed;
      }
      if (mounted) {
        nexHideBanner();
        messenger?.show(
          message: message,
          actionLabel: l10n.undo,
          onAction: () => unawaited(
            log.restore(habit, day, existing).catchError((Object _) {
              messenger.show(kind: NexBannerKind.failed, message: errorMessage);
            }),
          ),
        );
      }
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _markPaperDay(String day) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      final mark = await nexShowSheet<String>(
        context: context,
        builder: (sheet) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsetsDirectional.all(NexSpacing.md),
          children: [
            for (final option in ['Missed', 'Off', 'Blank'])
              ListTile(
                key: ValueKey('habit-paper-$option'),
                title: Text(habitsStrings(sheet, 'paper$option')),
                onTap: () => Navigator.of(sheet).pop(option),
              ),
          ],
        ),
      );
      if (mark == null) return;
      final id = HabitCheck.idFor(widget.habitId, day);
      if (mark == 'Blank') {
        await widget.store.delete('paperDay', id);
      } else {
        final prior = await widget.store.get('paperDay', id);
        await widget.store.put('paperDay', id, {
          ...?prior,
          'habit': widget.habitId,
          'day': day,
          'mark': mark,
        });
      }
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _preserveReminder(Habit habit) async {
    final reminder = await habitReadReminder(widget.store, habit.id);
    if (reminder.on &&
        await widget.store.get(habitRemindKind, habit.id) == null) {
      await widget.store.put(habitRemindKind, habit.id, {
        'v': 1,
        'on': true,
        'minutes': reminder.minutes,
      });
    }
  }

  Future<void> _clearReminder(String id) async {
    try {
      await habitClearReminderKeys(widget.store, id);
    } catch (_) {
      // Rings once at most: the restore on launch drops it for a missing
      // or archived habit.
    }
  }

  Future<void> _openNote(String day) async {
    final habit = _habit;
    if (habit == null) return;
    await showHabitDayNoteSheet(
      context,
      store: widget.store,
      habit: habit,
      day: day,
      note: _notes[day],
    );
  }

  Future<void> _togglePin() async {
    final habit = _habit;
    if (habit == null || _writing) return;
    setState(() => _writing = true);
    try {
      final body = await widget.store.get('habit', habit.id);
      if (body == null) return;
      final next = Habit.fromBody(
        habit.id,
        body,
      ).withFields(pinned: !habit.pinned);
      await widget.store.put('habit', habit.id, next.toJson());
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _edit() => showHabitEditSheet(
    context,
    widget.store,
    habit: _habit,
    firstDay: _firstDay,
  );

  Future<void> _setArchived(bool archived) async {
    final habit = _habit;
    if (habit == null || _writing) return;
    setState(() => _writing = true);
    final l10n = AppLocalizations.of(context);
    try {
      await _preserveReminder(habit);
      await widget.store.put(
        'habit',
        habit.id,
        habit.toJson()..['archived'] = archived,
      );
      // An archived habit stops nudging; the daily reminder is its own
      // record, so it goes with it rather than ringing for nothing.
      if (archived) {
        await _clearReminder(habit.id);
      } else {
        try {
          await habitArmReminder(
            widget.store,
            l10n,
            Habit.fromBody(habit.id, habit.toJson()..['archived'] = false),
          );
        } catch (_) {}
      }
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  /// Deletes the habit and every check-in it owns, then offers Undo — which
  /// must bring back the whole history, not only the name. The snackbar is
  /// posted through a messenger captured before any await, and outlives
  /// this page's own departure.
  Future<void> _delete() async {
    final habit = _habit;
    if (habit == null || _writing) return;
    setState(() => _writing = true);
    final messenger = NexBannerHost.of(context);
    final l10n = AppLocalizations.of(context);
    final errorMessage = habitsStrings(context, 'saveError');
    try {
      await _preserveReminder(habit);
      final bundle = await captureHabitBundle(widget.store, habit.id);
      await bundle.delete();
      await _clearReminder(habit.id);
      if (!mounted) return;
      Navigator.of(context).maybePop();
      nexHideBanner();
      messenger?.show(
        message: habitsStrings(context, 'habitDeleted'),
        actionLabel: l10n.undo,
        onAction: () => unawaited(
          bundle
              .restore()
              .then((_) async {
                await habitArmReminder(widget.store, l10n, habit);
              })
              .catchError((Object _) {
                messenger.show(
                  kind: NexBannerKind.failed,
                  message: errorMessage,
                );
              }),
        ),
      );
    } catch (_) {
      writeError();
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final habit = _habit;
    if (habit == null) {
      return Scaffold(
        appBar: NexAppBar(),
        body: recordsBody(const SizedBox(), () => unawaited(_load())),
      );
    }
    final strings = habitsStrings;
    final standing = HabitMath.fromChecks(
      habit,
      _checks,
      DateTime.now(),
      firstDay: _firstDay,
    );
    final color = habitColor(context, habit);
    final logged = HabitMath.loggedDays(habit, _checks, DateTime.now());
    final amounts = {for (final e in logged.entries) dateKeyOf(e.key): e.value};
    final name = habit.name.isEmpty ? strings(context, 'untitled') : habit.name;

    return Scaffold(
      appBar: NexAppBar(
        title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            key: const ValueKey('habit-edit'),
            tooltip: strings(context, 'editHabit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: _writing ? null : () => unawaited(_edit()),
          ),
          NexPopupMenuButton<String>(
            key: const ValueKey('habit-menu'),
            tooltip: strings(context, 'more'),
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              if (value == 'pin' || value == 'unpin') unawaited(_togglePin());
              if (value == 'archive') unawaited(_setArchived(true));
              if (value == 'unarchive') unawaited(_setArchived(false));
              if (value == 'pause') {
                unawaited(showHabitPauseSheet(context, widget.store, habit));
              }
              if (value == 'resume') {
                unawaited(habitEndRest(context, widget.store, habit));
              }
              if (value == 'delete') unawaited(_delete());
            },
            itemBuilder: (context) => [
              nexMenuItem(
                value: habit.pinned ? 'unpin' : 'pin',
                icon: habit.pinned
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
                label: strings(
                  context,
                  habit.pinned ? 'unpinHabit' : 'pinHabit',
                ),
              ),
              if (!habit.archived)
                nexMenuItem(
                  value: 'archive',
                  icon: Icons.archive_outlined,
                  label: strings(context, 'archive'),
                )
              else
                nexMenuItem(
                  value: 'unarchive',
                  icon: Icons.unarchive_outlined,
                  label: strings(context, 'unarchive'),
                ),
              if (habit.pauseOn(DateTime.now()) == null)
                nexMenuItem(
                  value: 'pause',
                  icon: Icons.pause_circle_outline_rounded,
                  label: strings(context, 'pauseMenu'),
                )
              else
                nexMenuItem(
                  value: 'resume',
                  icon: Icons.play_circle_outline_rounded,
                  label: strings(context, 'pauseResumeMenu'),
                ),
              nexMenuItem(
                value: 'delete',
                icon: Icons.delete_outline,
                label: AppLocalizations.of(context).delete,
                destructive: true,
              ),
            ],
          ),
        ],
      ),
      body: recordsBody(
        NexScrollFrame(
          child: ListView(
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.lg + nexBottomInset(context),
            ),
            children: [
              HabitHero(habit: habit, standing: standing, firstDay: _firstDay),
              const SizedBox(height: NexSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: ValueKey('habit-toggle-${habit.id}'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: color,
                      ),
                      onPressed: _writing
                          ? null
                          : () => unawaited(_toggleToday()),
                      icon: Icon(
                        habit.counted
                            ? Icons.tune
                            : standing.todayDone
                            ? Icons.undo
                            : Icons.check_rounded,
                      ),
                      label: Text(
                        habit.counted
                            ? strings(context, 'logAmount', {
                                'amount': standing.todayAmount,
                                'goal': habit.goal,
                              })
                            : strings(
                                context,
                                standing.todayDone ? 'undoCheckIn' : 'checkIn',
                              ),
                      ),
                    ),
                  ),
                  if (habit.counted) ...[
                    const SizedBox(width: NexSpacing.sm),
                    IconButton.filledTonal(
                      key: const ValueKey('habit-add-one'),
                      tooltip: strings(context, 'addOne'),
                      onPressed: _writing
                          ? null
                          : () => unawaited(
                              _toggleDay(
                                dateKeyOf(DateTime.now()),
                                addOne: true,
                              ),
                            ),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ],
              ),
              if (habit.pauseOn(DateTime.now()) != null) ...[
                const SizedBox(height: NexSpacing.md),
                HabitPauseBanner(
                  habit: habit,
                  color: color,
                  onEnd: () =>
                      unawaited(habitEndRest(context, widget.store, habit)),
                ),
              ],
              const SizedBox(height: NexSpacing.md),
              HabitTodayNoteCard(
                note: _notes[dateKeyOf(DateTime.now())],
                store: widget.store,
                color: color,
                onTap: () => unawaited(_openNote(dateKeyOf(DateTime.now()))),
              ),
              const SizedBox(height: NexSpacing.md),
              HabitStatTiles(
                habit: habit,
                standing: standing,
                dateKeys: amounts.keys.toList(),
                amounts: amounts,
                firstDay: _firstDay,
                color: color,
              ),
              const SizedBox(height: NexSpacing.md),
              HabitSeasonPanel(
                habit: habit,
                logged: logged,
                color: color,
                firstDay: _firstDay,
              ),
              if (amounts.isNotEmpty) ...[
                const SizedBox(height: NexSpacing.md),
                HabitRatePanel(
                  habit: habit,
                  dateKeys: amounts.keys,
                  amounts: amounts,
                  firstDay: _firstDay,
                ),
              ],
              const SizedBox(height: NexSpacing.md),
              HabitCalendarPanel(
                // The rate panel can appear above the calendar on check-in.
                // Keep the month the reader was browsing as the list changes.
                key: ValueKey(habit.id),
                habit: habit,
                logged: logged,
                color: color,
                firstDay: _firstDay,
                busy: _writing,
                onToggle: (day) => unawaited(_toggleDay(day)),
                paperMarks: _paperMarks,
                onPaperMark: (day) => unawaited(_markPaperDay(day)),
              ),
              if (habit.note.isNotEmpty) ...[
                const SizedBox(height: NexSpacing.md),
                HabitNotePanel(note: habit.note),
              ],
              if (!habit.archived) ...[
                const SizedBox(height: NexSpacing.md),
                HabitReminderTile(
                  store: widget.store,
                  habit: habit,
                  color: color,
                ),
              ],
              const SizedBox(height: NexSpacing.lg),
              NexShelfHeading(
                icon: Icons.history_outlined,
                title: strings(context, 'history'),
                note: habitStartedLine(context, habit),
              ),
              const SizedBox(height: NexSpacing.sm),
              HabitHistory(
                habit: habit,
                checks: _checks,
                color: color,
                notes: _notes,
                store: widget.store,
                onEditNote: (day) => unawaited(_openNote(day)),
              ),
              const SizedBox(height: NexSpacing.xl),
            ],
          ),
        ),
        () => unawaited(_load()),
      ),
    );
  }
}

/// Today's note and photo on the habit page. Shows the day's words and a
/// small picture when there is one; otherwise a quiet invitation to write.
/// The title never reads exactly «Today», so the history's Today row stays
/// the only one on the page.
class HabitTodayNoteCard extends StatelessWidget {
  const HabitTodayNoteCard({
    super.key,
    required this.note,
    required this.store,
    required this.color,
    required this.onTap,
  });

  final HabitDayNote? note;
  final NexModuleStore store;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final current = note;
    final has = current != null && !current.isEmpty;
    final text = current?.note.trim() ?? '';
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        side: BorderSide(color: color.withValues(alpha: 0.18)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('habit-note-today'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            NexSpacing.md,
            NexSpacing.sm,
            NexSpacing.sm,
            NexSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                has
                    ? Icons.sticky_note_2_rounded
                    : Icons.sticky_note_2_outlined,
                color: color,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings(context, 'noteTodayTitle'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      has
                          ? (text.isEmpty
                                ? strings(context, 'photoLabel')
                                : text)
                          : strings(context, 'noteTodayAdd'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: has ? scheme.onSurface : color,
                        fontWeight: has ? null : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (has && current.photo.isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: NexSpacing.xs,
                  ),
                  child: NexModulePhotoThumb(
                    store: store,
                    reference: current.photo,
                    size: 40,
                  ),
                ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: NexSpacing.xs),
                child: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
