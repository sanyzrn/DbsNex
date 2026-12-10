part of 'notebook_screen.dart';

/// The reading of one notebook's records, split from the screen that holds
/// them (REL-10): the list's week-by-week and month-by-month grouping, the
/// empty states that say how to begin, the row a record is drawn as — the
/// same shape wherever it is found — and a journal's first questions.

/// A home-care list reads week by week and a journal month by month; the
/// band is a place in time, so the rows in it keep their own grouping
/// corners. Other families keep the single continuous list.
List<Object> _notebookListItems(
  NotebookTemplate template,
  List<ModuleRecord> rows,
  NotebookFamily family,
  bool solar,
) {
  final items = <Object>[];
  if (family != NotebookFamily.homeCare && family != NotebookFamily.journals) {
    return rows;
  }
  for (final row in rows) {
    final day = notebookDay(row.body[template.dateKey]) ?? row.updatedAt;
    final place = family == NotebookFamily.homeCare
        ? notebookWeekStart(day, solar: solar)
        : NexModuleMonth.of(day, solar: solar);
    if (items.isEmpty || items.last != place) {
      items.add(place);
    }
    items.add(row);
  }
  return items;
}

Widget _notebookListBody(
  BuildContext context,
  _NotebookPagesState state, {
  required NotebookTemplate template,
  required NotebookFamily family,
  required List<ModuleRecord> rows,
  required bool solar,
  required Map<String, int> sessionNumbers,
  required List<ModuleRecord> pages,
  required Map<String, List<ModuleRecord>>? visitsByClient,
  required Map<String, Set<String>> clientsByName,
  required int itemIndex,
}) {
  final items = _notebookListItems(template, rows, family, solar);
  final item = items[itemIndex];
  final positions = <String, (int, int)>{};
  var group = <ModuleRecord>[];
  void closeGroup() {
    for (final (i, entry) in group.indexed) {
      positions[entry.id] = (i, group.length);
    }
    group = <ModuleRecord>[];
  }

  for (final entry in items) {
    if (entry is ModuleRecord) {
      group.add(entry);
    } else {
      closeGroup();
    }
  }
  closeGroup();
  final currentWeek = notebookWeekStart(DateTime.now(), solar: solar);
  if (item is NexModuleMonth) {
    return _NotebookBand(label: item.title(context));
  }
  if (item is DateTime) {
    return _NotebookWeekBand(
      week: item,
      current: currentWeek,
      solar: solar,
    );
  }
  final record = item as ModuleRecord;
  final position = positions[record.id] ?? (0, 1);
  return _notebookRecordRow(
    context,
    state,
    template: template,
    record: record,
    i: position.$1,
    count: position.$2,
    family: family,
    sessionNumbers: sessionNumbers,
    siblings: pages,
    visitsByClient: visitsByClient,
    clientsByName: clientsByName,
  );
}

Widget _notebookEmpty(
  _NotebookPagesState state,
  BuildContext context,
  NotebookTemplate template,
  NotebookFamily family,
  int inView,
) {
  final words = notebookScreenStrings;
  final filtered = inView > 0;
  if (filtered) {
    return NexEmptyState(
      icon: Icons.search_off,
      message: words(context, 'noMatch'),
      action: TextButton(
        key: const ValueKey('notebook-reset-empty'),
        onPressed: state._resetFilters,
        child: Text(words(context, 'resetFilters')),
      ),
    );
  }
  if (state._archive) {
    return NexEmptyState(
      icon: Icons.inventory_2_outlined,
      message: words(context, 'noArchived'),
    );
  }
  // A journal's first page starts with a question worth answering today —
  // the same one all day, so the empty notebook keeps inviting rather
  // than repeating itself.
  final prompt = family == NotebookFamily.journals
      ? _notebookJournalPrompt(context, family)
      : null;
  return NexEmptyState(
    icon: template.icon,
    message: template.noun.none.inContext(context),
    action: Text(
      prompt ?? words(context, 'emptyHint', {
        'name': template.noun.fresh.inContext(context),
      }),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

/// The question an empty journal opens with: one a day, chosen by where the
/// day falls in the list, so it is the same one all day and a new one
/// tomorrow.
String _notebookJournalPrompt(BuildContext context, NotebookFamily family) {
  final index =
      DateTime.now().difference(DateTime(2024)).inDays %
      notebookJournalPrompts.length;
  return notebookJournalPrompts[index].inContext(context);
}

/// One record, drawn as the list draws it — so a record is one shape
/// wherever it is found: on the list, under a calendar's day, inside a
/// board's group.
Widget _notebookRecordRow(
  BuildContext context,
  _NotebookPagesState state, {
  required NotebookTemplate template,
  required ModuleRecord record,
  required int i,
  required int count,
  required NotebookFamily family,
  required Map<String, int> sessionNumbers,
  required List<ModuleRecord> siblings,
  required Map<String, List<ModuleRecord>>? visitsByClient,
  required Map<String, Set<String>> clientsByName,
}) {
  final theme = Theme.of(context);
  final body = record.body;
  final title = template.title(body);
  final date = notebookDay(body[template.dateKey]);
  final status = template.status?.options
      .where((option) => option.key == body[template.statusKey])
      .firstOrNull;
  final done = template.complete(body);
  final muted = theme.colorScheme.onSurfaceVariant;
  final note = notebookRowNote(
    context,
    family,
    template,
    record,
    siblings,
    visitsByClient: visitsByClient,
    clientsByName: clientsByName,
  );
  // A journal row leads with its day and sits under a band that names its
  // month, so the numeric date beside it would say the same thing twice —
  // and the writing, which is the page itself, is what a person came back
  // to read.
  final stamped = family == NotebookFamily.journals && date != null;
  final journalPage =
      stamped && template.titleKey == template.dateKey && note != null;
  final heading = switch ((
    template.titleKey == template.dateKey,
    date,
    journalPage,
  )) {
    (true, _, true) => note!.text,
    (true, final day?, false) => nexModuleDateLabel(context, day),
    _ => title.isEmpty ? template.label.inContext(context) : title,
  };
  final leading = notebookRowLeading(
    context,
    family,
    template,
    record,
    sessionNumbers[record.id],
    done ? Icons.check : template.icon,
    done ? null : state.widget.hue.of(theme.brightness),
    // The heading already names the month when the row's own title is its
    // date; the stamp then carries the day alone.
    stampMonth: template.titleKey != template.dateKey,
  );
  // Give amounts the whole row on compact or accessibility-sized layouts.
  final stackMoney =
      family == NotebookFamily.orders &&
      (MediaQuery.sizeOf(context).width <= 360 ||
          MediaQuery.textScalerOf(context).scale(14) >= 18);
  final trailing = notebookRowTrailing(
    context,
    family,
    body,
    fullWidth: stackMoney,
  );
  // A row with nothing but its own day says what it is waiting for
  // instead — unless it already says what stage it is in. An order is
  // the exception: its stage says how far the work is, not when it is
  // owed, so its due date stays beside it. Home care says neither,
  // because its note is the day's own distance from today.
  final due =
      note == null &&
          family != NotebookFamily.homeCare &&
          (status == null || family == NotebookFamily.orders)
      ? notebookRowDue(context, template, body, DateTime.now())
      : null;

  final alert = note?.alert ?? due?.alert ?? false;
  // The date is the record's own time; the state is a tag on its name.
  // Putting both on one grey line left three facts competing at the same
  // weight, and the one a person scans for was the hardest to find.
  final course = notebookCourseProgress(body, sessionNumbers[record.id]);
  final reading = notebookReadingProgress(body);
  final pages = reading == null
      ? null
      : notebookScreenStrings(context, 'readingPages', {
          'current': reading.current,
          'total': reading.total,
        });
  final meta = [
    if (date != null && template.titleKey != template.dateKey && !stamped)
      nexModuleDateLabel(context, date),
    if (course != null)
      notebookScreenStrings(context, 'sessionOfTotal', {
        'n': course.current,
        'm': course.total,
      }),
    ?pages,
    // An order's due date comes before its stage: the deadline is the
    // fact a person acts on, and the stage is the one they read after.
    if (family == NotebookFamily.orders) ...[
      ?due?.text,
      if (status != null) status.label.inContext(context),
    ] else ...[
      if (status != null) status.label.inContext(context),
      ?due?.text,
    ],
    if (note != null && !journalPage) note.text,
  ];
  final journals = family == NotebookFamily.journals;
  // The state lives at the end of the row, where an order's money does:
  // one place to look for «how is this doing», and it can never squeeze the
  // name it belongs to, however large the type.
  final stateTag = notebookRowState(context, family, template, body, done);
  final mood = journals ? notebookMoodOf(body) : null;
  // A home notebook's recurring care is completed from its own row: the
  // tick stands where the work is, not inside the page that describes it.
  final cycle = family == NotebookFamily.homeCare &&
          notebookRecurrence(template) != null &&
          !done &&
          !state._archive
      ? IconButton(
          key: ValueKey('notebook-cycle-${record.id}'),
          tooltip: notebookScreenStrings(context, 'cycleTitle'),
          icon: const Icon(Icons.task_alt_outlined),
          onPressed: () => state._completeCycle(template, record),
        )
      : null;
  final end =
      cycle ??
      (mood != null
          ? Tooltip(
              key: ValueKey('notebook-mood-${record.id}'),
              message: _notebookMoodLabel(context, mood),
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _notebookMoodColor(context, mood),
                ),
              ),
            )
          : null) ??
      trailing ??
      (stateTag == null
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: NexSpacing.sm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: stateTag,
              ),
            ));
  // How far along the row's own story is: a book through its pages, a
  // session through its course. The words above it already say the
  // numbers; the bar is the same fact at a glance.
  final progress = reading?.rate ?? course?.rate;
  return NexGroupedRow(
    index: i,
    count: count,
    child: InkWell(
      key: ValueKey('notebook-page-${record.id}'),
      onTap: () => state._edit(record),
      onLongPress: () =>
          _notebookShareRecord(context, template, record.body),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: NexSpacing.md,
            vertical: NexSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (leading case final mark?) ...[
                    mark,
                    const SizedBox(width: NexSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          heading,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: done ? muted : null,
                          ),
                        ),
                        if (meta.isNotEmpty)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(top: 2),
                            child: Text(
                              meta.join(' · '),
                              key: ValueKey('notebook-note-${record.id}'),
                              maxLines: journals ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: alert
                                    ? theme.colorScheme.error
                                    : muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!stackMoney) ?end,
                ],
              ),
              if (progress != null)
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      top: NexSpacing.xs,
                    ),
                    child: LinearProgressIndicator(
                      key: ValueKey('notebook-progress-${record.id}'),
                      value: progress,
                      minHeight: 3,
                    ),
                  ),
                ),
              if (stackMoney) ?trailing,
            ],
          ),
        ),
      ),
    ),
  );
}

/// A journal's first-page questions: one a day, in both languages, in the
/// order they are asked. A new day moves to the next one; a notebook with a
/// question still unanswered keeps asking something new.
const notebookJournalPrompts = <NotebookWords>[
  (en: 'What is one thing worth remembering from today?', fa: 'یک چیز که ارزش به یاد سپردن دارد، چیست؟'),
  (en: 'Who made your day a little lighter?', fa: 'چه کسی امروز روزتان را کمی سبک‌تر کرد؟'),
  (en: 'What would you like more of this week?', fa: 'این هفته بیشترِ چه چیزی را می‌خواهید؟'),
  (en: 'What did you learn about yourself today?', fa: 'امروز چه چیزی دربارهٔ خودتان فهمیدید؟'),
  (en: 'What are you grateful for right now?', fa: 'همین حالا بابت چه چیزی قدردانید؟'),
  (en: 'If today had a title, what would it be?', fa: 'اگر امروز یک عنوان داشت، چه بود؟'),
];
