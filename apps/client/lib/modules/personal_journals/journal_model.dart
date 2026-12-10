import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

// --- The journals' own readings — pure, so the home, the review, the
// search and the tests can never disagree about what a page says ----------

/// A page's tags, as the person wrote them: one line of words separated by
/// commas — Latin, Persian or the «،» the Persian keyboard writes — each
/// kept as its own word. Empty tags stay empty; nothing is invented.
List<String> journalTagsOf(Map<String, Object?> body) => [
  for (final tag in notebookText(body['tags']).split(RegExp(r'[,،;؛\n]')))
    if (tag.trim().isNotEmpty) tag.trim(),
];

/// The tags of every page, counted: the spelling each key was first kept
/// in, the count of every spelling of it — a person writes «family» and
/// «Family» and both are one tag, the way search reads them.
List<({String tag, int count})> journalTagCounts(List<ModuleRecord> records) {
  final counts = <String, int>{};
  final spelling = <String, String>{};
  for (final record in records) {
    if (record.body['archived'] == true) continue;
    final seen = <String>{};
    for (final tag in journalTagsOf(record.body)) {
      final key = nexSearchFold(tag).toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      counts[key] = (counts[key] ?? 0) + 1;
      spelling.putIfAbsent(key, () => tag);
    }
  }
  return [
    for (final entry in counts.entries)
      (tag: spelling[entry.key] ?? entry.key, count: entry.value),
  ]..sort((a, b) {
    final byCount = b.count.compareTo(a.count);
    return byCount != 0
        ? byCount
        : notebookNameSortKey(a.tag).compareTo(notebookNameSortKey(b.tag));
  });
}

/// Whether a page wears [tag], whatever way it was spelled.
bool journalHasTag(Map<String, Object?> body, String tag) {
  final key = nexSearchFold(tag).toLowerCase();
  return journalTagsOf(body)
      .any((worn) => nexSearchFold(worn).toLowerCase() == key);
}

/// A page's mood, as a level 1–5 — the option key's own place in the five
/// ways a day felt. Null when the page keeps no mood; a state the five do
/// not name is nobody's level. A page nobody passed reads as no mood.
int? journalMoodLevel(Map<String, Object?>? body) =>
    _journalLevel(body?['mood'], journalMoodOptions);

int? journalEnergyLevel(Map<String, Object?>? body) =>
    _journalLevel(body?['energy'], journalEnergyOptions);

int? _journalLevel(Object? value, List<NotebookOption> options) {
  final key = notebookText(value);
  if (key.isEmpty) return null;
  final index = options.indexWhere((option) => option.key == key);
  return index < 0 ? null : index + 1;
}

/// The day a page belongs to — the notebook's own date, whatever notebook
/// it came from, with the `date` every journal keeps as the way back for a
/// page whose notebook has been made the person's own.
DateTime? journalEntryDay(
  NotebookTemplate? template,
  Map<String, Object?> body,
) => notebookDay(
  template == null ? body['date'] : body[template.dateKey ?? 'date'],
);

/// The day a week begins on the calendar [solar] reads — Saturday where the
/// solar calendar is read, Monday elsewhere — the same week the shared
/// home-care strip and the journal list keep.
DateTime journalWeekStart(DateTime day, {required bool solar}) {
  final start = solar ? DateTime.saturday : DateTime.monday;
  return DateTime(day.year, day.month, day.day - (day.weekday - start) % 7);
}

/// The pages of one day, newest written first — every journal's own, the
/// day gathered in one place the way the person lived it.
List<ModuleRecord> journalEntriesOfDay(
  List<ModuleRecord> records,
  List<NotebookTemplate> templates,
  DateTime day,
) {
  final byKey = {for (final template in templates) template.key: template};
  return [
    for (final record in records)
      if (record.body['archived'] != true &&
          journalEntryDay(
                byKey[record.body['template']],
                record.body,
              )?.isAtSameMomentAs(day) ==
              true)
        record,
  ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
}

/// The journaling streak: days in a row, counting back from today, that
/// hold a page — a streak stays alive with yesterday's page too, because a
/// day is not over until it is. The count is days written, not pages: a
/// morning and an evening of one day are one day of the streak.
int journalStreak(
  List<ModuleRecord> records,
  List<NotebookTemplate> templates,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final days = <String>{};
  final byKey = {for (final template in templates) template.key: template};
  for (final record in records) {
    if (record.body['archived'] == true) continue;
    final day = journalEntryDay(byKey[record.body['template']], record.body);
    if (day == null) continue;
    days.add(notebookDateText(day));
  }
  var streak = 0;
  var probe = today;
  // A streak stays alive on yesterday's page alone, because a day is not
  // over until it is: today's page counts today, yesterday's holds the
  // streak where it stood, and a day with no page ends the count wherever
  // it stands.
  if (!days.contains(notebookDateText(probe))) {
    probe = probe.subtract(const Duration(days: 1));
    if (!days.contains(notebookDateText(probe))) return 0;
  }
  while (days.contains(notebookDateText(probe)) && streak < 3650) {
    streak++;
    probe = probe.subtract(const Duration(days: 1));
  }
  return streak;
}

/// The days of one range — a month, or the week a review reads — each
/// marked by the pages it holds: how many, and the mood and energy its
/// pages state, the first that says one winning. A day with pages and no
/// mood keeps its count and no level; a day without pages keeps nothing.
typedef JournalDayMarks = ({
  int entries,
  int? mood,
  int? energy,
  DateTime latest,
});

Map<String, JournalDayMarks> journalRangeMarks(
  List<ModuleRecord> records,
  List<NotebookTemplate> templates,
  DateTime from,
  DateTime to,
) {
  final byKey = {for (final template in templates) template.key: template};
  final first = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  final days = <String, List<ModuleRecord>>{};
  for (final record in records) {
    if (record.body['archived'] == true) continue;
    final day = journalEntryDay(byKey[record.body['template']], record.body);
    if (day == null || day.isBefore(first) || day.isAfter(last)) continue;
    (days[notebookDateText(day)] ??= []).add(record);
  }
  return {
    for (final entry in days.entries)
      entry.key: () {
        final pages = entry.value
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        ModuleRecord? moodPage;
        ModuleRecord? energyPage;
        for (final page in pages) {
          if (moodPage == null && journalMoodLevel(page.body) != null) {
            moodPage = page;
          }
          if (energyPage == null && journalEnergyLevel(page.body) != null) {
            energyPage = page;
          }
        }
        return (
          entries: pages.length,
          mood: journalMoodLevel(moodPage?.body),
          energy: journalEnergyLevel(energyPage?.body),
          latest: pages.first.updatedAt,
        );
      }(),
  };
}

/// One page's own words, as one line — the reading the shared journal rows
/// show, written here from the same keys they read, so a page's notebook
/// made the person's own says itself too. A recap only; it never replaces
/// a field's value.
String journalEcho(NotebookTemplate? template, Map<String, Object?> body) {
  if (template == null) return _journalEchoOfKeys(body);
  for (final key in const [
    'first',
    'memory',
    'story',
    'event',
    'intention',
    'important',
    'feelings',
    'why',
    'title',
    'notes',
  ]) {
    final field = template.fields
        .where((field) => field.key == key)
        .firstOrNull;
    if (field == null || field.hidden) continue;
    final echo = _journalExcerptOf(body[key]);
    if (echo.isNotEmpty) return echo;
  }
  for (final field in template.fields) {
    if (field.input != NotebookInput.notes || field.hidden) continue;
    final echo = _journalExcerptOf(body[field.key]);
    if (echo.isNotEmpty) return echo;
  }
  return '';
}

String _journalEchoOfKeys(Map<String, Object?> body) {
  for (final key in const [
    'first',
    'memory',
    'story',
    'event',
    'intention',
    'important',
    'feelings',
    'why',
    'title',
    'notes',
  ]) {
    final echo = _journalExcerptOf(body[key]);
    if (echo.isNotEmpty) return echo;
  }
  return '';
}

/// One line of prose, cut at a word boundary: a recap whispers.
String _journalExcerptOf(Object? value, {int max = 96}) {
  final clean = notebookText(value).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= max) return clean;
  final cut = clean.substring(0, max);
  final space = cut.lastIndexOf(' ');
  return '${(space > max ~/ 2 ? cut.substring(0, space) : cut).trimRight()}…';
}

/// Every word a page holds, so a search reads everything the person wrote —
/// the same fold the shared list searches with, gathered here for the
/// journals' own search over all their notebooks at once.
Iterable<String> journalSearchable(Object? value) sync* {
  if (value is String) yield value;
  if (value is List) {
    for (final entry in value) {
      yield* journalSearchable(entry);
    }
  }
  if (value is Map) {
    for (final entry in value.entries) {
      if (!const {'template', 'id'}.contains(entry.key)) {
        yield* journalSearchable(entry.value);
      }
    }
  }
}

/// A period's review — a week or a month of a person's own pages, as the
/// sentences and figures a review states: how many pages and how many days
/// they covered, the average mood and energy of the days that said one,
/// the tags that came up, and the pages with the most to say. Every number
/// comes from the pages themselves; a period without mood is not given
/// one.
typedef JournalReview = ({
  int entries,
  int days,
  double? mood,
  double? energy,
  List<({String tag, int count})> tags,
  List<ModuleRecord> highlights,
});

JournalReview journalReview(
  List<ModuleRecord> records,
  List<NotebookTemplate> templates,
  DateTime from,
  DateTime to,
) {
  final byKey = {for (final template in templates) template.key: template};
  final first = DateTime(from.year, from.month, from.day);
  final last = DateTime(to.year, to.month, to.day);
  final pages = <ModuleRecord>[];
  final moods = <double>[];
  final energies = <double>[];
  final tagCounts = <String, int>{};
  final spellings = <String, String>{};
  final days = <String>{};
  for (final record in records) {
    if (record.body['archived'] == true) continue;
    final day = journalEntryDay(byKey[record.body['template']], record.body);
    if (day == null || day.isBefore(first) || day.isAfter(last)) continue;
    pages.add(record);
    days.add(notebookDateText(day));
    final mood = journalMoodLevel(record.body);
    if (mood != null) moods.add(mood.toDouble());
    final energy = journalEnergyLevel(record.body);
    if (energy != null) energies.add(energy.toDouble());
    final seen = <String>{};
    for (final tag in journalTagsOf(record.body)) {
      final key = nexSearchFold(tag).toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      tagCounts[key] = (tagCounts[key] ?? 0) + 1;
      spellings.putIfAbsent(key, () => tag);
    }
  }
  double? average(List<double> values) =>
      values.isEmpty ? null : values.reduce((a, b) => a + b) / values.length;
  final highlights = [...pages]
    ..sort((a, b) {
      final left = journalEcho(byKey[a.body['template']], a.body).length;
      final right = journalEcho(byKey[b.body['template']], b.body).length;
      final byLength = right.compareTo(left);
      return byLength != 0 ? byLength : b.updatedAt.compareTo(a.updatedAt);
    });
  return (
    entries: pages.length,
    days: days.length,
    mood: average(moods),
    energy: average(energies),
    tags:
        [
          for (final entry in tagCounts.entries)
            (tag: spellings[entry.key] ?? entry.key, count: entry.value),
        ]..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0
              ? byCount
              : notebookNameSortKey(a.tag)
                    .compareTo(notebookNameSortKey(b.tag));
        }),
    highlights: highlights.take(3).toList(),
  );
}

/// The colour a level reads as, on the calendar and the legend alike: a
/// rough day says itself at once, and the better a day was the fuller its
/// colour — the module's own hue, the same one its tiles and marks carry.
Color journalLevelColor(int? level, Color accent, ColorScheme scheme) =>
    switch (level) {
      1 => scheme.errorContainer,
      2 => accent.withValues(alpha: 0.18),
      3 => accent.withValues(alpha: 0.38),
      4 => accent.withValues(alpha: 0.62),
      5 => accent,
      _ => scheme.surfaceContainerHighest,
    };

/// The mark a reading carries: a mood wears its own face, an energy the
/// bolt that says it.
IconData journalReadingIcon({required bool energy}) =>
    energy ? Icons.bolt_outlined : Icons.mood_outlined;

/// The daily reflection prompts, one for each day of a fortnight, in both
/// languages — a small question, never an assignment, offered to a blank
/// page the way the journals' own quiet words are.
const journalPrompts = <(String, String)>[
  ('What made today feel lighter?', 'چه چیزی امروز را سبک‌تر کرد؟'),
  ('A moment you want to remember.', 'لحظه‌ای که می‌خواهی یادت بماند.'),
  ('What are you grateful for right now?', 'الان بابت چه چیزی قدردان هستی؟'),
  ('One thing you learned today.', 'یک چیز که امروز یاد گرفتی.'),
  ('Who made your day better?', 'چه کسی روزت را بهتر کرد؟'),
  ('Something you let go of.', 'چیزی که رهایش کردی.'),
  ('A small win worth noting.', 'یک موفقیت کوچک که ارزش یادداشت دارد.'),
  ('What drained you today?', 'چه چیزی امروز انرژی‌ات را گرفت؟'),
  ('A place you felt calm.', 'جایی که آرامش را حس کردی.'),
  ('One thing to try tomorrow.', 'یک چیز برای امتحان فردا.'),
  ('A line worth keeping.', 'جمله‌ای که ارزش نگه‌داشتن دارد.'),
  ('What surprised you?', 'چه چیزی غافلگیرت کرد؟'),
  ('Three words for today.', 'سه کلمه برای امروز.'),
  ('What would make tomorrow kind?', 'چه چیزی فردا را مهربان می‌کند؟'),
];

/// Today's prompt — the same question all day, a new one with tomorrow.
({String en, String fa}) journalPromptOf(DateTime day) {
  final prompt =
      journalPrompts[day.difference(DateTime(day.year)).inDays %
          journalPrompts.length];
  return (en: prompt.$1, fa: prompt.$2);
}
