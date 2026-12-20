import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'module.dart';
import 'occasion_detail.dart';
import 'occasion_math.dart';
import 'occasion_model.dart';
import 'occasion_reminders.dart';
import 'occasion_row.dart';
import 'occasion_sheet.dart';
import 'occasion_greeting.dart';
import 'occasion_visuals.dart';

/// The list: what falls today, in the next week, in the next month and
/// later, nearest first. A date that cannot be worked out is listed apart so
/// it can be fixed, never given a guess.
class OccasionsScreen extends StatefulWidget {
  const OccasionsScreen({super.key, required this.store});

  final NexModuleStore store;

  @override
  State<OccasionsScreen> createState() => _OccasionsScreenState();
}

class _OccasionsScreenState extends State<OccasionsScreen>
    with WidgetsBindingObserver {
  List<Occasion> _items = const [];
  bool _loading = true;
  bool _failed = false;
  bool _showArchived = false;
  bool _renewed = false;
  bool _searching = false;
  NexModuleMonth? _month;
  final _search = TextEditingController();
  int _token = 0;
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    _search.addListener(_onSearch);
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  void _onSearch() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_changes?.cancel());
    _search.removeListener(_onSearch);
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final token = ++_token;
    try {
      final records = await widget.store.list('occasion');
      if (!mounted || token != _token) return;
      setState(() {
        _items = records.map(Occasion.fromRecord).toList();
        _loading = false;
        _failed = false;
      });
      if (!_renewed) {
        _renewed = true;
        unawaited(_renewReminders());
      }
    } catch (_) {
      if (mounted && token == _token) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// Once per visit, as well as on every start of Nex: the alarms each
  /// occasion keeps ahead are made again. Quiet — a failure here is not the
  /// person's doing and nothing was just asked of them.
  Future<void> _renewReminders() =>
      renewOccasionReminders(widget.store, AppLocalizations.of(context));

  Future<void> _add() => showOccasionSheet(context, widget.store);

  void _open(Occasion occasion) => unawaited(
    Navigator.push(
      context,
      NexPageRoute<void>(
        builder: (_) =>
            OccasionDetailScreen(store: widget.store, occasionId: occasion.id),
      ),
    ),
  );

  Future<void> _pickMonth() async {
    final solar = NexModuleCalendar.solarOf(context);
    final day = await nexPickModuleDate(
      context,
      initial: _month?.first ?? DateTime.now(),
      first: DateTime(1900),
      last: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) return;
    setState(() => _month = NexModuleMonth.of(day, solar: solar));
  }

  @override
  Widget build(BuildContext context) {
    final strings = occasionsStrings;
    final today = DateTime.now();
    final active = _items.where((o) => !o.archived).toList();
    final archived = _items.where((o) => o.archived).toList();
    final month = _month;

    // Each active occasion with its next day; nearest first, important ones
    // ahead of the rest on the same day.
    final dated = <(Occasion, OccasionDay)>[];
    final undated = <Occasion>[];
    for (final occasion in active) {
      final next = month == null
          ? displayedOccasionDay(occasion, today)
          : nextOccasionDay(occasion, month.first);
      if (month != null &&
          (next == null || !next.date.isBefore(month.shift(1).first))) {
        continue;
      }
      if (next == null) {
        undated.add(occasion);
      } else {
        dated.add((occasion, next));
      }
    }
    dated.sort((a, b) {
      final byDate = a.$2.date.compareTo(b.$2.date);
      if (byDate != 0) return byDate;
      if (a.$1.favorite != b.$1.favorite) return a.$1.favorite ? -1 : 1;
      return a.$1.title.compareTo(b.$1.title);
    });
    List<(Occasion, OccasionDay)> within(int from, int to) => [
      for (final entry in dated)
        if (daysUntil(today, entry.$2.date) >= from &&
            daysUntil(today, entry.$2.date) <= to)
          entry,
    ];
    final upcoming = within(0, 1 << 30).firstOrNull;
    final sections = <(String, List<(Occasion, OccasionDay)>)>[
      ('sectionToday', within(0, 0)),
      ('sectionWeek', within(1, 7)),
      ('sectionMonth', within(8, 30)),
      ('sectionLater', within(31, 1 << 30)),
      ('sectionPast', within(-(1 << 30), -1).reversed.toList()),
    ];

    Widget list(List<(Occasion, OccasionDay?)> rows) => Column(
      children: [
        for (final (index, row) in rows.indexed)
          OccasionRow(
            index: index,
            count: rows.length,
            occasion: row.$1,
            next: row.$2,
            today: today,
            onOpen: () => _open(row.$1),
          ),
      ],
    );

    // What was typed, folded the way the app's search folds Persian — the
    // Arabic yeh finds the Persian one, a ZWNJ finds nothing — against the
    // name and the note, whose gift ideas are often what is being looked for.
    final query = _searching ? _search.text.trim() : '';
    final searching = query.isNotEmpty;
    final found = <(Occasion, OccasionDay?)>[];
    if (searching) {
      final needle = nexSearchFold(query).toLowerCase().trim();
      bool hits(Occasion o) =>
          needle.isNotEmpty &&
          (nexSearchFold(o.title).toLowerCase().contains(needle) ||
              nexSearchFold(o.note).toLowerCase().contains(needle));
      for (final (occasion, next) in dated) {
        if (hits(occasion)) found.add((occasion, next));
      }
      for (final occasion in undated) {
        if (hits(occasion)) found.add((occasion, null));
      }
    }

    // The search itself is offered only once there is something to search.
    final searchable = !(_loading || _failed || _items.isEmpty);

    final body = _loading
        ? const Center(child: NexInlineSpinner())
        : _failed
        ? NexEmptyState(
            icon: Icons.cloud_off_outlined,
            message: strings(context, 'loadError'),
            action: TextButton(
              onPressed: () => unawaited(_load()),
              child: Text(strings(context, 'retry')),
            ),
          )
        : _items.isEmpty
        ? LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: NexEmptyState(
                  icon: Icons.cake_outlined,
                  message: strings(context, 'empty'),
                  action: FilledButton.icon(
                    key: const ValueKey('occasions-add'),
                    onPressed: () => unawaited(_add()),
                    icon: const Icon(Icons.add),
                    label: Text(strings(context, 'add')),
                  ),
                ),
              ),
            ),
          )
        : month != null
        ? NexScrollFrame(
            child: ListView(
              padding: const EdgeInsetsDirectional.all(NexSpacing.md),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: InputChip(
                    label: Text(month.title(context)),
                    onPressed: _pickMonth,
                    onDeleted: () => setState(() => _month = null),
                  ),
                ),
                if (_searching)
                  NexSearchField(
                    fieldKey: const ValueKey('occasions-search'),
                    controller: _search,
                    hintText: strings(context, 'searchHint'),
                  ),
                if (searching ? found.isEmpty : dated.isEmpty)
                  NexEmptyState(
                    icon: Icons.event_outlined,
                    message: strings(context, 'emptyMonth'),
                  )
                else
                  list(searching ? found : dated),
              ],
            ),
          )
        : searching
        ? NexScrollFrame(
            child: ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.xl * 3 + nexBottomInset(context),
              ),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: NexSpacing.sm,
                  ),
                  child: NexSearchField(
                    fieldKey: const ValueKey('occasions-search'),
                    controller: _search,
                    hintText: strings(context, 'searchHint'),
                  ),
                ),
                if (found.isEmpty)
                  NexEmptyState(
                    icon: Icons.search_off_outlined,
                    message: strings(context, 'noResults', {'query': query}),
                  )
                else
                  list(found),
              ],
            ),
          )
        : NexScrollFrame(
            child: ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.xl * 3 + nexBottomInset(context),
              ),
              children: [
                if (_searching)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      bottom: NexSpacing.sm,
                    ),
                    child: NexSearchField(
                      fieldKey: const ValueKey('occasions-search'),
                      controller: _search,
                      hintText: strings(context, 'searchHint'),
                    ),
                  ),
                if (upcoming != null)
                  OccasionHeroCard(
                    key: const ValueKey('occasions-hero'),
                    occasion: upcoming.$1,
                    next: upcoming.$2,
                    today: today,
                    eyebrow: daysUntil(today, upcoming.$2.date) == 0
                        ? strings(context, 'heroTodayEyebrow')
                        : strings(context, 'heroEyebrow'),
                    onTap: () => _open(upcoming.$1),
                    actions:
                        daysUntil(today, upcoming.$2.date) == 0 &&
                            upcoming.$1.kind != OccasionKind.memorial
                        ? OccasionGreetingActions(occasion: upcoming.$1)
                        : null,
                  )
                else
                  NexModuleHero(
                    key: const ValueKey('occasions-hero'),
                    moduleId: 'occasions',
                    icon: Icons.cake_outlined,
                    eyebrow: strings(context, 'heroEyebrow'),
                    headline: strings(context, 'heroNone'),
                  ),
                if (sections[1].$2.isNotEmpty || sections[0].$2.length > 1)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: NexSpacing.sm,
                      start: NexSpacing.xs,
                    ),
                    child: Text(
                      [
                        if (sections[0].$2.length > 1)
                          strings(context, 'heroToday', {
                            'n': sections[0].$2.length,
                          }),
                        if (sections[1].$2.isNotEmpty)
                          strings(context, 'heroWeek', {
                            'n': sections[1].$2.length,
                          }),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: NexSpacing.md),
                for (final (key, rows) in sections)
                  if (rows.isNotEmpty) ...[
                    NexShelfHeading(
                      icon: key == 'sectionToday'
                          ? Icons.today_outlined
                          : Icons.event_outlined,
                      title: strings(context, key),
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    list([for (final (o, d) in rows) (o, d)]),
                    const SizedBox(height: NexSpacing.md),
                  ],
                if (undated.isNotEmpty) ...[
                  NexShelfHeading(
                    icon: Icons.edit_calendar_outlined,
                    title: strings(context, 'sectionFix'),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  list([for (final o in undated) (o, null)]),
                  const SizedBox(height: NexSpacing.md),
                ],
                if (archived.isNotEmpty) ...[
                  TextButton.icon(
                    key: const ValueKey('occasions-archived-toggle'),
                    onPressed: () =>
                        setState(() => _showArchived = !_showArchived),
                    icon: Icon(
                      _showArchived
                          ? Icons.expand_less
                          : Icons.archive_outlined,
                    ),
                    label: Text(
                      _showArchived
                          ? strings(context, 'hideArchived')
                          : strings(context, 'showArchived', {
                              'n': archived.length,
                            }),
                    ),
                  ),
                  if (_showArchived)
                    list([
                      for (final o in archived)
                        (o, displayedOccasionDay(o, today)),
                    ]),
                ],
              ],
            ),
          );

    return Scaffold(
      appBar: NexAppBar(
        title: Text(strings(context, 'title')),
        actions: [
          if (searchable)
            IconButton(
              key: const ValueKey('occasions-pick-month'),
              tooltip: strings(context, 'filterMonth'),
              onPressed: _pickMonth,
              icon: const Icon(Icons.calendar_month_outlined),
            ),
          if (searchable)
            IconButton(
              key: const ValueKey('occasions-search-toggle'),
              tooltip: strings(context, 'search'),
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _searching = !_searching;
                  if (!_searching) _search.clear();
                });
              },
            ),
        ],
      ),
      // One primary action per page: with nothing yet, it is the button in
      // the empty state, not a second one floating beside it.
      floatingActionButton: _items.isEmpty || _loading || _failed
          ? null
          : FloatingActionButton.extended(
              // No hero: a page's button never flies into another's (2.8.2).
              heroTag: null,
              key: const ValueKey('occasions-add'),
              onPressed: () => unawaited(_add()),
              icon: const Icon(Icons.add),
              label: Text(strings(context, 'add')),
            ),
      body: body,
    );
  }
}
