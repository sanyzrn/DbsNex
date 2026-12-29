import 'package:nex_client/modules/module_api.dart';

import 'habit_math.dart';
import 'habit_model.dart';
import 'module.dart' show habitsStrings;
import 'week_settings.dart';

/// Habits in the shared shape (2.8.5), and its glance.
///
/// What falls due is a habit still to do today. A day gone by is not owed —
/// a missed day costs nothing here — so only today is ever given.
class HabitsShared {
  const HabitsShared(this.habits, this.checks, {required this.firstDay});

  final List<Habit> habits;
  final List<HabitCheck> checks;
  final int firstDay;

  static Future<HabitsShared> load(NexModuleStore store) async => HabitsShared(
    (await store.list('habit')).map(Habit.fromRecord).toList(),
    (await store.list('check')).map(HabitCheck.fromRecord).toList(),
    firstDay: readFirstDay(await store.get('settings', 'week')),
  );

  ({List<Habit> left, List<Habit> done}) today(DateTime now) {
    // One bucket per habit, built in a single pass: `fromChecks` reads only
    // its own habit's check-ins, and the filter below used to walk every
    // check for every habit — the whole history again for each one — which
    // made today's list cost habits × check-ins on every load (the dates
    // card, the pinned glance, this module's own screens).
    final byHabit = <String, List<HabitCheck>>{};
    for (final check in checks) {
      byHabit.putIfAbsent(check.habitId, () => []).add(check);
    }
    final left = <Habit>[], done = <Habit>[];
    for (final habit in habits.where((h) => !h.archived)) {
      final s = HabitMath.fromChecks(
        habit,
        byHabit[habit.id] ?? const [],
        now,
        firstDay: firstDay,
      );
      if (s.todayDone) {
        done.add(habit);
      } else if (s.dueToday && !(habit.weekly && s.weekCount >= habit.target)) {
        left.add(habit);
      }
    }
    return (left: left, done: done);
  }

  /// Everything this module has falling due between [from] and [to]: the
  /// habits left today, when today is in the range.
  List<ModuleDue> duesBetween(DateTime from, DateTime to, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final day = DateTime(at.year, at.month, at.day);
    if (day.isBefore(DateTime(from.year, from.month, from.day)) ||
        day.isAfter(to)) {
      return const [];
    }
    return [
      for (final habit in today(at).left)
        ModuleDue(
          id: 'habit:${habit.id}:${day.toIso8601String().substring(0, 10)}',
          recordKind: 'habit',
          recordId: habit.id,
          at: day,
          title: habit.name,
          kind: 'habit',
        ),
    ];
  }

  /// Calendar history is made of check-ins. A later schedule edit cannot
  /// manufacture past tasks. A weekly goal has no fixed future dates.
  List<ModuleDue> monthDues(DateTime from, DateTime to, DateTime now) {
    final first = DateTime.utc(from.year, from.month, from.day);
    final last = DateTime.utc(to.year, to.month, to.day);
    final today = DateTime.utc(now.year, now.month, now.day);
    final week = HabitMath.weekStartOf(today, firstDay: firstDay);
    final byHabit = <String, List<HabitCheck>>{};
    for (final check in checks) {
      (byHabit[check.habitId] ??= []).add(check);
    }
    final result = <ModuleDue>[];
    for (final habit in habits) {
      final logs = HabitMath.loggedDays(
        habit,
        byHabit[habit.id] ?? const [],
        today,
      );
      final weeklyMet =
          habit.weekly &&
          logs.entries
                  .where((e) => !e.key.isBefore(week) && e.value >= habit.goal)
                  .length >=
              habit.target;
      final created = habit.createdAt;
      final start = DateTime.utc(created.year, created.month, created.day);
      for (
        var day = first;
        !day.isAfter(last);
        day = day.add(const Duration(days: 1))
      ) {
        final amount = logs[day] ?? 0;
        if (amount == 0) {
          if (habit.archived || day.isBefore(today) || day.isBefore(start)) {
            continue;
          }
          if (habit.weekly && (day != today || weeklyMet)) continue;
          if (!HabitMath.dueOn(habit, day)) continue;
        }
        result.add(
          ModuleDue(
            id: 'habit:${habit.id}:${dateKeyOf(day)}',
            recordKind: 'habit',
            recordId: habit.id,
            kind: 'habit',
            at: DateTime(day.year, day.month, day.day),
            title: habit.name,
            done: amount >= habit.goal,
            passes: true,
          ),
        );
      }
    }
    return result;
  }

  /// One line about [record], in the person's own words; null to keep it out.
  static ModuleSummary? summarize(ModuleRecord record) {
    if (record.kind != 'habit') return null;
    final habit = Habit.fromRecord(record);
    if (habit.name.trim().isEmpty || habit.archived) return null;
    return ModuleSummary(title: habit.name.trim());
  }
}

/// The pinned tile and quick view of Habits (2.8.5): done out of today's on
/// the tile, with a ring; each habit's state today in the quick view.
Future<ModuleGlance?> habitsGlance(
  NexModuleStore store,
  AppLocalizations l10n,
  DateTime now,
) async {
  String t(String key, [Map<String, Object?> args = const {}]) =>
      habitsStrings.text(l10n, key, args);
  final shared = await HabitsShared.load(store);
  if (shared.habits.every((h) => h.archived)) {
    return ModuleGlance(headline: l10n.pinHabitsEmpty);
  }
  final (:left, :done) = shared.today(now);
  final total = left.length + done.length;
  if (total == 0) return ModuleGlance(headline: l10n.pinHabitsRest);
  return ModuleGlance(
    headline: l10n.pinHabitsProgress(done.length, total),
    detail: left.isEmpty ? l10n.pinHabitsRest : l10n.pinHabitsLeft(left.length),
    progress: done.length / total,
    facts: [
      for (final habit in left) ModuleGlanceFact(habit.name, t('glanceLeft')),
      for (final habit in done)
        ModuleGlanceFact(habit.name, t('glanceDone'), strong: true),
    ],
  );
}

/// How a combined line of [habitsHomeDues] reads, in the page's language.
String? habitsDueLabel(AppLocalizations l10n, String kind) {
  if (!kind.startsWith('habits-today:')) return null;
  final n = int.tryParse(kind.substring('habits-today:'.length)) ?? 0;
  return habitsStrings.text(l10n, 'briefLeft', {'n': n});
}

/// On the home screen, today's habits are one line (2.8.5): «3 habits left
/// for today», not a line each.
Future<List<ModuleDue>> habitsHomeDues(
  NexModuleStore store,
  DateTime from,
  DateTime to, {
  DateTime? now,
}) async {
  final left = (await HabitsShared.load(store)).duesBetween(from, to, now: now);
  if (left.isEmpty) return const [];
  return [
    ModuleDue(
      id: 'habits:${left.first.at.toIso8601String().substring(0, 10)}',
      recordKind: 'habit',
      recordId: left.first.recordId,
      at: left.first.at,
      // One habit by its name; more as a count, said by [habitsDueLabel] in
      // the page's language.
      title: left.length == 1 ? left.first.title : '',
      kind: left.length == 1 ? 'habit' : 'habits-today:${left.length}',
    ),
  ];
}
