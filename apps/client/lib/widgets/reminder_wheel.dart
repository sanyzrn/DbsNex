import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/reminders.dart';
import 'due_label.dart';
import 'nex_time_picker.dart';

/// When a reminder should fire, chosen on one screen.
///
/// It used to be a list: four shortcut rows, then "Pick a time…", which opened
/// the Material date dialog, and then the Material clock dialog. Anything the
/// four shortcuts did not anticipate — the overwhelmingly common case of a
/// specific hour on a specific day — cost two modal dialogs on top of the
/// sheet, and backing out of the second one silently threw the first away.
///
/// This is the shape a messaging app's "remind me" uses, and it is better for
/// the reason those apps landed on it: the whole answer is three columns and
/// the button spells out what it is about to do. No dialog opens on top of
/// another, there is one place to confirm, and the shortcuts are still one tap
/// — they move the wheels instead of closing the sheet, so "tomorrow morning,
/// but at eight" is a tap and one flick rather than a different flow.
class ReminderWheel extends StatefulWidget {
  const ReminderWheel({
    super.key,
    required this.note,
    required this.now,
    this.solarCalendar = false,
    required this.onSubmit,
    this.onClear,
    this.onClearsChanged,
    this.schedule = false,
    this.initial,
  });

  /// The note whose reminder this edits. Null when [schedule]: the note
  /// being scheduled is still being written and has no reminder to show.
  final Note? note;

  /// Picking when a note being written should arrive, rather than when a
  /// note should remind: its own title, shortcuts that reach further out
  /// (a month, a year), two years of days, no repeat, and "Arrives…" on the
  /// button. The same wheels, so the two never feel like different tools.
  final bool schedule;

  /// Optional initial local time when editing an existing scheduled arrival.
  final DateTime? initial;

  /// Passed in rather than read here so the sheet's idea of "today" cannot
  /// drift from the caller's between building the shortcuts and reading them.
  final DateTime now;
  final bool solarCalendar;

  final void Function(DateTime when, NoteRepeat repeat) onSubmit;
  final VoidCallback? onClear;

  /// Offers "Remove the note when done" beside a one-time repeat (2.8.4),
  /// and tells the caller each time it is turned on or off.
  final ValueChanged<bool>? onClearsChanged;

  /// How far ahead the day wheel goes. A year of rows costs nothing — the
  /// wheel builds lazily — and a reminder further out than that is a calendar
  /// entry, not a note.
  static const days = 366;

  /// How far ahead the day wheel goes when [schedule]: "in a year" has to
  /// be on it, with room either side.
  static const scheduleDays = 366 * 2;

  int get _dayCount => schedule ? scheduleDays : days;

  /// Named so a test can drive one column instead of guessing which
  /// [ListWheelScrollView] in tree order is the hour.
  static const dayKey = ValueKey('reminder-day');
  static const hourKey = ValueKey('reminder-hour');
  static const minuteKey = ValueKey('reminder-minute');

  @override
  State<ReminderWheel> createState() => _ReminderWheelState();
}

class _ReminderWheelState extends State<ReminderWheel> {
  late final FixedExtentScrollController _dayController;
  late final FixedExtentScrollController _hourController;
  late final FixedExtentScrollController _minuteController;

  late DateTime _midnight;
  late int _day;
  late int _hour;
  late int _minute;
  late NoteRepeat _repeat = widget.note?.dueRepeat ?? NoteRepeat.once;
  late bool _clears = widget.note?.dueClears ?? false;

  @override
  void initState() {
    super.initState();
    final now = widget.now;
    _midnight = DateTime(now.year, now.month, now.day);
    // Opens on the reminder already set — editing should start from what is
    // there, not from a default that throws it away. Unless it has already
    // gone off: an overdue reminder would open this sheet with its own button
    // dead, and "in an hour" is what someone reaching for an overdue reminder
    // almost always wants next.
    //
    // A repeating reminder whose start has passed is the normal state after
    // its first firing, so it opens on its next occurrence: changing only the
    // repeat must not quietly move its time of day to an hour from now.
    final existing = widget.note?.dueAt?.toLocal() ?? widget.initial?.toLocal();
    final repeat = widget.note?.dueRepeat ?? NoteRepeat.once;
    final nextRepeat =
        existing != null && repeat != NoteRepeat.once && !existing.isAfter(now)
        ? NexReminders.computeNextOccurrence(existing, repeat, now).toLocal()
        : null;
    final start = existing != null && existing.isAfter(now)
        ? existing
        : nextRepeat != null && nextRepeat.isAfter(now)
        ? nextRepeat
        // Scheduling opens on tomorrow morning: "later today" is what a
        // reminder is for, and a note sent ahead is rarely meant for it.
        : widget.schedule
        ? DateTime(now.year, now.month, now.day + 1, 9)
        : now.add(const Duration(hours: 1));
    _day = _dayOffset(start).clamp(0, widget._dayCount - 1);
    _hour = start.hour;
    _minute = start.minute;
    _dayController = FixedExtentScrollController(initialItem: _day);
    _hourController = FixedExtentScrollController(initialItem: _hour);
    _minuteController = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _programmatic?.cancel();
    _dayController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  DateTime get _chosen => DateTime(
    _midnight.year,
    _midnight.month,
    _midnight.day + _day,
    _hour,
    _minute,
  );

  bool get _isPast => !_chosen.isAfter(widget.now);

  int _dayOffset(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day)
          .difference(
            DateTime.utc(_midnight.year, _midnight.month, _midnight.day),
          )
          .inDays;

  /// Drives the wheels from a shortcut, so the shortcut and the wheels are
  /// never showing different answers.
  ///
  /// While these programmatic turns run, the wheels stay silent: a haptic is
  /// for the finger that caused the movement, and the shortcut's own tap
  /// already ticked (F-10).
  Timer? _programmatic;
  void _goTo(DateTime when) {
    final day = _dayOffset(when).clamp(0, widget._dayCount - 1);
    _programmatic?.cancel();
    _programmatic = Timer(
      NexMotion.standard + const Duration(milliseconds: 50),
      () => _programmatic = null,
    );
    _dayController.animateToItem(
      day,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : NexMotion.standard,
      curve: NexMotion.curve,
    );
    _hourController.animateToItem(
      when.hour,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : NexMotion.standard,
      curve: NexMotion.curve,
    );
    _minuteController.animateToItem(
      when.minute,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : NexMotion.standard,
      curve: NexMotion.curve,
    );
  }

  String _dayLabel(BuildContext context, int index) {
    final l10n = AppLocalizations.of(context);
    if (index == 0) return l10n.remindDayToday;
    if (index == 1) return l10n.remindDayTomorrow;
    if (widget.solarCalendar) {
      return nexDisplayDate(
        DateTime(_midnight.year, _midnight.month, _midnight.day + index),
        solar: true,
        persian: Localizations.localeOf(context).languageCode == 'fa',
      );
    }
    return MaterialLocalizations.of(context).formatMediumDate(
      DateTime(_midnight.year, _midnight.month, _midnight.day + index),
    );
  }

  String _action(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    final time = material.formatTimeOfDay(
      TimeOfDay(hour: _hour, minute: _minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final date = widget.solarCalendar
        ? nexDisplayDate(
            _chosen,
            solar: true,
            persian: Localizations.localeOf(context).languageCode == 'fa',
          )
        : material.formatMediumDate(_chosen);
    if (widget.schedule) {
      return switch (_day) {
        0 => l10n.scheduleActionToday(time),
        1 => l10n.scheduleActionTomorrow(time),
        _ => l10n.scheduleActionOn(date, time),
      };
    }
    return switch (_day) {
      0 => l10n.remindActionToday(time),
      1 => l10n.remindActionTomorrow(time),
      _ => l10n.remindActionOn(date, time),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final material = MaterialLocalizations.of(context);
    final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
    final now = widget.now;
    final itemExtent = math.max(
      44.0,
      MediaQuery.textScalerOf(context).scale(16) * 1.5 + 8,
    );

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NexSpacing.lg,
              NexSpacing.sm,
              NexSpacing.lg,
              0,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.schedule ? l10n.scheduleTitle : l10n.remindTitle,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l10n.calendar,
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: () async {
                    final picked = await nexPickDate(
                      context,
                      initial: _chosen,
                      first: _midnight,
                      last: DateTime(
                        _midnight.year,
                        _midnight.month,
                        _midnight.day + widget._dayCount - 1,
                      ),
                      solar: widget.solarCalendar,
                    );
                    if (picked != null && mounted) {
                      _goTo(
                        DateTime(
                          picked.year,
                          picked.month,
                          picked.day,
                          _hour,
                          _minute,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          // What is already set, before anything that would replace it. Without
          // it the sheet asks someone to change a reminder they cannot read.
          if (widget.note?.dueAt case final due?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.lg,
                NexSpacing.xs,
                NexSpacing.lg,
                0,
              ),
              child: Text(
                l10n.remindCurrent(
                  widget.note!.dueRepeat == NoteRepeat.once
                      ? nexDueExact(
                          context,
                          due,
                          solarCalendar: widget.solarCalendar,
                          now: now,
                        )
                      : l10n.remindRepeatingAt(
                          nexDueExact(
                            context,
                            !due.toLocal().isAfter(now)
                                ? NexReminders.computeNextOccurrence(
                                    due,
                                    widget.note!.dueRepeat,
                                    now,
                                  )
                                : due,
                            solarCalendar: widget.solarCalendar,
                            now: now,
                          ),
                          nexRepeatLabel(l10n, widget.note!.dueRepeat),
                        ),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          const SizedBox(height: NexSpacing.sm),
          // The shortcuts, kept from the list this replaced. They set the wheels
          // rather than closing the sheet: "tomorrow morning, but at eight" is
          // then a tap and one flick instead of a different route through the
          // interface.
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.lg),
              children: [
                for (final (label, at) in _shortcuts(l10n, now))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: NexSpacing.sm,
                    ),
                    child: ActionChip(
                      label: Text(label),
                      onPressed: () => _goTo(at),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          _WheelRow(
            itemExtent: itemExtent,
            children: [
              _Wheel(
                key: ReminderWheel.dayKey,
                flex: 5,
                controller: _dayController,
                itemExtent: itemExtent,
                count: widget._dayCount,
                userDriven: () => _programmatic == null,
                onChanged: (index) => setState(() => _day = index),
                builder: (context, index) => _dayLabel(context, index),
              ),
              _Wheel(
                key: ReminderWheel.hourKey,
                flex: 2,
                controller: _hourController,
                itemExtent: itemExtent,
                count: 24,
                looping: true,
                userDriven: () => _programmatic == null,
                onChanged: (index) => setState(() => _hour = index % 24),
                builder: (context, index) => material.formatHour(
                  TimeOfDay(hour: index, minute: 0),
                  alwaysUse24HourFormat: use24,
                ),
              ),
              _Wheel(
                key: ReminderWheel.minuteKey,
                flex: 2,
                controller: _minuteController,
                itemExtent: itemExtent,
                count: 60,
                looping: true,
                userDriven: () => _programmatic == null,
                onChanged: (index) => setState(() => _minute = index % 60),
                builder: (context, index) =>
                    material.formatMinute(TimeOfDay(hour: 0, minute: index)),
              ),
            ],
          ),
          if (!widget.schedule) ...[
            const SizedBox(height: NexSpacing.sm),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              children: [
                _RepeatChip(
                  repeat: _repeat,
                  onChanged: (value) => setState(() => _repeat = value),
                ),
                // Only a one-time reminder can be the last thing a note does.
                if (widget.onClearsChanged != null &&
                    _repeat == NoteRepeat.once)
                  FilterChip(
                    key: const ValueKey('reminder-clears'),
                    avatar: _clears
                        ? null
                        : const Icon(Icons.auto_delete_outlined, size: 16),
                    label: Text(l10n.remindClears),
                    tooltip: l10n.remindClearsHint,
                    selected: _clears,
                    onSelected: (value) {
                      setState(() => _clears = value);
                      widget.onClearsChanged!(value);
                    },
                  ),
              ],
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NexSpacing.lg,
              NexSpacing.md,
              NexSpacing.lg,
              NexSpacing.sm,
            ),
            child: FilledButton(
              // A reminder in the past is a reminder that never arrives: the
              // scheduler drops a past-due one-off on purpose, so a button that
              // stayed live here would report "Reminder set" for an alarm that
              // does not exist.
              onPressed: _isPast
                  ? null
                  : () {
                      // Confirming is something that happened (F-10).
                      nexBump();
                      widget.onSubmit(_chosen, _repeat);
                    },
              child: Text(_isPast ? l10n.remindPast : _action(context)),
            ),
          ),
          if (widget.note?.dueAt != null && widget.onClear != null)
            Padding(
              padding: const EdgeInsets.only(bottom: NexSpacing.sm),
              child: TextButton.icon(
                onPressed: widget.onClear,
                icon: const Icon(Icons.notifications_off_outlined, size: 18),
                label: Text(l10n.remindClear),
              ),
            ),
        ],
      ),
    );
  }

  List<(String, DateTime)> _shortcuts(AppLocalizations l10n, DateTime now) {
    if (widget.schedule) {
      return [
        (l10n.remindTomorrow, DateTime(now.year, now.month, now.day + 1, 9)),
        (l10n.remindNextWeek, DateTime(now.year, now.month, now.day + 7, 9)),
        (
          l10n.scheduleInMonth,
          DateTime(now.year, now.month + 1, now.day, now.hour, now.minute),
        ),
        (
          l10n.scheduleInYear,
          DateTime(now.year + 1, now.month, now.day, now.hour, now.minute),
        ),
      ];
    }
    final evening = DateTime(now.year, now.month, now.day, 20);
    return [
      (l10n.remindLater, now.add(const Duration(hours: 1))),
      (
        l10n.remindEvening,
        // Past eight already: "this evening" can only mean tomorrow's.
        evening.isAfter(now)
            ? evening
            : DateTime(now.year, now.month, now.day + 1, 20),
      ),
      (l10n.remindTomorrow, DateTime(now.year, now.month, now.day + 1, 9)),
      (l10n.remindNextWeek, DateTime(now.year, now.month, now.day + 7, 9)),
    ];
  }
}

/// The three columns, with the selection band drawn behind them.
///
/// Behind, not between: the band is one shape across the whole row, so the
/// columns read as one control rather than three lists that happen to be
/// adjacent.
class _WheelRow extends StatelessWidget {
  const _WheelRow({required this.children, required this.itemExtent});

  final List<Widget> children;
  final double itemExtent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: itemExtent * 5,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: itemExtent,
            margin: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(NexRadius.md),
            ),
          ),
          Row(children: children),
        ],
      ),
    );
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    super.key,
    required this.flex,
    required this.controller,
    required this.itemExtent,
    required this.count,
    required this.onChanged,
    required this.builder,
    required this.userDriven,
    this.looping = false,
  });

  final int flex;
  final FixedExtentScrollController controller;
  final double itemExtent;
  final int count;
  final ValueChanged<int> onChanged;
  final String Function(BuildContext context, int index) builder;

  /// Whether a finger (or its momentum) is driving the wheel right now —
  /// false while a shortcut's programmatic turn is running (F-10).
  final bool Function() userDriven;

  /// Hours and minutes wrap; days do not. Scrolling past 23:59 back to 00:00
  /// is how every clock behaves, and stopping dead at the end of a list of
  /// sixty numbers is not.
  final bool looping;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(BuildContext context, int index) => Center(
      child: Text(
        builder(context, index),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium,
      ),
    );
    return Expanded(
      flex: flex,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: itemExtent,
        physics: const FixedExtentScrollPhysics(),
        // Flat, not a barrel. The default perspective bends a column of dates
        // enough that the row above the selection is noticeably harder to
        // read than the one below it.
        perspective: 0.002,
        diameterRatio: 2.2,
        overAndUnderCenterOpacity: 0.45,
        onSelectedItemChanged: (value) {
          // A picker landing on a value is the tick tier's own documented job
          // — the one wheel control the token file names had no haptic at
          // all (F-10). Only a finger or its momentum ticks; wheels turned
          // by a shortcut stay silent, and so does the initial layout.
          if (userDriven()) nexTick();
          onChanged(value);
        },
        childDelegate: looping
            ? ListWheelChildLoopingListDelegate(
                children: [
                  for (var i = 0; i < count; i++)
                    Builder(builder: (c) => row(c, i)),
                ],
              )
            : ListWheelChildBuilderDelegate(
                builder: (context, index) =>
                    index < 0 || index >= count ? null : row(context, index),
                childCount: count,
              ),
      ),
    );
  }
}

/// "Repeat: Once", and a menu to change it.
///
/// A chip rather than the segmented row this replaced: repeating is the rare
/// answer, and three permanent buttons spent a whole line of the sheet saying
/// so.
class _RepeatChip extends StatelessWidget {
  const _RepeatChip({required this.repeat, required this.onChanged});

  final NoteRepeat repeat;
  final ValueChanged<NoteRepeat> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexPopupMenuButton<NoteRepeat>(
      initialValue: repeat,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final value in NoteRepeat.values)
          nexMenuItem(value: value, label: nexRepeatLabel(l10n, value)),
      ],
      child: Chip(
        label: Text('${l10n.remindRepeat}: ${nexRepeatLabel(l10n, repeat)}'),
        avatar: const Icon(Icons.repeat, size: 16),
      ),
    );
  }
}
