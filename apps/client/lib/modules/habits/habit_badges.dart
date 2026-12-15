import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_math.dart';
import 'habit_model.dart';

/// Achievements a person earns by keeping their habits. A badge is computed
/// from the same honest standing the screens show (streaks count completions,
/// a rest or a forgiven day never breaks them) and recorded once unlocked so
/// it stays earned — with the day it opened — even if a habit changes later.
const habitBadgeKind = 'badge';

class HabitBadgeDef {
  const HabitBadgeDef({
    required this.key,
    required this.nameKey,
    required this.howKey,
    required this.icon,
    required this.target,
    this.weeklyTarget,
  });

  final String key;
  final String nameKey;
  final String howKey;
  final IconData icon;
  final int target;
  final int? weeklyTarget;

  int targetFor(Habit? habit) =>
      habit != null && habit.weekly ? (weeklyTarget ?? target) : target;
}

const habitPerHabitBadges = <HabitBadgeDef>[
  HabitBadgeDef(
    key: 'first',
    nameKey: 'badgeFirst',
    howKey: 'badgeFirstHow',
    icon: Icons.directions_walk_rounded,
    target: 1,
  ),
  HabitBadgeDef(
    key: 'streak3',
    nameKey: 'badgeStreak3',
    howKey: 'badgeStreak3How',
    icon: Icons.looks_3_rounded,
    target: 3,
    weeklyTarget: 2,
  ),
  HabitBadgeDef(
    key: 'streak7',
    nameKey: 'badgeStreak7',
    howKey: 'badgeStreak7How',
    icon: Icons.local_fire_department_rounded,
    target: 7,
    weeklyTarget: 4,
  ),
  HabitBadgeDef(
    key: 'streak30',
    nameKey: 'badgeStreak30',
    howKey: 'badgeStreak30How',
    icon: Icons.military_tech_rounded,
    target: 30,
    weeklyTarget: 12,
  ),
  HabitBadgeDef(
    key: 'century',
    nameKey: 'badgeCentury',
    howKey: 'badgeCenturyHow',
    icon: Icons.workspace_premium_rounded,
    target: 100,
  ),
];

const habitGlobalBadges = <HabitBadgeDef>[
  HabitBadgeDef(
    key: 'allToday',
    nameKey: 'badgeAllToday',
    howKey: 'badgeAllTodayHow',
    icon: Icons.wb_sunny_rounded,
    target: 1,
  ),
  HabitBadgeDef(
    key: 'checks10',
    nameKey: 'badgeTotal10',
    howKey: 'badgeTotal10How',
    icon: Icons.stars_rounded,
    target: 10,
  ),
  HabitBadgeDef(
    key: 'checks50',
    nameKey: 'badgeTotal50',
    howKey: 'badgeTotal50How',
    icon: Icons.auto_awesome_rounded,
    target: 50,
  ),
  HabitBadgeDef(
    key: 'checks100',
    nameKey: 'badgeTotal100',
    howKey: 'badgeTotal100How',
    icon: Icons.emoji_events_rounded,
    target: 100,
  ),
  HabitBadgeDef(
    key: 'checks365',
    nameKey: 'badgeTotal365',
    howKey: 'badgeTotal365How',
    icon: Icons.calendar_month_rounded,
    target: 365,
  ),
];

/// One badge as it stands for a person right now.
class HabitBadgeStatus {
  const HabitBadgeStatus({
    required this.id,
    required this.def,
    required this.habitId,
    required this.habitName,
    required this.unlocked,
    required this.current,
    required this.target,
    this.unlockedAt,
  });

  /// The record id: `<habit-id>:<key>` or `all:<key>`.
  final String id;
  final HabitBadgeDef def;

  /// Null for the app-wide badges.
  final String? habitId;
  final String habitName;
  final bool unlocked;
  final int current;
  final int target;
  final DateTime? unlockedAt;

  int get shownCurrent => current.clamp(0, target);
}

String habitBadgeId(String? habitId, String key) => '${habitId ?? 'all'}:$key';

/// Every badge for [habits] at [now], with what is unlocked and how far a
/// locked one has come. [unlockedAt] maps badge ids to the day they opened.
List<HabitBadgeStatus> evaluateHabitBadges({
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required DateTime now,
  required int firstDay,
  Map<String, DateTime> unlockedAt = const {},
  bool? allDoneToday,
}) {
  final active = habits.where((h) => !h.archived).toList();
  final byHabit = <String, List<HabitCheck>>{};
  for (final check in checks) {
    byHabit.putIfAbsent(check.habitId, () => []).add(check);
  }
  final standings = <String, HabitStanding>{};
  for (final habit in active) {
    standings[habit.id] = HabitMath.fromChecks(
      habit,
      byHabit[habit.id] ?? const [],
      now,
      firstDay: firstDay,
    );
  }
  final totalDone = standings.values.fold<int>(0, (sum, s) => sum + s.total);
  final out = <HabitBadgeStatus>[];

  // App-wide badges first.
  var due = 0;
  var done = 0;
  for (final habit in active) {
    final s = standings[habit.id]!;
    final dueNow = s.dueToday && !(habit.weekly && s.weekCount >= habit.target);
    if (dueNow) due++;
    if (s.todayDone) done++;
  }
  final allDone = allDoneToday ?? (due > 0 && done >= due);
  for (final def in habitGlobalBadges) {
    final id = habitBadgeId(null, def.key);
    final current = switch (def.key) {
      'allToday' => allDone ? 1 : 0,
      _ => totalDone,
    };
    final target = def.target;
    final unlocked = unlockedAt.containsKey(id) || current >= target;
    out.add(
      HabitBadgeStatus(
        id: id,
        def: def,
        habitId: null,
        habitName: '',
        unlocked: unlocked,
        current: current,
        target: target,
        unlockedAt: unlockedAt[id],
      ),
    );
  }

  for (final habit in active) {
    final s = standings[habit.id]!;
    for (final def in habitPerHabitBadges) {
      final id = habitBadgeId(habit.id, def.key);
      final target = def.targetFor(habit);
      final current = switch (def.key) {
        'first' || 'century' => s.total,
        _ => s.best,
      };
      final unlocked = unlockedAt.containsKey(id) || current >= target;
      out.add(
        HabitBadgeStatus(
          id: id,
          def: def,
          habitId: habit.id,
          habitName: habit.name,
          unlocked: unlocked,
          current: current,
          target: target,
          unlockedAt: unlockedAt[id],
        ),
      );
    }
  }
  return out;
}

Map<String, DateTime> habitBadgeUnlockTimes(Iterable<ModuleRecord> records) {
  final out = <String, DateTime>{};
  for (final record in records) {
    if (record.kind != habitBadgeKind) continue;
    final at = DateTime.tryParse('${record.body['at'] ?? ''}');
    if (at != null) out[record.id] = at;
  }
  return out;
}

/// Records any badge that is earned and not yet in the store, and returns
/// them (so the screen can say well done). A badge already recorded is never
/// returned again.
Future<List<HabitBadgeStatus>> discoverNewHabitBadges(
  NexModuleStore store, {
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required DateTime now,
  required int firstDay,
  bool? allDoneToday,
}) async {
  final records = await store.list(habitBadgeKind);
  final unlockedAt = habitBadgeUnlockTimes(records);
  final statuses = evaluateHabitBadges(
    habits: habits,
    checks: checks,
    now: now,
    firstDay: firstDay,
    unlockedAt: unlockedAt,
    allDoneToday: allDoneToday,
  );
  final fresh = [
    for (final status in statuses)
      if (status.unlocked && !unlockedAt.containsKey(status.id)) status,
  ];
  for (final status in fresh) {
    await store.put(habitBadgeKind, status.id, {
      'key': status.def.key,
      if (status.habitId != null) 'habit': status.habitId,
      'at': now.toIso8601String(),
    });
  }
  return fresh;
}
