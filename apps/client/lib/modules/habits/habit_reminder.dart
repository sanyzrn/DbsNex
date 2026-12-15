import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_math.dart';
import 'habit_model.dart';
import 'module.dart';

/// A habit's reminder (2.4.0, advanced 2.13): up to three times a day, an
/// optional personal message, ringing only on the habit's own days and never
/// on a day it is already kept. A module reminder rings once, so every time
/// is set again for its next such day whenever Nex starts or returns (the
/// module's `keepUp`), whenever a day is checked in, and when the setting or
/// the habit changes.
///
/// Names the habit and its real progress; the smart-brief permission is separate.

/// Where a habit's reminder setting lives: kind `remind`, id the habit's.
const habitRemindKind = 'remind';

/// The most reminder times one habit can have in a day.
const habitMaxReminderTimes = 3;

/// The platform reminder's key for the first time, the same one version 1
/// used. Extra times use `habit:<id>:1` and `habit:<id>:2`.
String habitReminderKey(String habitId) => 'habit:$habitId';

/// The platform reminder key for the [index]-th time of a habit.
String habitReminderKeyAt(String habitId, int index) => index <= 0
    ? habitReminderKey(habitId)
    : '${habitReminderKey(habitId)}:$index';

/// Whether a habit's reminder is on, its times in minutes after midnight
/// ([minutes] is the first one, kept for older records), and an optional
/// message written by the person.
class HabitReminder {
  const HabitReminder({
    required this.on,
    required this.minutes,
    this.times = const [],
    this.message = '',
  });

  final bool on;
  final int minutes;
  final List<int> times;
  final String message;

  /// The valid, distinct, sorted times; a stored record without [times]
  /// reads as its one [minutes] time.
  List<int> get activeTimes {
    final list = <int>[];
    for (final m in times) {
      if (m >= 0 && m < 1440 && !list.contains(m)) list.add(m);
    }
    if (list.isEmpty) list.add(minutes >= 0 && minutes < 1440 ? minutes : 1200);
    list.sort();
    return list.take(habitMaxReminderTimes).toList();
  }

  String get customMessage => _limitReminderMessage(message);

  HabitReminder copyWith({
    bool? on,
    int? minutes,
    List<int>? times,
    String? message,
  }) => HabitReminder(
    on: on ?? this.on,
    minutes: minutes ?? this.minutes,
    times: times ?? this.times,
    message: message ?? this.message,
  );
}

String _limitReminderMessage(String message) =>
    message.trim().characters.take(140).toString();

List<int> _readTimes(Object? raw, int fallbackMinutes) {
  final out = <int>[];
  if (raw is List) {
    for (final entry in raw) {
      if (entry is int && entry >= 0 && entry < 1440 && !out.contains(entry)) {
        out.add(entry);
      }
    }
  }
  if (out.isEmpty) {
    out.add(
      fallbackMinutes >= 0 && fallbackMinutes < 1440 ? fallbackMinutes : 1200,
    );
  }
  out.sort();
  return out.take(habitMaxReminderTimes).toList();
}

/// Reads the setting. A version-1 habit kept its daily reminder only as the
/// platform record; that reads as on, at the same time.
Future<HabitReminder> habitReadReminder(
  NexModuleStore store,
  String habitId,
) async {
  final body = await store.get(habitRemindKind, habitId);
  if (body != null) {
    final rawMinutes = body['minutes'];
    final minutes = rawMinutes is int && rawMinutes >= 0 && rawMinutes < 1440
        ? rawMinutes
        : 20 * 60;
    final times = _readTimes(body['times'], minutes);
    final rawMessage = body['message'];
    final message = rawMessage is String ? rawMessage.trim() : '';
    return HabitReminder(
      on: body['on'] == true,
      minutes: times.first,
      times: times,
      message: _limitReminderMessage(message),
    );
  }
  final legacy = await store.get('__reminder', habitReminderKey(habitId));
  final at = legacy == null ? null : DateTime.tryParse('${legacy['at']}');
  if (at == null || legacy?['repeat'] != 'daily') {
    return const HabitReminder(on: false, minutes: 20 * 60);
  }
  final local = at.toLocal();
  return HabitReminder(
    on: true,
    minutes: local.hour * 60 + local.minute,
    times: [local.hour * 60 + local.minute],
  );
}

/// Saves a habit's reminder preferences, keeping fields a later version wrote.
Future<void> habitWriteReminder(
  NexModuleStore store,
  String habitId,
  HabitReminder reminder,
) async {
  final existing = await store.get(habitRemindKind, habitId);
  final times = reminder.activeTimes;
  await store.put(habitRemindKind, habitId, {
    ...?existing,
    'v': 2,
    'on': reminder.on,
    'minutes': times.first,
    'times': times,
    'message': reminder.customMessage,
  });
}

/// When the reminder should next ring: the first of the habit's days, from
/// [now] on, at [minutes], that is not already kept. A weekly target is
/// due on any day of a week that has not met it yet. Rest stretches are
/// skipped before looking for the next due day.
DateTime? habitNextReminder(
  Habit habit,
  Iterable<HabitCheck> checks, {
  required int minutes,
  required DateTime now,
  int firstDay = DateTime.saturday,
}) {
  final logged = HabitMath.loggedDays(habit, checks, now);
  final done = {
    for (final entry in logged.entries)
      if (entry.value >= habit.goal) entry.key,
  };
  var day = DateTime(now.year, now.month, now.day);
  for (
    var checked = 0;
    checked <= 400;
    checked++, day = DateTime(day.year, day.month, day.day + 1)
  ) {
    if (habit.pauseOn(day) case final pause?) {
      if (civilOfKey(pause.to) case final last?) {
        day = DateTime(last.year, last.month, last.day);
        continue;
      }
    }
    final at = DateTime(
      day.year,
      day.month,
      day.day,
      minutes ~/ 60,
      minutes % 60,
    );
    if (!at.isAfter(now)) continue;
    final civil = DateTime.utc(day.year, day.month, day.day);
    if (done.contains(civil)) continue;
    if (habit.weekly) {
      final week = HabitMath.weekStartOf(civil, firstDay: firstDay);
      final count = done
          .where((d) => HabitMath.weekStartOf(d, firstDay: firstDay) == week)
          .length;
      if (count >= habit.target) continue;
    } else if (!HabitMath.dueOn(habit, civil)) {
      continue;
    }
    return at;
  }
  return null;
}

/// Cancels every one of a habit's reminder keys, keeping the preferences.
Future<void> habitClearReminderKeys(
  NexModuleStore store,
  String habitId, {
  bool preserveShown = false,
}) async {
  for (var i = 0; i < habitMaxReminderTimes; i++) {
    final key = habitReminderKeyAt(habitId, i);
    try {
      if (preserveShown) {
        await store.withdrawReminder(key);
      } else {
        await store.clearReminder(key);
      }
    } catch (_) {
      if (!preserveShown) rethrow;
    }
  }
}

/// Sets [habit]'s reminder for its next day at each of its times, or clears
/// it. False when it should ring and some time could not be set.
Future<bool> habitArmReminder(
  NexModuleStore store,
  AppLocalizations l10n,
  Habit habit, {
  List<HabitCheck>? checks,
  int? firstDay,
  DateTime? now,
  bool preserveShown = false,
  bool clearPrevious = false,
}) async {
  final reminder = await habitReadReminder(store, habit.id);
  // Persist v1 preferences before replacing its daily platform record.
  if (reminder.on && await store.get(habitRemindKind, habit.id) == null) {
    await store.put(habitRemindKind, habit.id, {
      'v': 1,
      'on': true,
      'minutes': reminder.minutes,
    });
  }
  if (!reminder.on || habit.archived) {
    await habitClearReminderKeys(store, habit.id, preserveShown: preserveShown);
    return true;
  }
  if (clearPrevious) {
    for (var i = 0; i < habitMaxReminderTimes; i++) {
      await store.clearReminder(habitReminderKeyAt(habit.id, i));
    }
  }
  final times = reminder.activeTimes;
  final mine =
      checks?.where((c) => c.habitId == habit.id) ??
      [
        for (final record in await store.list('check'))
          if (record.body['habit'] == habit.id) HabitCheck.fromRecord(record),
      ];
  final week = firstDay ?? _firstDayOf(await store.get('settings', 'week'));
  final nowAt = now ?? DateTime.now();
  final name = habit.name.isEmpty
      ? habitsStrings.text(l10n, 'untitled')
      : habit.name;
  var allSet = true;
  for (var i = 0; i < habitMaxReminderTimes; i++) {
    final key = habitReminderKeyAt(habit.id, i);
    if (i >= times.length) {
      // Clear a slot an earlier setting may have armed.
      try {
        await (preserveShown
            ? store.withdrawReminder(key)
            : store.clearReminder(key));
      } catch (_) {
        if (!preserveShown) rethrow;
      }
      continue;
    }
    final at = habitNextReminder(
      habit,
      mine,
      minutes: times[i],
      now: nowAt,
      firstDay: week,
    );
    if (at == null) {
      if (!clearPrevious) {
        await (preserveShown
            ? store.withdrawReminder(key)
            : store.clearReminder(key));
      }
      continue;
    }
    // Only a same-day reminder can use the amount already logged today.
    final body = reminder.customMessage.isNotEmpty
        ? reminder.customMessage
        : habit.counted && dateKeyOf(at) == dateKeyOf(nowAt)
        ? habitsStrings.text(l10n, 'reminderNamedProgress', {
            'name': name,
            'done':
                HabitMath.loggedDays(habit, mine, nowAt)[tryParseDateKey(
                  dateKeyOf(nowAt),
                )] ??
                0,
            'goal': habit.goal,
            'unit': habit.unit.isEmpty
                ? habitsStrings.text(l10n, 'unitTimes')
                : habit.unit,
          })
        : habitsStrings.text(l10n, 'reminderNamed', {'name': name});
    final set = await store.setReminder(
      key,
      sourceKind: 'habit',
      sourceId: habit.id,
      at: at,
      title: habitsStrings.text(l10n, 'title'),
      body: body,
    );
    if (!set) allSet = false;
  }
  return allSet;
}

int _firstDayOf(Map<String, Object?>? body) {
  final value = body?['firstDay'];
  return value is int && value >= 1 && value <= 7 ? value : DateTime.saturday;
}

/// Moves every habit's reminder to its next day — the module's `keepUp`.
Future<void> habitsKeepUp(NexModuleStore store, AppLocalizations l10n) async {
  final habits = (await store.list('habit')).map(Habit.fromRecord).toList();
  if (habits.isEmpty) return;
  final checks = (await store.list('check')).map(HabitCheck.fromRecord);
  final firstDay = _firstDayOf(await store.get('settings', 'week'));
  final now = DateTime.now();
  for (final habit in habits) {
    try {
      await habitArmReminder(
        store,
        l10n,
        habit,
        checks: checks.where((c) => c.habitId == habit.id).toList(),
        firstDay: firstDay,
        now: now,
        preserveShown: true,
      );
    } catch (_) {
      // One habit's reminder failing must not stop the others.
    }
  }
}

/// The reminder's switch, times and message, on the habit's page.
class HabitReminderTile extends StatefulWidget {
  const HabitReminderTile({
    super.key,
    required this.store,
    required this.habit,
    required this.color,
  });

  final NexModuleStore store;
  final Habit habit;
  final Color color;

  @override
  State<HabitReminderTile> createState() => _HabitReminderTileState();
}

class _HabitReminderTileState extends State<HabitReminderTile> {
  HabitReminder? _reminder;
  final _message = TextEditingController();
  bool _busy = false;
  bool _loadFailed = false;
  bool _messageDirty = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final reminder = await habitReadReminder(widget.store, widget.habit.id);
      if (mounted) {
        setState(() {
          _reminder = reminder;
          if (!_messageDirty) _message.text = reminder.message;
          _loadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  String _timeText(int minutes) => nexDigits(
    '${nexPad2(minutes ~/ 60)}:${nexPad2(minutes % 60)}',
    persian: NexModuleStrings.persian(context),
  );

  Future<void> _save(HabitReminder next) async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final failed = habitsStrings(context, 'reminderFailed');
    void say() {
      if (mounted) {
        nexShowBanner(context, message: failed, kind: NexBannerKind.failed);
      }
    }

    try {
      await habitWriteReminder(widget.store, widget.habit.id, next);
      if (mounted) {
        setState(() {
          _reminder = next;
          _messageDirty = false;
        });
      }
      final ok = await habitArmReminder(widget.store, l10n, widget.habit);
      if (!ok && next.on) say();
    } catch (_) {
      say();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFirst() async {
    final current = _reminder;
    if (current == null) return;
    final picked = await nexPickModuleTime(
      context,
      initial: TimeOfDay(
        hour: current.minutes ~/ 60,
        minute: current.minutes % 60,
      ),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    await _save(
      current.copyWith(
        on: true,
        minutes: minutes,
        times: [minutes],
        message: _message.text,
      ),
    );
  }

  Future<void> _pickIndex(int index) async {
    final current = _reminder;
    if (current == null) return;
    final currentTimes = current.activeTimes;
    final initial = index < currentTimes.length
        ? currentTimes[index]
        : current.minutes;
    final picked = await nexPickModuleTime(
      context,
      initial: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    final times = [...currentTimes];
    if (index < times.length) {
      times[index] = minutes;
    } else {
      times.add(minutes);
    }
    final unique = {...times}.toList()..sort();
    await _save(
      current.copyWith(
        on: true,
        minutes: unique.first,
        times: unique.take(habitMaxReminderTimes).toList(),
        message: _message.text,
      ),
    );
  }

  Future<void> _addTime() async {
    final current = _reminder;
    if (current == null) return;
    final next = (current.minutes + 120).clamp(0, 1439);
    final picked = await nexPickModuleTime(
      context,
      initial: TimeOfDay(hour: next ~/ 60, minute: next % 60),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    final unique = {...current.activeTimes, minutes}.toList()..sort();
    await _save(
      current.copyWith(
        on: true,
        minutes: unique.first,
        times: unique.take(habitMaxReminderTimes).toList(),
        message: _message.text,
      ),
    );
  }

  Future<void> _removeTime(int index) async {
    final current = _reminder;
    if (current == null) return;
    final times = current.activeTimes;
    if (times.length <= 1 || index < 0 || index >= times.length) return;
    times.removeAt(index);
    await _save(
      current.copyWith(
        on: true,
        minutes: times.first,
        times: times,
        message: _message.text,
      ),
    );
  }

  Future<void> _saveMessage() async {
    final current = _reminder;
    if (current == null) return;
    await _save(current.copyWith(message: _message.text));
  }

  @override
  Widget build(BuildContext context) {
    final reminder = _reminder;
    if (_loadFailed) {
      return TextButton(
        onPressed: () => unawaited(_load()),
        child: Text(habitsStrings(context, 'retry')),
      );
    }
    if (reminder == null) return const SizedBox(height: 64);
    final strings = habitsStrings;
    final times = reminder.activeTimes;
    final separator = NexModuleStrings.persian(context) ? '، ' : ', ';
    final timesText = times.map(_timeText).join(separator);
    final when = switch (widget.habit.plan) {
      HabitPlan.daily => 'reminderEveryDay',
      HabitPlan.weekly => 'reminderWeekly',
      HabitPlan.days || HabitPlan.every => 'reminderOnDays',
    };
    return NexPanel(
      icon: Icons.notifications_active_outlined,
      title: strings(context, 'reminder'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NexSwitchTile(
            key: const ValueKey('habit-reminder-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              reminder.on
                  ? strings(context, 'reminderAt', {'time': timesText})
                  : strings(context, 'reminderOff'),
            ),
            subtitle: Text(strings(context, when)),
            value: reminder.on,
            onChanged: _busy
                ? null
                : (on) => unawaited(
                    on
                        ? _pickFirst()
                        : _save(
                            reminder.copyWith(
                              on: false,
                              message: _message.text,
                            ),
                          ),
                  ),
          ),
          if (reminder.on) ...[
            Wrap(
              spacing: NexSpacing.xs,
              runSpacing: NexSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final (i, minutes) in times.indexed)
                  InputChip(
                    key: ValueKey(
                      i == 0 ? 'habit-reminder-time' : 'habit-reminder-time-$i',
                    ),
                    avatar: Icon(Icons.schedule, size: 16, color: widget.color),
                    label: Text(_timeText(minutes)),
                    onPressed: _busy ? null : () => unawaited(_pickIndex(i)),
                    onDeleted: _busy || times.length <= 1
                        ? null
                        : () => unawaited(_removeTime(i)),
                    deleteButtonTooltipMessage: strings(
                      context,
                      'reminderRemoveTime',
                    ),
                  ),
                if (times.length < habitMaxReminderTimes)
                  ActionChip(
                    key: const ValueKey('habit-reminder-add-time'),
                    avatar: Icon(Icons.add, size: 18, color: widget.color),
                    label: Text(strings(context, 'reminderAddTime')),
                    onPressed: _busy ? null : () => unawaited(_addTime()),
                  ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: NexTextField(
                    key: const ValueKey('habit-reminder-message'),
                    controller: _message,
                    minLines: 1,
                    maxLines: 1,
                    decoration: InputDecoration(
                      labelText: strings(context, 'reminderMessage'),
                      hintText: strings(context, 'reminderMessageHint'),
                    ),
                    onChanged: (_) {
                      if (!_messageDirty) setState(() => _messageDirty = true);
                    },
                    onSubmitted: (_) => unawaited(_saveMessage()),
                  ),
                ),
                IconButton(
                  key: const ValueKey('habit-reminder-message-save'),
                  tooltip: strings(context, 'reminderSaveMessage'),
                  onPressed: _busy || !_messageDirty
                      ? null
                      : () => unawaited(_saveMessage()),
                  icon: const Icon(Icons.check_rounded),
                ),
              ],
            ),
            Text(
              strings(context, 'reminderLimitHint'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Cancels every alarm of a habit while preserving its reminder preferences.
Future<void> habitDropReminder(NexModuleStore store, String habitId) async {
  for (var i = 0; i < habitMaxReminderTimes; i++) {
    try {
      await store.clearReminder(habitReminderKeyAt(habitId, i));
    } catch (_) {
      // Rings once at most: the restore on launch drops it for a missing or
      // archived habit.
    }
  }
}
