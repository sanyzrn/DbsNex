import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';
import 'journals_review.dart';
import 'journals_search.dart';
import 'templates.dart';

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
  late Future<List<ModuleRecord>> _pages;
  late final StreamSubscription<void> _changes;
  int _monthShift = 0;
  bool _energy = false;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list('page');
    // A page written while this home is showing is what it rebuilds on, so
    // the month's marks and the streak are the ones the pages now hold.
    _changes = widget.store.changes.listen((_) {
      if (mounted) {
        setState(() {
          _pages = widget.store.list('page');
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

  Future<void> _writeToday() => NotebookShelfModule.pushNotebookPage(
    context,
    widget.module.pagesScreen(
      widget.store,
      template: 'five_minutes',
      record: '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final solar = NexModuleCalendar.solarOf(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(_word(context, 'title'))),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: _word(context, 'loadError'),
              action: FilledButton.tonal(
                key: const ValueKey('journals-retry'),
                onPressed: () => setState(() {
                  _pages = widget.store.list('page');
                }),
                child: Text(_word(context, 'retry')),
              ),
            );
          }
          final pages = snapshot.data;
          if (pages == null) {
            return Center(
              child: Semantics(
                label: MaterialLocalizations.of(context)
                    .refreshIndicatorSemanticLabel,
                child: const CircularProgressIndicator(),
              ),
            );
          }
          final now = DateTime.now();
          final templates = widget.module.templates;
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
          return ListView(
            key: const ValueKey('journals-home'),
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xl + nexBottomInset(context),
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
                      value: _strings(context, 'count', {'count': review.days}),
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

/// The grid of one month: seven days a row, in the week the calendar being
/// read begins, every day a rounded mark coloured by the level it holds.
class JournalMoodGrid extends StatelessWidget {
  const JournalMoodGrid({
    super.key,
    required this.month,
    required this.marks,
    required this.levelOf,
    required this.accent,
    required this.today,
    this.onDay,
  });

  final NexModuleMonth month;
  final Map<String, JournalDayMarks> marks;
  final int? Function(JournalDayMarks marks) levelOf;
  final Color accent;
  final DateTime today;

  /// Opens a marked day's pages; null keeps the marks quiet.
  final ValueChanged<DateTime>? onDay;

  @override
  Widget build(BuildContext context) {
    final solar = NexModuleCalendar.solarOf(context);
    final firstWeekday = solar ? DateTime.saturday : DateTime.monday;
    final blanks = month.leadingBlanks(firstWeekday);
    final cells = <DateTime?>[
      for (var i = 0; i < blanks; i++) null,
      for (var day = 1; day <= month.days; day++) month.dayAt(day),
    ];
    return Column(
      key: ValueKey('journals-mood-grid-${month.year}-${month.month}'),
      children: [
        for (var row = 0; row < cells.length; row += 7)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
            child: Row(
              children: [
                for (
                  var cell = row;
                  cell < row + 7 && cell < cells.length;
                  cell++
                )
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.xs,
                      ),
                      child: cells[cell] == null
                          ? const SizedBox(height: 44)
                          : JournalMoodCell(
                              day: cells[cell]!,
                              dayMarks: marks[notebookDateText(cells[cell]!)],
                              levelOf: levelOf,
                              accent: accent,
                              isToday:
                                  cells[cell]!.year == today.year &&
                                  cells[cell]!.month == today.month &&
                                  cells[cell]!.day == today.day,
                              onDay: onDay,
                            ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class JournalMoodCell extends StatelessWidget {
  const JournalMoodCell({
    super.key,
    required this.day,
    required this.dayMarks,
    required this.levelOf,
    required this.accent,
    required this.isToday,
    this.onDay,
  });

  final DateTime day;
  final JournalDayMarks? dayMarks;
  final int? Function(JournalDayMarks marks) levelOf;
  final Color accent;
  final bool isToday;
  final ValueChanged<DateTime>? onDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final level = dayMarks == null ? null : levelOf(dayMarks!);
    final colour = journalLevelColor(level, accent, scheme);
    final cell = Container(
      key: ValueKey('journals-day-${notebookDateText(day)}'),
      height: 44,
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(NexRadius.sm),
        border: isToday ? Border.all(color: scheme.outline) : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            nexDigits('${day.day}', persian: persian),
            style: theme.textTheme.labelSmall?.copyWith(
              color: level == 1 ? scheme.onErrorContainer : scheme.onSurface,
            ),
          ),
          if (dayMarks != null && level == null)
            Container(
              width: 4,
              height: 4,
              margin: const EdgeInsetsDirectional.only(top: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    if (dayMarks == null || onDay == null) return cell;
    return InkWell(
      borderRadius: BorderRadius.circular(NexRadius.sm),
      onTap: () => onDay!(day),
      child: cell,
    );
  }
}

/// The day's own sheet: the pages one day holds, each opening the shared
/// editor at itself — a rereading, never a second list.
class _JournalsDaySheet extends StatelessWidget {
  const _JournalsDaySheet({
    required this.strings,
    required this.day,
    required this.entries,
    required this.onOpen,
  });

  final NexModuleStrings strings;
  final DateTime day;
  final List<ModuleRecord> entries;
  final ValueChanged<ModuleRecord> onOpen;

  NotebookTemplate? _templateOf(ModuleRecord entry) => personalJournalsTemplates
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
