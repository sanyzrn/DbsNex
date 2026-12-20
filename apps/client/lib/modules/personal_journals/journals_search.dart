import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'journal_model.dart';

/// The journals' own search: every word of every page, of every notebook at
/// once — the same fold the shared lists search with — narrowed by the tags
/// the person's own pages wear, whichever way they were spelled. A result
/// opens the shared editor at the page it came from; this is a way of
/// finding, never a second place to read.
class JournalsSearchPage extends StatefulWidget {
  const JournalsSearchPage({
    super.key,
    required this.module,
    required this.store,
    this.initialTag,
  });

  final NotebookShelfModule module;
  final NexModuleStore store;

  /// A tag the search opens already wearing, from the home's tag row.
  final String? initialTag;

  @override
  State<JournalsSearchPage> createState() => _JournalsSearchPageState();
}

class _JournalsSearchPageState extends State<JournalsSearchPage> {
  final _search = TextEditingController();
  late Future<(List<ModuleRecord>, List<NotebookTemplate>)> _data;
  late final StreamSubscription<void> _changes;
  String? _tag;

  Future<(List<ModuleRecord>, List<NotebookTemplate>)> _load() async => (
    await widget.store.list('page'),
    await widget.module.effectiveTemplates(widget.store),
  );

  @override
  void initState() {
    super.initState();
    _data = _load();
    _tag = widget.initialTag;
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
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.module.strings;
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'searchTitle'))),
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
          final byKey = {
            for (final template in templates) template.key: template,
          };
          final active = [
            for (final page in pages)
              if (page.body['archived'] != true &&
                  byKey[page.body['template']] != null)
                page,
          ];
          final tags = journalTagCounts(active);
          final query = nexSearchFold(_search.text.trim()).toLowerCase();
          final matches =
              [
                for (final page in active)
                  if (_tag == null || journalHasTag(page.body, _tag!))
                    if (query.isEmpty || _matches(page.body, query)) page,
              ]..sort((a, b) {
                final left = journalEntryDay(byKey[a.body['template']], a.body);
                final right = journalEntryDay(
                  byKey[b.body['template']],
                  b.body,
                );
                final byDay = (right ?? b.updatedAt).compareTo(
                  left ?? a.updatedAt,
                );
                return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
              });
          return Column(
            key: const ValueKey('journals-search'),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.all(NexSpacing.md),
                child: NexSearchField(
                  controller: _search,
                  hintText: words(context, 'searchHint'),
                  private: true,
                  enableSuggestions: true,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              if (tags.isNotEmpty)
                SizedBox(
                  height: 48,
                  child: ListView(
                    key: const ValueKey('journals-search-tags'),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: NexSpacing.md,
                    ),
                    children: [
                      for (final (:tag, :count) in tags.take(16))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: NexSpacing.sm,
                          ),
                          child: InputChip(
                            key: ValueKey('journals-search-tag-$tag'),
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
                            selected: _tag == tag,
                            showCheckmark: false,
                            onSelected: (_) => setState(() {
                              _tag = _tag == tag ? null : tag;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: matches.isEmpty
                    ? NexEmptyState(
                        key: const ValueKey('journals-search-empty'),
                        icon: Icons.search_off,
                        message: _search.text.trim().isEmpty && _tag == null
                            ? words(context, 'searchQuiet')
                            : words(context, 'searchEmpty'),
                      )
                    : NexScrollFrame(
                        child: ListView.builder(
                          key: const ValueKey('journals-search-results'),
                          padding: EdgeInsetsDirectional.fromSTEB(
                            NexSpacing.md,
                            0,
                            NexSpacing.md,
                            NexSpacing.xl + nexBottomInset(context),
                          ),
                          itemCount: matches.length,
                          itemBuilder: (context, index) => _JournalsSearchRow(
                            words: words,
                            templates: templates,
                            entry: matches[index],
                            index: index,
                            count: matches.length,
                            onOpen: () =>
                                NotebookShelfModule.pushNotebookPage<void>(
                                  context,
                                  widget.module.pagesScreen(
                                    widget.store,
                                    template: notebookText(
                                      matches[index].body['template'],
                                    ),
                                    record: matches[index].id,
                                  ),
                                ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Every word the page holds, folded the way the shared search folds —
  /// one way of reading, so a page found here is a page the notebook's own
  /// list would have found too.
  bool _matches(Map<String, Object?> body, String query) =>
      journalSearchable(body)
          .any((part) => nexSearchFold(part).toLowerCase().contains(query));
}

/// One found page: its day as the journals read it, its own words, the
/// notebook it lives in — and the mood it stated, worn as a small mark,
/// because a search for a feeling reads as one.
class _JournalsSearchRow extends StatelessWidget {
  const _JournalsSearchRow({
    required this.words,
    required this.templates,
    required this.entry,
    required this.index,
    required this.count,
    required this.onOpen,
  });

  final NexModuleStrings words;
  final List<NotebookTemplate> templates;
  final ModuleRecord entry;
  final int index;
  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    final solar = NexModuleCalendar.solarOf(context);
    final template = templates
        .where((template) => template.key == entry.body['template'])
        .firstOrNull;
    final day = journalEntryDay(template, entry.body);
    // The day as the shared journal rows stamp it — the number of the day
    // and of its month, on the calendar being read — so a page found here
    // reads like the same page in its own notebook's list.
    final stamp = day == null
        ? null
        : (solar
              ? nexPersianDate(day)
              : (day: day.day, month: day.month, year: day.year));
    final echo = journalEcho(template, entry.body);
    final mood = journalMoodLevel(entry.body);
    return NexGroupedRow(
      index: index,
      count: count,
      child: InkWell(
        key: ValueKey('journals-search-${entry.id}'),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: NexSpacing.md,
            vertical: NexSpacing.sm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (stamp != null) ...[
                SizedBox(
                  width: 40,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        nexDigits('${stamp.day}', persian: persian),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          height: 1,
                        ),
                      ),
                      Text(
                        nexDigits('${stamp.month}', persian: persian),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: NexSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (echo.isNotEmpty)
                      Text(
                        echo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    Text(
                      [
                        template?.label.inContext(context) ??
                            words(context, 'unknownNotebook'),
                        for (final tag in journalTagsOf(entry.body).take(3))
                          tag,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (mood != null) ...[
                const SizedBox(width: NexSpacing.sm),
                Icon(
                  Icons.mood_outlined,
                  size: 18,
                  color: journalLevelColor(
                    mood,
                    nexModuleAccent(context, 'personal_journals'),
                    scheme,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
