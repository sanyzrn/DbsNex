import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_math.dart';
import 'habit_model.dart';
import 'habit_notes.dart';
import 'module.dart';

/// What the Insights tab says about a person's habits — every number local,
/// from the same standings the rest of the screen shows.
class HabitInsights {
  const HabitInsights({
    required this.activeCount,
    required this.dueToday,
    required this.doneToday,
    required this.totalDone,
    required this.checksThisWeek,
    required this.checksLastWeek,
    required this.last14Counts,
    required this.days14,
    required this.bestWeekday,
    required this.bestWeekdayCount,
    required this.rates,
    required this.streaks,
    this.mostConsistentId,
    this.attentionId,
  });

  final int activeCount;
  final int dueToday;
  final int doneToday;

  /// Completed habit-days across active habits.
  final int totalDone;
  final int checksThisWeek;
  final int checksLastWeek;

  /// The last fourteen civil days, oldest first.
  final List<DateTime> days14;
  final List<int> last14Counts;

  /// Two-week bars, oldest first (same as [last14Counts], named for charts).
  List<int> get last14 => last14Counts;

  /// Dart weekday 1–7 of the most-kept day, or null when there is no data.
  final int? bestWeekday;
  final int bestWeekdayCount;

  /// 30-day (or 12-week) completion rate of each active habit, by id.
  final Map<String, HabitRate> rates;

  /// Current streak of each active habit, by id.
  final Map<String, int> streaks;

  final String? mostConsistentId;
  final String? attentionId;

  int get averageRate {
    final values = [
      for (final rate in rates.values)
        if (rate.possible > 0) rate.percent,
    ];
    if (values.isEmpty) return 0;
    return (values.reduce((a, b) => a + b) / values.length).round();
  }
}

HabitInsights buildHabitInsights({
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required DateTime now,
  required int firstDay,
}) {
  final active = habits.where((h) => !h.archived).toList();
  final byHabit = <String, List<HabitCheck>>{};
  for (final check in checks) {
    byHabit.putIfAbsent(check.habitId, () => []).add(check);
  }
  final todayUtc = DateTime.utc(now.year, now.month, now.day);
  final thisWeek = HabitMath.weekStartOf(todayUtc, firstDay: firstDay);
  final lastWeek = thisWeek.subtract(const Duration(days: 7));
  final days14 = [
    for (var i = 13; i >= 0; i--) todayUtc.subtract(Duration(days: i)),
  ];
  final day14Index = <DateTime, int>{
    for (final (i, day) in days14.indexed) day: i,
  };
  final counts14 = List<int>.filled(14, 0);
  final weekdayCounts = List<int>.filled(8, 0);
  final rates = <String, HabitRate>{};
  final streaks = <String, int>{};
  var dueToday = 0;
  var doneToday = 0;
  var totalDone = 0;
  var weekCount = 0;
  var lastWeekCount = 0;
  String? mostConsistent;
  String? attention;
  var mostPct = -1;
  var attentionPct = 101;

  for (final habit in active) {
    final mine = byHabit[habit.id] ?? const <HabitCheck>[];
    final standing = HabitMath.fromChecks(habit, mine, now, firstDay: firstDay);
    streaks[habit.id] = standing.streak;
    totalDone += standing.total;
    if (standing.dueToday &&
        !(habit.weekly && standing.weekCount >= habit.target)) {
      dueToday++;
    }
    if (standing.todayDone) doneToday++;

    final logged = HabitMath.loggedDays(habit, mine, now);
    final amounts = {
      for (final entry in logged.entries) dateKeyOf(entry.key): entry.value,
    };
    final rate = habit.weekly
        ? HabitMath.weeklyRate(
            habit,
            amounts.keys,
            now,
            firstDay: firstDay,
            amounts: amounts,
          )
        : HabitMath.dailyRate(habit, amounts.keys, now, 30, amounts: amounts);
    rates[habit.id] = rate;
    if (rate.possible > 0) {
      if (rate.percent > mostPct) {
        mostPct = rate.percent;
        mostConsistent = habit.id;
      }
      if (rate.percent < attentionPct) {
        attentionPct = rate.percent;
        attention = habit.id;
      }
    }
    for (final entry in logged.entries) {
      if (entry.value < habit.goal) continue;
      final day = entry.key;
      if (day.isAfter(todayUtc)) continue;
      final week = HabitMath.weekStartOf(day, firstDay: firstDay);
      if (week == thisWeek) weekCount++;
      if (week == lastWeek) lastWeekCount++;
      if (day14Index[day] case final index?) counts14[index]++;
      weekdayCounts[day.weekday]++;
    }
  }

  int? bestWeekday;
  var bestCount = 0;
  for (var day = 1; day <= 7; day++) {
    if (weekdayCounts[day] > bestCount) {
      bestCount = weekdayCounts[day];
      bestWeekday = day;
    }
  }
  // One clear winner for "needs a nudge": only when there is more than one
  // habit with a rate and its rate is lower than the most consistent one.
  if (mostConsistent != null &&
      attention == mostConsistent &&
      mostPct >= attentionPct) {
    attention = null;
  }

  return HabitInsights(
    activeCount: active.length,
    dueToday: dueToday,
    doneToday: doneToday,
    totalDone: totalDone,
    checksThisWeek: weekCount,
    checksLastWeek: lastWeekCount,
    days14: days14,
    last14Counts: counts14,
    bestWeekday: bestWeekday,
    bestWeekdayCount: bestCount,
    rates: rates,
    streaks: streaks,
    mostConsistentId: mostPct < 0 ? null : mostConsistent,
    attentionId: attention,
  );
}

/// A plain-text summary the person can copy or share. Text only, built on
/// the phone from their own records; nothing leaves until they share it.
String habitSummaryText(
  BuildContext context, {
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required DateTime now,
  required int firstDay,
}) {
  final strings = habitsStrings;
  final insights = buildHabitInsights(
    habits: habits,
    checks: checks,
    now: now,
    firstDay: firstDay,
  );
  final lines = <String>[
    strings(context, 'summaryTitle'),
    strings(context, 'summaryToday', {
      'done': insights.doneToday,
      'total': insights.dueToday,
    }),
    strings(context, 'summaryWeek', {'n': insights.checksThisWeek}),
  ];
  final active = habits.where((h) => !h.archived).toList()
    ..sort(
      (a, b) => (insights.rates[b.id]?.percent ?? 0).compareTo(
        insights.rates[a.id]?.percent ?? 0,
      ),
    );
  for (final habit in active.take(8)) {
    final name = habit.name.trim().isEmpty
        ? strings(context, 'untitled')
        : habit.name.trim();
    final pct = insights.rates[habit.id]?.percent ?? 0;
    final streak = insights.streaks[habit.id] ?? 0;
    lines.add(
      strings(context, 'summaryLine', {
        'name': name,
        'streak': streak,
        'pct': pct,
      }),
    );
  }
  return lines.join('\n');
}

String _csvCell(Object? value) {
  var text = '${value ?? ''}';
  // The spreadsheet must read user-written values as text, never formulas.
  if (value is String &&
      (RegExp(r'^[=+@\-＝＋＠－]').hasMatch(text.trimLeft()) ||
          RegExp(r'^[\t\r\n]').hasMatch(text))) {
    text = "'$text";
  }
  if (text.contains(RegExp(r'[",\n\r]'))) {
    text = '"${text.replaceAll('"', '""')}"';
  }
  return text;
}

/// Every check-in as a CSV table: habit, date, done, amount, goal, unit,
/// note, photo, at. UTF-8 with a BOM so spreadsheet apps read Persian names.
String habitExportCsv({
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required List<HabitDayNote> notes,
}) {
  final byId = {for (final habit in habits) habit.id: habit};
  final noteByKey = {
    for (final note in notes)
      HabitDayNote.idFor(note.habitId, note.dateKey): note,
  };
  final rows = <List<Object?>>[
    [
      'habit',
      'habit_id',
      'date',
      'archived',
      'schedule',
      'unit',
      'goal',
      'amount',
      'done',
      'note',
      'photo',
      'logged_at',
    ],
  ];
  final seen = <String>{};
  for (final check in checks) {
    final habit = byId[check.habitId];
    if (habit == null || tryParseDateKey(check.dateKey) == null) continue;
    final key = HabitDayNote.idFor(check.habitId, check.dateKey);
    seen.add(key);
    final note = noteByKey[key];
    final progress = check.progressFor(habit.goal);
    rows.add([
      habit.name,
      habit.id,
      check.dateKey,
      habit.archived ? 'yes' : 'no',
      habit.plan.name,
      habit.unit,
      habit.goal,
      check.amount ?? habit.goal,
      progress >= habit.goal ? 'yes' : 'no',
      note?.note ?? '',
      note?.photo ?? '',
      check.at.toIso8601String(),
    ]);
  }
  for (final note in notes) {
    if (byId[note.habitId] == null) continue;
    final key = HabitDayNote.idFor(note.habitId, note.dateKey);
    if (!seen.add(key)) continue;
    final habit = byId[note.habitId]!;
    rows.add([
      habit.name,
      habit.id,
      note.dateKey,
      habit.archived ? 'yes' : 'no',
      habit.plan.name,
      habit.unit,
      habit.goal,
      '',
      'no',
      note.note,
      note.photo,
      note.at.toIso8601String(),
    ]);
  }
  final buffer = StringBuffer('\uFEFF');
  for (final row in rows) {
    buffer.writeln(row.map(_csvCell).join(','));
  }
  return buffer.toString();
}

/// The module's own records as readable JSON: habits, check-ins, day notes
/// and earned badges. No reminder alarms, no other module's data.
String habitExportJson({
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required List<HabitDayNote> notes,
  required Iterable<ModuleRecord> badges,
  required DateTime now,
}) {
  final data = <String, Object?>{
    'app': 'Nex',
    'module': 'habits',
    'version': 1,
    'exportedAt': now.toIso8601String(),
    'habits': [
      for (final habit in habits) {'id': habit.id, ...habit.toJson()},
    ],
    'checks': [
      for (final check in checks) {'id': check.id, ...check.toJson()},
    ],
    'dayNotes': [
      for (final note in notes)
        {
          'id': HabitDayNote.idFor(note.habitId, note.dateKey),
          ...note.toJson(),
        },
    ],
    'badges': [
      for (final badge in badges)
        if (badge.kind == 'badge') {'id': badge.id, ...badge.body},
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(data);
}
