import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';
import 'journals_home.dart' show JournalMoodCell, JournalMoodGrid;

/// A week or a month of a person's own pages, said back to them: how many
/// pages and days, the mood and energy the pages state on average and
/// whether they rose or fell against the period before, the tags that came
/// up, and the pages with the most to say. Nothing here is written or
/// edited — the review reads, and its doors open the shared editor at the
/// page it came from.
class JournalsReviewPage extends StatefulWidget {
  const JournalsReviewPage({
    super.key,
    required this.module,
    required this.store,
  });

  final NotebookShelfModule module;
  final NexModuleStore store;

  @override
  State<JournalsReviewPage> createState() => _JournalsReviewPageState();
}

class _JournalsReviewPageState extends State<JournalsReviewPage> {
  late Future<(List<ModuleRecord>, List<NotebookTemplate>)> _data;
  late final StreamSubscription<void> _changes;
  bool _month = false;
  int _shift = 0;

  Future<(List<ModuleRecord>, List<NotebookTemplate>)> _load() async => (
    await widget.store.list('page'),
    await widget.module.effectiveTemplates(widget.store),
  );

  @override
  void initState() {
    super.initState();
    _data = _load();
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

  /// The window being reviewed: a week beginning on the calendar's own
  /// first day, or a whole month, moved whole by whole periods.
  ({DateTime from, DateTime to}) _window(DateTime now, bool solar) {
    if (_month) {
      final month = NexModuleMonth.of(now, solar: solar).shift(_shift);
      return (from: month.first, to: month.dayAt(month.days));
    }
    final start = journalWeekStart(
      now,
      solar: solar,
    ).add(Duration(days: 7 * _shift));
    return (from: start, to: start.add(const Duration(days: 6)));
  }

  String _title(
    BuildContext context,
    DateTime now, {
    required bool solar,
    required NexModuleStrings words,
  }) {
    final (:from, :to) = _window(now, solar);
    if (_month) {
      return NexModuleMonth.of(from, solar: solar).title(context);
    }
    if (_shift == 0) return words(context, 'thisWeek');
    if (_shift == -1) return words(context, 'lastWeek');
    return words(context, 'weekOf', {
      'date': nexModuleDateLabel(context, from),
    });
  }

  Future<void> _handOver(BuildContext context, String text) async {
    await nexModuleCopyText(text);
    if (context.mounted) {
      nexShowBanner(context, message: widget.module.strings(context, 'copied'));
    }
  }

  Future<void> _share(BuildContext context, String text) async {
    try {
      await nexModuleShareText(text);
    } catch (_) {
      if (context.mounted) {
        nexShowBanner(
          context,
          message: widget.module.strings(context, 'shareFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.module.strings;
    final solar = NexModuleCalendar.solarOf(context);
    final now = DateTime.now();
    final (:from, :to) = _window(now, solar);
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'reviewTitle'))),
      body: FutureBuilder<(List<ModuleRecord>, List<NotebookTemplate>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: words(context, 'loadError'),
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
          final review = journalReview(pages, templates, from, to);
          // The period before this one, for the line that says which way
          // the mood went — a review that states a direction states it
          // against something real.
          final span = to.difference(from).inDays + 1;
          final month = NexModuleMonth.of(from, solar: solar);
          final prevMonth = month.shift(-1);
          final before = _month
              ? journalReview(
                  pages,
                  templates,
                  prevMonth.first,
                  prevMonth.dayAt(prevMonth.days),
                )
              : journalReview(
                  pages,
                  templates,
                  from.subtract(Duration(days: span)),
                  from.subtract(const Duration(days: 1)),
                );
          final marks = journalRangeMarks(pages, templates, from, to);
          return NexScrollFrame(
            child: ListView(
              key: const ValueKey('journals-review'),
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.xl + nexBottomInset(context),
              ),
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const ValueKey('journals-review-prev'),
                      tooltip: words(context, 'earlierPeriod'),
                      onPressed: () => setState(() => _shift--),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        _title(context, now, solar: solar, words: words),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('journals-review-next'),
                      tooltip: words(context, 'laterPeriod'),
                      onPressed: () => setState(() => _shift++),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: NexSpacing.xs),
                NexAdaptiveSegments<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      icon: const Icon(Icons.date_range_outlined),
                      label: Text(words(context, 'weekWord')),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(words(context, 'monthWord')),
                    ),
                  ],
                  selected: {_month},
                  onSelectionChanged: (choice) => setState(() {
                    _month = choice.first;
                    _shift = 0;
                  }),
                ),
                const SizedBox(height: NexSpacing.md),
                if (review.entries == 0)
                  NexEmptyState(
                    key: const ValueKey('journals-review-empty'),
                    icon: Icons.auto_stories_outlined,
                    message: words(context, 'reviewEmpty'),
                  )
                else ...[
                  _JournalsReviewStats(
                    words: words,
                    review: review,
                    before: before,
                    monthWord: words(
                      context,
                      _month ? 'monthWord' : 'weekWord',
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  // The period as it was felt: a week as its own strip of
                  // days, a month as the same marks the home's calendar
                  // shows — the window being reviewed, and nothing else.
                  if (_month)
                    JournalMoodGrid(
                      month: month,
                      marks: marks,
                      levelOf: (dayMarks) => dayMarks.mood,
                      accent: nexModuleAccent(context, widget.module.id),
                      today: now,
                      onDay: null,
                    )
                  else
                    Row(
                      key: const ValueKey('journals-review-week-strip'),
                      children: [
                        for (final day in [
                          for (var offset = 0; offset < span; offset++)
                            from.add(Duration(days: offset)),
                        ])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: NexSpacing.xs,
                              ),
                              child: JournalMoodCell(
                                day: day,
                                dayMarks: marks[notebookDateText(day)],
                                levelOf: (dayMarks) => dayMarks.mood,
                                accent: nexModuleAccent(
                                  context,
                                  widget.module.id,
                                ),
                                isToday:
                                    day.year == now.year &&
                                    day.month == now.month &&
                                    day.day == now.day,
                                onDay: null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: NexSpacing.md),
                  if (review.tags.isNotEmpty) ...[
                    Text(
                      words(context, 'topTags'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NexSpacing.xs),
                    Wrap(
                      spacing: NexSpacing.sm,
                      runSpacing: NexSpacing.xs,
                      children: [
                        for (final (:tag, :count) in review.tags.take(10))
                          InputChip(
                            key: ValueKey('journals-review-tag-$tag'),
                            avatar: Icon(
                              Icons.sell_outlined,
                              size: 14,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            label: Text(
                              words(context, 'tagChip', {
                                'tag': tag,
                                'count': count,
                              }),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: NexSpacing.md),
                  ],
                  Text(
                    words(context, 'highlights'),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  for (final entry in review.highlights)
                    _JournalsHighlight(
                      words: words,
                      templates: templates,
                      entry: entry,
                      onOpen: () => NotebookShelfModule.pushNotebookPage<void>(
                        context,
                        widget.module.pagesScreen(
                          widget.store,
                          template: notebookText(entry.body['template']),
                          record: entry.id,
                        ),
                      ),
                    ),
                  const SizedBox(height: NexSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            key: const ValueKey('journals-review-copy'),
                            onPressed: () => _handOver(
                              context,
                              _reviewText(
                                context,
                                review,
                                templates,
                                words,
                                solar,
                              ),
                            ),
                            icon: const Icon(Icons.copy_outlined),
                            label: Text(words(context, 'copyReview')),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        key: const ValueKey('journals-review-share'),
                        onPressed: () => _share(
                          context,
                          _reviewText(context, review, templates, words, solar),
                        ),
                        icon: const Icon(Icons.north_east_outlined),
                        label: Text(words(context, 'shareReview')),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  /// The review as the text a person can keep or hand over — the figures
  /// and the highlights in the language and digits of the person reading,
  /// built from the same review the page states, so the copy can never say
  /// a different month than the screen does.
  String _reviewText(
    BuildContext context,
    JournalReview review,
    List<NotebookTemplate> templates,
    NexModuleStrings words,
    bool solar,
  ) {
    final persian = NexModuleStrings.persian(context);
    final lines = <String>[
      _title(context, DateTime.now(), solar: solar, words: words),
      words(context, 'reviewSummary', {
        'entries': review.entries,
        'days': review.days,
      }),
      if (review.mood != null)
        words(context, 'moodOf', {'x': (review.mood! * 10).round() / 10}),
      if (review.energy != null)
        words(context, 'energyOf', {'x': (review.energy! * 10).round() / 10}),
      if (review.tags.isNotEmpty)
        words(context, 'reviewTagsLine', {
          'tags': [
            for (final (:tag, :count) in review.tags.take(6))
              '$tag ×${nexDigits('$count', persian: persian)}',
          ].join(' · '),
        }),
      for (final entry in review.highlights)
        words(context, 'reviewHighlight', {
          'date': nexModuleDateLabel(
            context,
            journalEntryDay(
                  templates
                      .where(
                        (template) => template.key == entry.body['template'],
                      )
                      .firstOrNull,
                  entry.body,
                ) ??
                entry.updatedAt,
          ),
          'echo': journalEcho(
            templates
                .where((template) => template.key == entry.body['template'])
                .firstOrNull,
            entry.body,
          ),
        }),
    ];
    return lines.where((line) => line.trim().isNotEmpty).join('\n');
  }
}

/// The period's figures: pages and days, mood and energy with the direction
/// they took against the period before — each figure its own mark, and a
/// direction only stated where both periods said one.
class _JournalsReviewStats extends StatelessWidget {
  const _JournalsReviewStats({
    required this.words,
    required this.review,
    required this.before,
    required this.monthWord,
  });

  final NexModuleStrings words;
  final JournalReview review;
  final JournalReview before;
  final String monthWord;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget tile({
      required Key key,
      required IconData icon,
      required String value,
      required String label,
      String? trend,
    }) => Container(
      key: key,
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
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (trend != null)
            Text(
              trend,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
        ],
      ),
    );

    String? direction(double? now, double? before) {
      if (now == null || before == null) return null;
      final delta = now - before;
      if (delta.abs() < 0.05) {
        return words(context, 'trendFlat', {'period': monthWord});
      }
      return words(context, 'trendLine', {
        'x': (delta.abs() * 10).round() / 10,
        'direction': delta > 0
            ? words(context, 'trendUp')
            : words(context, 'trendDown'),
        'period': monthWord,
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: tile(
                key: const ValueKey('journals-review-entries'),
                icon: Icons.edit_note_outlined,
                value: words(context, 'count', {'count': review.entries}),
                label: words(context, 'reviewEntries'),
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: tile(
                key: const ValueKey('journals-review-days'),
                icon: Icons.event_available_outlined,
                value: words(context, 'count', {'count': review.days}),
                label: words(context, 'reviewDays'),
              ),
            ),
          ],
        ),
        const SizedBox(height: NexSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: tile(
                key: const ValueKey('journals-review-mood'),
                icon: Icons.mood_outlined,
                value: review.mood == null
                    ? words(context, 'reviewNone')
                    : words(context, 'moodOf', {
                        'x': (review.mood! * 10).round() / 10,
                      }),
                label: words(context, 'reviewMood'),
                trend: direction(review.mood, before.mood),
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: tile(
                key: const ValueKey('journals-review-energy'),
                icon: Icons.bolt_outlined,
                value: review.energy == null
                    ? words(context, 'reviewNone')
                    : words(context, 'energyOf', {
                        'x': (review.energy! * 10).round() / 10,
                      }),
                label: words(context, 'reviewEnergy'),
                trend: direction(review.energy, before.energy),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// One page the period is worth remembering for: its day, its notebook and
/// the line it kept — a rereading that opens the shared editor at itself.
class _JournalsHighlight extends StatelessWidget {
  const _JournalsHighlight({
    required this.words,
    required this.templates,
    required this.entry,
    required this.onOpen,
  });

  final NexModuleStrings words;
  final List<NotebookTemplate> templates;
  final ModuleRecord entry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final template = templates
        .where((template) => template.key == entry.body['template'])
        .firstOrNull;
    final day = journalEntryDay(template, entry.body) ?? entry.updatedAt;
    final echo = journalEcho(template, entry.body);
    return Padding(
      key: ValueKey('journals-review-highlight-${entry.id}'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsetsDirectional.all(NexSpacing.sm),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(NexRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                [
                  nexModuleDateLabel(context, day),
                  template?.label.inContext(context) ??
                      words(context, 'unknownNotebook'),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (echo.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  echo,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
