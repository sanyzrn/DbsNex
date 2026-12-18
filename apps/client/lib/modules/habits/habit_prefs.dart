import 'package:nex_client/modules/module_api.dart';

import 'habit_math.dart';
import 'habit_model.dart';

/// The day Today was last opened, kept in kind `settings`, id `visit`, so
/// the welcome-back card knows how long the person was away.
const habitVisitId = 'visit';

String? readHabitLastVisit(Map<String, Object?>? body) {
  final raw = body?['lastSeen'];
  return raw is String && tryParseDateKey(raw) != null ? raw : null;
}

Future<void> saveHabitLastVisit(NexModuleStore store, String dayKey) async {
  final existing = await store.get('settings', habitVisitId);
  await store.put('settings', habitVisitId, {
    ...?existing,
    'v': 1,
    'lastSeen': dayKey,
  });
}

/// How the Manage list and Today order habits (the person's own choice).
enum HabitSort { newest, name, streak, manual }

/// The module's own presentation preferences: how habits are ordered and
/// the order the person arranged by hand. Stored in kind `settings`, id `ui`.
class HabitUiPrefs {
  const HabitUiPrefs({this.sort = HabitSort.newest, this.order = const []});

  final HabitSort sort;

  /// Manual order: habit ids, earliest first. Habits not listed yet follow
  /// in the default order.
  final List<String> order;

  HabitUiPrefs copyWith({HabitSort? sort, List<String>? order}) =>
      HabitUiPrefs(sort: sort ?? this.sort, order: order ?? this.order);
}

HabitSort _readSort(Object? raw) => switch (raw) {
  'name' => HabitSort.name,
  'streak' => HabitSort.streak,
  'manual' => HabitSort.manual,
  _ => HabitSort.newest,
};

HabitUiPrefs readHabitUiPrefs(Map<String, Object?>? body) {
  final rawOrder = body?['order'];
  return HabitUiPrefs(
    sort: _readSort(body?['sort']),
    order: [
      if (rawOrder is List)
        for (final id in rawOrder)
          if (id is String && id.isNotEmpty) id,
    ],
  );
}

Future<HabitUiPrefs> loadHabitUiPrefs(NexModuleStore store) async =>
    readHabitUiPrefs(await store.get('settings', 'ui'));

Future<void> saveHabitUiPrefs(NexModuleStore store, HabitUiPrefs prefs) async {
  final existing = await store.get('settings', 'ui');
  await store.put('settings', 'ui', {
    ...?existing,
    'v': 1,
    'sort': prefs.sort.name,
    'order': prefs.order,
  });
}

/// Orders [habits] for the person: pinned ones first, then by the chosen
/// sort. [standings] is only needed for [HabitSort.streak].
List<Habit> sortHabits(
  Iterable<Habit> habits,
  HabitUiPrefs prefs, {
  Map<String, HabitStanding> standings = const {},
}) {
  final list = habits.toList();
  int rank(Habit h) {
    if (prefs.sort != HabitSort.manual) return 0;
    final at = prefs.order.indexOf(h.id);
    return at < 0 ? prefs.order.length : at;
  }

  int byDefault(Habit a, Habit b) {
    switch (prefs.sort) {
      case HabitSort.newest:
        return newestFirst(a, b);
      case HabitSort.name:
        final an = nexSearchFold(a.name.trim()).toLowerCase();
        final bn = nexSearchFold(b.name.trim()).toLowerCase();
        final byName = an.compareTo(bn);
        return byName != 0 ? byName : newestFirst(a, b);
      case HabitSort.streak:
        final as = standings[a.id]?.streak ?? 0;
        final bs = standings[b.id]?.streak ?? 0;
        final byStreak = bs.compareTo(as);
        if (byStreak != 0) return byStreak;
        final ab = (standings[a.id]?.best ?? 0).compareTo(
          standings[b.id]?.best ?? 0,
        );
        return ab != 0 ? -ab : newestFirst(a, b);
      case HabitSort.manual:
        final byRank = rank(a).compareTo(rank(b));
        return byRank != 0 ? byRank : newestFirst(a, b);
    }
  }

  list.sort((a, b) {
    if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
    return byDefault(a, b);
  });
  return list;
}

/// Filters habits by [query], [tags] and [pinnedOnly]. Search looks in the
/// name, the habit's own note, its unit and its tags.
List<Habit> filterHabits(
  Iterable<Habit> habits, {
  String query = '',
  Set<String> tags = const {},
  bool pinnedOnly = false,
}) {
  final terms = nexSearchFold(query)
      .toLowerCase()
      .trim()
      .split(RegExp(r'\s+'))
      .where((term) => term.isNotEmpty)
      .toList();
  final wantedTags = {for (final tag in tags) nexSearchFold(tag).toLowerCase()};
  return [
    for (final habit in habits)
      if ((!pinnedOnly || habit.pinned) &&
          (wantedTags.isEmpty ||
              habit.tags.any(
                (tag) => wantedTags.contains(nexSearchFold(tag).toLowerCase()),
              )) &&
          terms.every(
            (term) => nexSearchFold(
              '${habit.name} ${habit.note} ${habit.unit} ${habit.tags.join(' ')}',
            ).toLowerCase().contains(term),
          ))
        habit,
  ];
}

/// Every distinct tag on [habits], in the order first seen.
List<String> habitTagCatalog(Iterable<Habit> habits) {
  final seen = <String>{};
  final out = <String>[];
  for (final habit in habits) {
    for (final tag in habit.tags) {
      if (seen.add(nexSearchFold(tag).toLowerCase())) out.add(tag);
    }
  }
  return out;
}
