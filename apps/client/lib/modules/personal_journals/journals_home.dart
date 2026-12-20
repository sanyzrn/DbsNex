import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';
import 'journals_mood_grid.dart';
import 'journals_review.dart';
import 'journals_search.dart';
import 'templates.dart';

export 'journals_mood_grid.dart' show JournalMoodCell, JournalMoodGrid;

/// The journals' own front page: the notebooks themselves first — a shelf
/// of doors, exactly the reading the shared landing always offered — and
/// around them the month as it was felt, the streak the days keep, the
/// tags that come up, and the day's own quiet question. Every figure is
/// read from the pages the shared notebooks keep, and every door opens the
/// shared list and editor; the home only gathers.
class JournalsHome extends StatefulWidget {
  const JournalsHome({super.key, required this.module, required this.store});

  final NotebookShelfModule module;
  final NexModuleStore store;

  @override
  State<JournalsHome> createState() => _JournalsHomeState();
}

class _JournalsHomeState extends State<JournalsHome> {
  late Future<(List<ModuleRecord>, List<NotebookTemplate>)> _data;
  late final StreamSubscription<void> _changes;
  int _monthShift = 0;
  bool _energy = false;

  Future<(List<ModuleRecord>, List<NotebookTemplate>)> _load() async => (
    await widget.store.list('page'),
    await widget.module.effectiveTemplates(widget.store),
  );

  @override
  void initState() {
    super.initState();
    _data = _load();
    // A page or custom journal written while this home is showing is what it
    // rebuilds on, so the shelf, month marks, and streak always stay current.
    _changes = widget.store.changes.listen((_) {
      if (mounted) {
        setState(() {
          _data = _load();
        });
      }
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  NexModuleStrings get _strings => widget.module.strings;

  String _word(
    BuildContext context,
    String key, [
    Map<String, Object?> args = const {},
  ]) => _strings(context, key, args);

  Future<void> _openNotebook(String key) =>
      NotebookShelfModule.pushNotebookPage(
        context,
        widget.module.pagesScreen(widget.store, template: key),
      );

  void _openNotebookEntry(ModuleRecord record) =>
      NotebookShelfModule.pushNotebookPage<void>(
        context,
        widget.module.pagesScreen(
          widget.store,
          template: notebookText(record.body['template']),
          record: record.id,
        ),
      );

  /// A day's own pages, read in place: the rereading a marked day offers,
  /// each page opening the shared editor at itself.
  Future<void> _openDay(
    DateTime day,
    List<ModuleRecord> pages,
    List<NotebookTemplate> templates,
  ) async {
    final entries = journalEntriesOfDay(pages, templates, day);
    if (entries.isEmpty) return;
    await nexShowSheet<void>(
      context: context,
      builder: (context) => _JournalsDaySheet(
        strings: _strings,
        templates: templates,
        day: day,
        entries: entries,
        onOpen: (record) {
          Navigator.of(context).pop();
          _openNotebookEntry(record);
        },
      ),
    );
  }

  Future<void> _openReview() => NotebookShelfModule.pushNotebookPage(
    context,
    JournalsReviewPage(module: widget.module, store: widget.store),
  );

  Future<void> _openSearch([String? tag]) =>
      NotebookShelfModule.pushNotebookPage(
        context,
        JournalsSearchPage(
          module: widget.module,
          store: widget.store,
          initialTag: tag,
        ),
      );

  Future<void> _writeToday() {
    final templates = widget.module.templates;
    final key = templates.any((t) => t.key == 'five_minutes')
        ? 'five_minutes'
        : (templates.isNotEmpty ? templates.first.key : 'five_minutes');
    return NotebookShelfModule.pushNotebookPage(
      context,
      widget.module.pagesScreen(widget.store, template: key, record: ''),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final solar = NexModuleCalendar.solarOf(context);
    final singleTemplate = widget.module.templates.length == 1
        ? widget.module.templates.single
        : null;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(_word(context, 'title')),
        actions: [
          if (singleTemplate != null) ...[
            IconButton(
              key: const ValueKey('journals-appbar-search'),
              tooltip: _word(context, 'searchTitle'),
              onPressed: () => unawaited(_openSearch()),
              icon: const Icon(Icons.search),
            ),
            IconButton(
              key: const ValueKey('journals-appbar-pages'),
              tooltip: _word(context, 'allEntriesAction'),
              onPressed: () => unawaited(_openNotebook(singleTemplate.key)),
              icon: const Icon(Icons.list_alt_outlined),
            ),
          ],
        ],
      ),
      floatingActionButton: singleTemplate == null
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('journals-new-entry'),
              heroTag: null,
              onPressed: _writeToday,
              icon: const Icon(Icons.edit_outlined),
              label: Text(singleTemplate.noun.fresh.inContext(context)),
            ),
      body: FutureBuilder<(List<ModuleRecord>, List<NotebookTemplate>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: _word(context, 'loadError'),
              action: FilledButton.tonal(
                key: const ValueKey('journals-retry'),
                onPressed: () => setState(() {
                  _data = _load();
                }),
                child: Text(_word(context, 'retry')),
              ),
            );
          }
          final loaded = snapshot.data;
          if (loaded == null) {
            return Center(
              child: Semantics(
                label: MaterialLocalizations.of(context)
                    .refreshIndicatorSemanticLabel,
                child: const CircularProgressIndicator(),
              ),
            );
          }
          final (pages, templates) = loaded;
          final now = DateTime.now();
          final month = NexModuleMonth.of(now, solar: solar).shift(_monthShift);
          final streak = journalStreak(pages, templates, now);
          final review = journalReview(
            pages,
            templates,
            month.first,
            month.dayAt(month.days),
          );
          final marks = journalRangeMarks(
            pages,
            templates,
            month.first,
            month.dayAt(month.days),
          );
          final byKey = {
            for (final template in templates) template.key: template,
          };
          final counts = <String, int>{};
          final latest = <String, DateTime>{};
          var active = 0;
          for (final page in pages) {
            if (page.body['archived'] == true) continue;
            final key = notebookText(page.body['template']);
            if (byKey[key] == null) continue;
            active++;
            counts[key] = (counts[key] ?? 0) + 1;
            final day = journalEntryDay(byKey[key], page.body);
            if (day == null) continue;
            final known = latest[key];
            if (known == null || day.isAfter(known)) latest[key] = day;
          }
          final prompt = journalPromptOf(now);
          final singleMode = templates.length == 1;
          final recentEntries = singleMode
              ? ([
                  for (final page in pages)
                    if (page.body['archived'] != true &&
                        byKey[page.body['template']] != null)
                      page,
                ]..sort((a, b) {
                  final left = journalEntryDay(
                    byKey[a.body['template']],
                    a.body,
                  );
                  final right = journalEntryDay(
                    byKey[b.body['template']],
                    b.body,
                  );
                  final byDay = (right ?? b.updatedAt).compareTo(
                    left ?? a.updatedAt,
                  );
                  return byDay != 0
                      ? byDay
                      : b.updatedAt.compareTo(a.updatedAt);
                }))
              : const <ModuleRecord>[];
          return NexScrollFrame(
            child: ListView(
              key: const ValueKey('journals-home'),
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                (singleTemplate != null ? NexSpacing.xl * 3 : NexSpacing.xl) +
                    nexBottomInset(context),
              ),
              children: [
                NexModuleHero(
                  icon: widget.module.icon,
                  moduleId: widget.module.id,
                  eyebrow: _word(context, 'title'),
                  headline: streak > 0
                      ? _word(context, 'streakHeadline', {'n': streak})
                      : review.entries > 0
                      ? _word(context, 'monthHeadline', {'n': review.entries})
                      : _word(context, 'pageCount', {'count': active}),
                  caption: _word(context, 'tagline'),
                  chips: [
                    if (review.entries > 0)
                      _word(context, 'monthEntries', {'n': review.entries}),
                    if (review.mood != null)
                      _word(context, 'moodOf', {
                        'x': (review.mood! * 10).round() / 10,
                      }),
                  ],
                ),
                const SizedBox(height: NexSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _JournalsStatTile(
                        strings: _strings,
                        icon: Icons.local_fire_department_outlined,
                        value: _strings(context, 'count', {'count': streak}),
                        labelKey: 'streakStat',
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: _JournalsStatTile(
                        strings: _strings,
                        icon: Icons.edit_note_outlined,
                        value: _strings(context, 'count', {
                          'count': review.entries,
                        }),
                        labelKey: 'monthStat',
                      ),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: _JournalsStatTile(
                        strings: _strings,
                        icon: Icons.event_available_outlined,
                        value: _strings(context, 'count', {
                          'count': review.days,
                        }),
                        labelKey: 'daysStat',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: NexSpacing.md),
                // The notebooks themselves — the shelf of doors the shared
                // landing offered, kept first because every page still lives
                // in one of them.
                nexShelfPairs([
                  for (final template in templates)
                    NexShelfTile(
                      key: ValueKey('notebook-template-${template.key}'),
                      title: template.label.inContext(context),
                      subtitle: [
                        _strings(context, 'pagesCount', {
                          'count': counts[template.key] ?? 0,
                          'noun': template.noun.count.inContext(context),
                        }),
                        if (latest[template.key] case final day?)
                          _strings(context, 'latestLine', {
                            'date': nexModuleDateLabel(context, day),
                          }),
                      ].join('\n'),
                      icon: template.icon,
                      hue: widget.module.hue,
                      onTap: () => _openNotebook(template.key),
                    ),
                ]),
                const SizedBox(height: NexSpacing.md),
                _JournalsMoodSection(
                  strings: _strings,
                  month: month,
                  marks: marks,
                  energy: _energy,
                  onToggle: (value) => setState(() => _energy = value),
                  onShift: (by) => setState(() => _monthShift += by),
                  onDay: (day) => _openDay(day, pages, templates),
                ),
                const SizedBox(height: NexSpacing.md),
                _JournalsPromptCard(
                  strings: _strings,
                  promptText: NexModuleStrings.persian(context)
                      ? prompt.fa
                      : prompt.en,
                  onWrite: _writeToday,
                ),
                if (review.tags.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.md),
                  Text(
                    _word(context, 'tagsHeading'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Wrap(
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.xs,
                    children: [
                      for (final (:tag, :count) in review.tags.take(8))
                        InputChip(
                          key: ValueKey('journals-tag-$tag'),
                          avatar: Icon(
                            Icons.sell_outlined,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          label: Text(
                            _strings(context, 'tagChip', {
                              'tag': tag,
                              'count': count,
                            }),
                          ),
                          onPressed: () => _openSearch(tag),
                        ),
                    ],
                  ),
                ],
                if (singleMode && recentEntries.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.md),
                  Text(
                    _word(context, 'recentEntries'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  for (final (i, entry) in recentEntries.take(3).indexed)
                    NexGroupedRow(
                      index: i,
                      count: recentEntries.length.clamp(0, 3),
                      child: InkWell(
                        key: ValueKey('journals-recent-entry-${entry.id}'),
                        onTap: () => _openNotebookEntry(entry),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: NexSpacing.md,
                            vertical: NexSpacing.sm,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      journalEcho(
                                            byKey[entry.body['template']],
                                            entry.body,
                                          ).isEmpty
                                          ? _word(context, 'dayEchoBlank')
                                          : journalEcho(
                                              byKey[entry.body['template']],
                                              entry.body,
                                            ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    if (journalEntryDay(
                                          byKey[entry.body['template']],
                                          entry.body,
                                        )
                                        case final entryDay?)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          nexModuleDateLabel(context, entryDay),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: NexSpacing.md),
                nexShelfPairs([
                  NexShelfTile(
                    key: const ValueKey('journals-review-door'),
                    title: _word(context, 'reviewTitle'),
                    subtitle: _word(context, 'reviewTile'),
                    icon: Icons.insights_outlined,
                    hue: widget.module.hue,
                    onTap: _openReview,
                  ),
                  NexShelfTile(
                    key: const ValueKey('journals-search-door'),
                    title: _word(context, 'searchTitle'),
                    subtitle: _word(context, 'searchTile'),
                    icon: Icons.manage_search_outlined,
                    hue: widget.module.hue,
                    onTap: () => _openSearch(),
                  ),
                ]),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One quiet figure of the journals' front row.
class _JournalsStatTile extends StatelessWidget {
  const _JournalsStatTile({
    required this.strings,
    required this.icon,
    required this.value,
    required this.labelKey,
  });

  final NexModuleStrings strings;
  final IconData icon;
  final String value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: ValueKey('journals-stat-$labelKey'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: NexSpacing.sm,
        vertical: NexSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
          Text(
            strings(context, labelKey),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The month as it was felt: one mark a day, coloured by the mood or the
/// energy the day's pages state, the whole month readable before a single
/// page is opened. A day with pages and no mood keeps a dot of its own —
/// written, not yet said — and a day with nothing keeps its quiet. The
/// month moves with its own arrows, and a marked day opens its pages.
class _JournalsMoodSection extends StatelessWidget {
  const _JournalsMoodSection({
    required this.strings,
    required this.month,
    required this.marks,
    required this.energy,
    required this.onToggle,
    required this.onShift,
    required this.onDay,
  });

  final NexModuleStrings strings;
  final NexModuleMonth month;
  final Map<String, JournalDayMarks> marks;
  final bool energy;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onShift;
  final ValueChanged<DateTime> onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nexModuleAccent(context, 'personal_journals');
    final options = energy ? journalEnergyOptions : journalMoodOptions;
    return NexPanel(
      key: ValueKey('journals-mood-${energy ? 'energy' : 'mood'}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('journals-month-prev'),
                tooltip: strings(context, 'monthPrev'),
                onPressed: () => onShift(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  month.title(context),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                key: const ValueKey('journals-month-next'),
                tooltip: strings(context, 'monthNext'),
                onPressed: () => onShift(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          NexAdaptiveSegments<bool>(
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.mood_outlined),
                label: Text(strings(context, 'moodHeading')),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.bolt_outlined),
                label: Text(strings(context, 'energyHeading')),
              ),
            ],
            selected: {energy},
            onSelectionChanged: (choice) => onToggle(choice.first),
          ),
          const SizedBox(height: NexSpacing.sm),
          JournalMoodGrid(
            month: month,
            marks: marks,
            levelOf: (dayMarks) => energy ? dayMarks.energy : dayMarks.mood,
            accent: accent,
            today: DateTime.now(),
            onDay: marks.isEmpty ? null : onDay,
          ),
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.md,
            runSpacing: NexSpacing.xs,
            children: [
              for (final (level, option) in options.indexed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: journalLevelColor(level + 1, accent, scheme),
                        borderRadius: BorderRadius.circular(NexRadius.xs),
                      ),
                    ),
                    const SizedBox(width: NexSpacing.xs),
                    Text(
                      option.label.inContext(context),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
            child: Text(
              marks.isEmpty
                  ? strings(context, 'moodQuiet')
                  : strings(context, 'tapDayHint'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The day's own sheet: the pages one day holds, each opening the shared
/// editor at itself — a rereading, never a second list.
class _JournalsDaySheet extends StatelessWidget {
  const _JournalsDaySheet({
    required this.strings,
    required this.templates,
    required this.day,
    required this.entries,
    required this.onOpen,
  });

  final NexModuleStrings strings;
  final List<NotebookTemplate> templates;
  final DateTime day;
  final List<ModuleRecord> entries;
  final ValueChanged<ModuleRecord> onOpen;

  NotebookTemplate? _templateOf(ModuleRecord entry) => templates
      .where((template) => template.key == entry.body['template'])
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NexShelfHeading(
              icon: Icons.edit_note_outlined,
              title: nexModuleDateLabel(context, day),
              note: strings(context, 'daySheetNote', {'n': entries.length}),
            ),
            for (final entry in entries)
              ListTile(
                key: ValueKey('journals-day-entry-${entry.id}'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  journalEcho(_templateOf(entry), entry.body).isEmpty
                      ? strings(context, 'dayEchoBlank')
                      : journalEcho(_templateOf(entry), entry.body),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
                subtitle: Text(
                  [
                    _templateOf(entry)?.label.inContext(context) ??
                        strings(context, 'unknownNotebook'),
                    if (journalMoodLevel(entry.body) case final level?)
                      strings(context, 'moodLine', {'n': level}),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(entry),
              ),
          ],
        ),
      ),
    );
  }
}

/// The day's question, offered to a blank page — never an assignment, and
/// always the day's own: the same prompt all day, a new one tomorrow.
class _JournalsPromptCard extends StatelessWidget {
  const _JournalsPromptCard({
    required this.strings,
    required this.promptText,
    required this.onWrite,
  });

  final NexModuleStrings strings;
  final String promptText;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexPanel(
      key: const ValueKey('journals-prompt'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.tips_and_updates_outlined,
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: NexSpacing.sm),
              Text(
                strings(context, 'promptHeading'),
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            promptText,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.4),
          ),
          const SizedBox(height: NexSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonalIcon(
              key: const ValueKey('journals-prompt-write'),
              onPressed: onWrite,
              icon: const Icon(Icons.edit_outlined),
              label: Text(strings(context, 'writePrompt')),
            ),
          ),
        ],
      ),
    );
  }
}
