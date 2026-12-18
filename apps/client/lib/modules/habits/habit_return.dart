import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_log.dart';
import 'habit_math.dart';
import 'habit_model.dart';
import 'habit_prefs.dart';
import 'habit_reminder.dart';
import 'module.dart';
import 'week_settings.dart';

/// The gentle welcome-back flow: remembers the last visit, offers the card
/// after days away, and rests only the truly missed dates — leaving kept
/// days, partial logs, completed weeks and earlier rests untouched.
class HabitReturnTracker {
  HabitReturnTracker(this.store);

  final NexModuleStore store;
  HabitReturn? _pending;
  String? _lastVisit;
  bool _recording = false;

  HabitReturn? get pending => _pending;

  /// Reads the last visit, updates the card from [habits] and [checks], and
  /// remembers today. A card already on screen stays until it is handled.
  HabitReturn? track({
    required Map<String, Object?>? visit,
    required List<Habit> habits,
    required List<HabitCheck> checks,
    required DateTime now,
    required int firstDay,
  }) {
    final lastSeen = readHabitLastVisit(visit);
    final todayKey = dateKeyOf(now);
    _lastVisit = lastSeen;
    _pending ??= habitReturnAfter(
      habits: habits,
      checks: checks,
      lastSeen: lastSeen,
      today: now,
      firstDay: firstDay,
    );
    if (lastSeen != todayKey) unawaited(_noteVisit(todayKey));
    return _pending;
  }

  Future<void> _noteVisit(String todayKey) async {
    if (_recording || _lastVisit == todayKey) return;
    _recording = true;
    try {
      await saveHabitLastVisit(store, todayKey);
      _lastVisit = todayKey;
    } catch (_) {
      // The card waits for the next open.
    } finally {
      _recording = false;
    }
  }

  void startFresh(DateTime now) {
    _pending = null;
    unawaited(_noteVisit(dateKeyOf(now)));
  }

  void clear() => _pending = null;
}

/// The same habit resting on only the [missedKeys] dates. Existing rests
/// stay as they are, and consecutive missed dates become one new stretch.
Habit habitPauseMissedDays(Habit habit, Iterable<String> missedKeys) {
  final days = <String>[];
  for (final key in missedKeys) {
    final day = tryParseDateKey(key);
    if (day == null || habit.pauseOn(day) != null) continue;
    if (!days.contains(key)) days.add(key);
  }
  if (days.isEmpty) return habit;
  days.sort();
  final added = <HabitPause>[];
  String? start;
  late String last;
  DateTime? previous;
  for (final key in days) {
    final day = tryParseDateKey(key)!;
    if (start == null) {
      start = key;
      last = key;
      previous = day;
      continue;
    }
    if (day.difference(previous!).inDays == 1) {
      last = key;
      previous = day;
      continue;
    }
    added.add(HabitPause(from: start, to: last));
    start = key;
    last = key;
    previous = day;
  }
  added.add(HabitPause(from: start!, to: last));
  var next = habit;
  for (final pause in added) {
    next = next.pauseUntil(
      tryParseDateKey(pause.from)!,
      tryParseDateKey(pause.to)!,
    );
  }
  return next;
}

bool _samePauses(List<HabitPause> a, List<HabitPause> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Gives every habit its missed dates as rest days and re-arms reminders.
/// The card's window is checked again against the latest checks and plans,
/// so a card that stayed on screen cannot turn a day kept a moment ago into
/// rest. Returns only the days added by this operation for Undo.
Future<Map<String, List<String>>> habitRestMissedDays(
  NexModuleStore store,
  AppLocalizations l10n,
  HabitReturn info, {
  DateTime? now,
}) async {
  final from = tryParseDateKey(info.fromKey);
  final to = tryParseDateKey(info.toKey);
  if (from == null || to == null) return const {};
  final latest = habitReturnAfter(
    habits: (await store.list('habit')).map(Habit.fromRecord).toList(),
    checks: (await store.list('check')).map(HabitCheck.fromRecord).toList(),
    lastSeen: dateKeyOf(DateTime.utc(from.year, from.month, from.day - 1)),
    today: DateTime.utc(to.year, to.month, to.day + 1),
    firstDay: readFirstDay(await store.get('settings', 'week')),
  );
  if (latest == null) return const {};
  final added = <String, List<String>>{};
  final updated = <Habit>[];
  try {
    for (final entry in latest.missedDays.entries) {
      final body = await store.get('habit', entry.key);
      if (body == null) continue;
      final habit = Habit.fromBody(entry.key, body);
      if (habit.archived) continue;
      final dates = [
        for (final key in entry.value)
          if (!habit.pauses.any((pause) => pause.contains(key))) key,
      ];
      if (dates.isEmpty) continue;
      final next = habitPauseMissedDays(habit, dates);
      added[entry.key] = List.unmodifiable(dates);
      await store.put('habit', entry.key, _withRestPauses(body, next.pauses));
      updated.add(next);
    }
  } catch (_) {
    await habitUndoReturnRest(store, l10n, added, now: now);
    rethrow;
  }
  for (final habit in updated) {
    try {
      await habitArmReminder(store, l10n, habit, now: now);
    } catch (_) {
      // The record is saved; the reminder catches up on the next start.
    }
  }
  return added;
}

Map<String, Object?> _withRestPauses(
  Map<String, Object?> body,
  List<HabitPause> pauses,
) {
  final next = {...body};
  if (pauses.isEmpty) {
    next.remove('pauses');
  } else {
    next['pauses'] = [for (final pause in pauses) pause.toJson()];
  }
  return next;
}

String _offsetRestDay(String key, int days) =>
    dateKeyOf(tryParseDateKey(key)!.add(Duration(days: days)));

/// Subtracts this operation's days from the live ranges, even if a later
/// rest touched the old range and the model merged them.
List<HabitPause> _withoutRestDays(List<HabitPause> pauses, List<String> dates) {
  final excluded = dates.toSet().toList()..sort();
  final kept = <HabitPause>[];
  for (final pause in pauses) {
    var from = pause.from;
    for (final key in excluded) {
      if (key.compareTo(from) < 0) continue;
      if (key.compareTo(pause.to) > 0) break;
      if (from != key) {
        kept.add(HabitPause(from: from, to: _offsetRestDay(key, -1)));
      }
      from = _offsetRestDay(key, 1);
    }
    if (from.compareTo(pause.to) <= 0) {
      kept.add(HabitPause(from: from, to: pause.to));
    }
  }
  return kept;
}

/// Undo only the rest days this receipt added. Keep later edits and
/// unrelated rests, and never recreate a habit that was deleted.
Future<void> habitUndoReturnRest(
  NexModuleStore store,
  AppLocalizations l10n,
  Map<String, List<String>> added, {
  DateTime? now,
}) async {
  for (final entry in added.entries) {
    final body = await store.get('habit', entry.key);
    if (body == null) continue;
    final habit = Habit.fromBody(entry.key, body);
    final pauses = _withoutRestDays(habit.pauses, entry.value);
    if (_samePauses(habit.pauses, pauses)) continue;
    final next = _withRestPauses(body, pauses);
    await store.put('habit', entry.key, next);
    try {
      await habitArmReminder(
        store,
        l10n,
        Habit.fromBody(entry.key, next),
        now: now,
      );
    } catch (_) {
      // The record is back; the reminder catches up on the next start.
    }
  }
}

/// The gentle welcome-back card on Today, wired to the rest and fresh-start
/// actions. It owns its busy state and receipt, so the screen only places it.
class HabitReturnSection extends StatefulWidget {
  const HabitReturnSection({
    super.key,
    required this.store,
    required this.info,
    required this.onRestDone,
    required this.onFresh,
  });

  final NexModuleStore store;
  final HabitReturn info;
  final VoidCallback onRestDone;
  final VoidCallback onFresh;

  @override
  State<HabitReturnSection> createState() => _HabitReturnSectionState();
}

class _HabitReturnSectionState extends State<HabitReturnSection> {
  bool _busy = false;

  Future<void> _rest() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = NexBannerHost.of(context);
    final l10n = AppLocalizations.of(context);
    final undoLabel = l10n.undo;
    final restedMessage = habitsStrings(context, 'returnRested');
    final failedMessage = habitsStrings(context, 'saveError');
    try {
      final added = await habitRestMissedDays(widget.store, l10n, widget.info);
      if (mounted) setState(() => _busy = false);
      widget.onRestDone();
      if (added.isEmpty) return;
      showHabitLogReceipt(
        messenger,
        message: restedMessage,
        undoLabel: undoLabel,
        failedMessage: failedMessage,
        undo: () => habitUndoReturnRest(widget.store, l10n, added),
      );
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      messenger?.show(kind: NexBannerKind.failed, message: failedMessage);
    }
  }

  @override
  Widget build(BuildContext context) => HabitReturnCard(
    days: widget.info.awayDays,
    busy: _busy,
    onRest: () => unawaited(_rest()),
    onFresh: widget.onFresh,
  );
}

/// The gentle welcome-back card after a few days away: no missed-day blame,
/// one tap to make the missed days rest days, or to begin again today.
class HabitReturnCard extends StatelessWidget {
  const HabitReturnCard({
    super.key,
    required this.days,
    required this.busy,
    required this.onRest,
    required this.onFresh,
  });

  final int days;
  final bool busy;
  final VoidCallback onRest;
  final VoidCallback onFresh;

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexPanel(
      key: const ValueKey('habits-return-card'),
      icon: Icons.waving_hand_outlined,
      title: strings(context, 'returnTitle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            strings(context, 'returnBody', {'n': days}),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.tonalIcon(
            key: const ValueKey('habits-return-rest'),
            onPressed: busy ? null : onRest,
            icon: const Icon(Icons.bedtime_outlined),
            label: Text(strings(context, 'returnRest')),
          ),
          const SizedBox(height: NexSpacing.xs),
          TextButton(
            key: const ValueKey('habits-return-fresh'),
            onPressed: busy ? null : onFresh,
            child: Text(strings(context, 'returnFresh')),
          ),
        ],
      ),
    );
  }
}
