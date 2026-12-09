part of 'notebook_screen.dart';

/// Six notebooks that share a shell but not a way of reading a record.
///
/// A salon's page is a returning client, an order is a balance, a session is
/// the next step in a course, housework is a rhythm, a journal is a quiet
/// page and a book is a place in a reading journey. Everything here is read
/// from fields the family already stores — this file writes nothing and adds
/// no record kind, so old pages, backups and archive/restore behave as they
/// did. Only what the same record says first changes.
enum NotebookFamily {
  beauty,
  orders,
  sessions,
  homeCare,
  journals,
  library,
  plain,
}

/// Which family a module belongs to. Unknown modules keep the plain,
/// informative shell they had.
NotebookFamily notebookFamilyOf(String module) => switch (module) {
  'beauty_services' => NotebookFamily.beauty,
  'orders_projects' => NotebookFamily.orders,
  'sessions_learning' => NotebookFamily.sessions,
  'home_care' => NotebookFamily.homeCare,
  'personal_journals' => NotebookFamily.journals,
  'my_library' => NotebookFamily.library,
  _ => NotebookFamily.plain,
};

DateTime _notebookDayOf(
  ModuleRecord record,
  String? dateKey, [
  DateTime? fallback,
]) =>
    notebookDay(dateKey == null ? null : record.body[dateKey]) ??
    fallback ??
    record.updatedAt;

/// The day a week begins: Saturday where the solar calendar is read, Monday
/// elsewhere. A home-care notebook is looked at week by week, so one entry
/// falls in the same week whichever calendar is being read.
DateTime notebookWeekStart(DateTime day, {required bool solar}) {
  final start = solar ? DateTime.saturday : DateTime.monday;
  return DateTime(day.year, day.month, day.day - (day.weekday - start) % 7);
}

/// Every visit of one client, newest first, so «سارا» and «سارا » are one
/// person. Nex files customers by name: a visit saved before the shared list
/// existed carries only a name, and one saved from it carries the same name
/// and a stable id. The name is what both have, and reading the stable id
/// alone would hide the older visit from the returning client's recap.
Map<String, List<ModuleRecord>> notebookVisitsByClient(
  List<ModuleRecord> pages, {
  String? dateKey = 'visitDate',
}) {
  final grouped = <String, List<ModuleRecord>>{};
  for (final page in pages) {
    if (page.body['archived'] == true) continue;
    final key = notebookClientKey(page.body);
    if (key.isEmpty) continue;
    (grouped[key] ??= []).add(page);
  }
  for (final visits in grouped.values) {
    visits.sort((a, b) {
      final byDay = _notebookDayOf(
        b,
        dateKey,
      ).compareTo(_notebookDayOf(a, dateKey));
      return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
    });
  }
  return grouped;
}

String notebookClientKey(Map<String, Object?> body) {
  final person = body['person'];
  final name = notebookClientId(
    notebookText(person is Map ? person['name'] : person),
  );
  if (name.isNotEmpty) return name;
  final id = notebookText(notebookMap(person)['id']);
  return id.isEmpty ? '' : 'id:$id';
}

/// The number a session has in its course: one person's sessions of one
/// notebook, counted oldest first. The date comes from the record, never
/// from its edit time, so correcting an old session does not renumber the
/// course.
Map<String, int> notebookSessionNumbers(
  List<ModuleRecord> pages,
  NotebookTemplate template,
) {
  final courses = <String, List<ModuleRecord>>{};
  for (final page in pages) {
    if (page.body['archived'] == true) continue;
    if (page.body['template'] != template.key) continue;
    final who = _notebookCourseKey(template, page.body);
    if (who.isEmpty) continue;
    (courses[who] ??= []).add(page);
  }
  final numbers = <String, int>{};
  for (final sessions in courses.values) {
    sessions.sort((a, b) {
      final byDay = _notebookDayOf(
        a,
        template.dateKey,
      ).compareTo(_notebookDayOf(b, template.dateKey));
      return byDay != 0 ? byDay : a.id.compareTo(b.id);
    });
    for (final (index, session) in sessions.indexed) {
      numbers[session.id] = index + 1;
    }
  }
  return numbers;
}

String _notebookCourseKey(
  NotebookTemplate template,
  Map<String, Object?> body,
) => switch (template.titleKey) {
  'person' || 'group' => notebookClientId(template.title(body)),
  _ => '',
};

/// The previous page in the same identified course, never another person's.
ModuleRecord? notebookPreviousSession(
  NotebookTemplate template,
  ModuleRecord? record,
  List<ModuleRecord> siblings, {
  required Map<String, Object?> body,
}) {
  final course = _notebookCourseKey(template, body);
  if (course.isEmpty) return null;
  final day =
      _notebookDayOfBody(body, template.dateKey) ??
      (record?.updatedAt ?? DateTime.now());
  final eligible =
      _notebookEarlier(
        template,
        record,
        siblings,
        anchor: day,
        stableOrder: true,
      ).where((candidate) {
        if (_notebookCourseKey(template, candidate.body) != course) {
          return false;
        }
        final candidateDay = _notebookDayOf(candidate, template.dateKey);
        return record == null ||
            candidateDay.isBefore(day) ||
            (candidateDay.isAtSameMomentAs(day) &&
                candidate.id.compareTo(record.id) < 0);
      });
  return eligible.firstOrNull;
}

DateTime? _notebookDayOfBody(Map<String, Object?> body, String? key) =>
    notebookDay(key == null ? null : body[key]);

/// The visible date stamp follows the calendar, independently of digit style.
/// The month is part of it: a stamp of the day and the year alone could not
/// tell 24 Azar from 24 Farvardin, and a journal list is read by its days.
({int day, int month, int year}) notebookDayStamp(
  DateTime day, {
  required bool solar,
}) {
  if (!solar) return (day: day.day, month: day.month, year: day.year);
  final date = nexPersianDate(day);
  return (day: date.day, month: date.month, year: date.year);
}

/// Total, paid and balance of one record, through the shared order sums so
/// a single stored field never disagrees with the details below it.
({BigInt? total, BigInt? paid, BigInt? balance}) notebookMoneyReading(
  Map<String, Object?> body,
) {
  final (:total, :balance) = notebookOrderAmounts(body);
  return (
    total: total,
    paid: total == null || balance == null ? null : total - balance,
    balance: balance,
  );
}

/// One line of prose from whatever this family writes in, cut at a word
/// boundary: a record should whisper, not shout.
String notebookExcerpt(Object? value, {int max = 96}) {
  final clean = notebookText(value).replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= max) return clean;
  final cut = clean.substring(0, max);
  final space = cut.lastIndexOf(' ');
  return '${(space > max ~/ 2 ? cut.substring(0, space) : cut).trimRight()}…';
}

/// The one field that best says what happened in a record, in the family's
/// own words. A recap only; it never replaces a field's value.
String notebookRecordEcho(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  for (final key in const [
    'service',
    'result',
    'formula',
    'goal',
    'takeaway',
    'notes',
    'details',
    'opinion',
    'quote',
    'brief',
  ]) {
    final value = notebookExcerpt(body[key]);
    if (value.isNotEmpty) return value;
  }
  for (final field in template.fields) {
    if (field.input != NotebookInput.notes) continue;
    final value = notebookExcerpt(body[field.key]);
    if (value.isNotEmpty) return value;
  }
  return '';
}

/// The record's own earlier siblings of the same notebook, newest first.
List<ModuleRecord> _notebookEarlier(
  NotebookTemplate template,
  ModuleRecord? record,
  List<ModuleRecord> siblings, {
  DateTime? anchor,
  bool stableOrder = false,
}) {
  final day =
      anchor ??
      (record == null
          ? DateTime.now()
          : _notebookDayOf(record, template.dateKey));
  return [
    for (final sibling in siblings)
      if (sibling.id != record?.id &&
          sibling.body['archived'] != true &&
          sibling.body['template'] == template.key &&
          !_notebookDayOf(sibling, template.dateKey).isAfter(day))
        sibling,
  ]..sort((a, b) {
    final byDay = _notebookDayOf(
      b,
      template.dateKey,
    ).compareTo(_notebookDayOf(a, template.dateKey));
    return byDay != 0
        ? byDay
        : stableOrder
        ? b.id.compareTo(a.id)
        : b.updatedAt.compareTo(a.updatedAt);
  });
}

/// The family's second sentence under a list record, and whether it is a
/// thing that wants attention. Null leaves the row exactly as it was.
typedef NotebookRowNote = ({String text, bool alert});

NotebookRowNote? notebookRowNote(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  ModuleRecord record,
  List<ModuleRecord> siblings, {
  Map<String, List<ModuleRecord>>? visitsByClient,
}) {
  final words = notebookScreenStrings;
  switch (family) {
    case NotebookFamily.beauty:
      final key = notebookClientKey(record.body);
      final day = _notebookDayOf(record, template.dateKey);
      final history =
          visitsByClient ??
          notebookVisitsByClient(siblings, dateKey: template.dateKey);
      final earlier = [
        for (final visit in history[key] ?? const <ModuleRecord>[])
          if (visit.id != record.id &&
              !_notebookDayOf(visit, template.dateKey).isAfter(day))
            visit,
      ];
      if (earlier.isEmpty) {
        return (text: words(context, 'firstRecordedVisit'), alert: false);
      }
      // The count says this is a returning client; the day they were last
      // seen is two dates on one line beside the visit's own, and the record
      // itself already recalls it.
      return (
        text: words(context, 'earlierVisits', {'n': earlier.length}),
        alert: false,
      );
    case NotebookFamily.sessions:
      final previous = notebookPreviousSession(
        template,
        record,
        siblings,
        body: record.body,
      );
      // The number is already the mark the row begins with; saying it again
      // in words made one row look like it carried two different counts.
      if (previous == null) return null;
      return (
        text: words(context, 'buildingOn', {
          'date': nexModuleDateLabel(
            context,
            _notebookDayOf(previous, template.dateKey),
          ),
        }),
        alert: false,
      );
    case NotebookFamily.homeCare:
      final day = notebookDay(record.body[template.dateKey]);
      if (day == null) return null;
      final today = DateTime.now();
      return (
        text: nexDueWhen(AppLocalizations.of(context), day, today),
        // Something already past its day is the one row in this list a
        // person is looking for; the rest of the family is a rhythm.
        alert: day.isBefore(DateTime(today.year, today.month, today.day)),
      );
    case NotebookFamily.journals:
      final echo = notebookRecordEcho(template, record.body);
      return echo.isEmpty ? null : (text: echo, alert: false);
    case NotebookFamily.library:
      final person = notebookText(record.body['person']);
      if (person.isNotEmpty) {
        return (text: words(context, 'lentTo', {'name': person}), alert: false);
      }
      final finished = notebookDay(record.body['ended']);
      if (finished != null) {
        return (
          text: words(context, 'finishedOn', {
            'date': nexModuleDateLabel(context, finished),
          }),
          alert: false,
        );
      }
      final echo = notebookExcerpt(record.body['opinion']);
      return echo.isEmpty ? null : (text: echo, alert: false);
    case NotebookFamily.orders:
    case NotebookFamily.plain:
      return null;
  }
}

/// What a record is waiting for, when it is still open: the nearest of the
/// dates its notebook marks as due, said the way a person reads a date
/// («۳ روز دیگر», «۲ روز گذشته»). A row that would otherwise show nothing but
/// its own day is a row nobody can act on.
NotebookRowNote? notebookRowDue(
  BuildContext context,
  NotebookTemplate template,
  Map<String, Object?> body,
  DateTime now,
) {
  if (template.complete(body)) return null;
  final today = DateTime(now.year, now.month, now.day);
  DateTime? nearest;
  for (final field in template.fields) {
    if (!field.due) continue;
    final day = notebookDay(body[field.key]);
    if (day == null) continue;
    if (nearest == null || day.isBefore(nearest)) nearest = day;
  }
  if (nearest == null) return null;
  return (
    text: nexDueWhen(AppLocalizations.of(context), nearest, now),
    alert: nearest.isBefore(today),
  );
}

/// The one line that says what a notebook on the module's shelf is worth
/// opening for, read from records it already holds — the next appointment,
/// the orders still owing, the plants past their day, the book being read.
/// Null leaves the tile with its count alone.
String? notebookShelfNote(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  List<ModuleRecord> pages,
  DateTime now,
) {
  final words = notebookScreenStrings;
  final today = DateTime(now.year, now.month, now.day);
  final mine = [
    for (final page in pages)
      if (page.body['archived'] != true && page.body['template'] == template.key)
        page,
  ];
  if (mine.isEmpty) return null;
  DateTime? dayOf(ModuleRecord page) =>
      notebookDay(page.body[template.dateKey]);
  final days = [for (final page in mine) ?dayOf(page)];
  String? latest() {
    if (days.isEmpty) return null;
    return words(context, 'tileLatest', {
      'date': nexModuleDateLabel(
        context,
        days.reduce((a, b) => a.isAfter(b) ? a : b),
      ),
    });
  }
  switch (family) {
    case NotebookFamily.beauty:
      final next = [
        for (final day in days)
          if (!day.isBefore(today)) day,
      ];
      return next.isEmpty
          ? latest()
          : words(context, 'tileNext', {
              'date': nexModuleDateLabel(
                context,
                next.reduce((a, b) => a.isBefore(b) ? a : b),
              ),
            });
    case NotebookFamily.orders:
      final open = [
        for (final page in mine)
          if (notebookOrderSettlement(page.body).balance case final balance?
              when balance > BigInt.zero)
            page,
      ].length;
      return open > 0 ? words(context, 'tileOpen', {'n': open}) : latest();
    case NotebookFamily.homeCare:
      final overdue = [
        for (final page in mine)
          if (!template.complete(page.body))
            for (final field in template.fields)
              if (field.due)
                if (notebookDay(page.body[field.key]) case final day?
                    when day.isBefore(today))
                  page,
      ].length;
      return overdue > 0
          ? words(context, 'tileOverdue', {'n': overdue})
          : latest();
    case NotebookFamily.library:
      final reading = [
        for (final page in mine)
          if (notebookDay(page.body['started']) != null &&
              notebookDay(page.body['ended']) == null)
            page,
      ].length;
      return reading > 0
          ? words(context, 'tileReading', {'n': reading})
          : latest();
    case NotebookFamily.sessions:
    case NotebookFamily.journals:
    case NotebookFamily.plain:
      return latest();
  }
}

/// The mark a row begins with. What it says is the family's own: a salon
/// row is a person, a session is a number in its course, a home-care note is
/// a weekday in its week, a journal entry is its day, a book is how far it
/// has been read — and an order has no mark at all, because its money column
/// at the other end already is one.
Widget? notebookRowLeading(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  ModuleRecord record,
  int? sessionNumber,
  IconData? icon,
  Color? hue, {
  bool stampMonth = true,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final muted = scheme.onSurfaceVariant;
  final persian = NexModuleStrings.persian(context);
  final words = notebookScreenStrings;
  if (family == NotebookFamily.orders) return null;
  if (family == NotebookFamily.sessions && sessionNumber != null) {
    return Semantics(
      label: words(context, 'sessionNumber', {'n': sessionNumber}),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          nexDigits('$sessionNumber', persian: persian),
          style: theme.textTheme.titleSmall?.copyWith(color: hue ?? muted),
        ),
      ),
    );
  }
  if (family == NotebookFamily.beauty) {
    // A visit is a person. The initial is the same mark the client list
    // leads with, so the two screens read as one list of the same people.
    final name = notebookText(record.body['person']);
    if (name.isNotEmpty) {
      return Semantics(
        label: name,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.surfaceContainerHigh,
          ),
          child: Text(
            nexDigits(name.characters.first, persian: persian),
            style: theme.textTheme.titleSmall?.copyWith(color: muted),
          ),
        ),
      );
    }
  }
  if (family == NotebookFamily.homeCare) {
    final day = notebookDay(record.body[template.dateKey]);
    if (day != null) {
      return Semantics(
        label: words(context, 'weekdayFull${day.weekday}'),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NexRadius.md),
            color: (hue ?? muted).withValues(alpha: 0.16),
          ),
          child: Text(
            words(context, 'weekday${day.weekday}'),
            style: theme.textTheme.titleSmall?.copyWith(color: hue ?? muted),
          ),
        ),
      );
    }
  }
  if (family == NotebookFamily.journals) {
    final day = notebookDay(record.body[template.dateKey]);
    if (day != null) {
      final solar = NexModuleCalendar.solarOf(context);
      final stamp = notebookDayStamp(day, solar: solar);
      return Semantics(
        label: nexModuleDateLabel(context, day),
        child: SizedBox(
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
              if (stampMonth)
                Text(
                  nexDigits('${stamp.month}', persian: persian),
                  style: theme.textTheme.labelSmall?.copyWith(color: muted),
                ),
            ],
          ),
        ),
      );
    }
  }
  if (family == NotebookFamily.library) {
    final started = notebookDay(record.body['started']);
    final (glyph, label, color) = template.complete(record.body)
        ? (Icons.check, words(context, 'stateDone'), hue ?? scheme.primary)
        : started != null
        ? (
            Icons.auto_stories_outlined,
            words(context, 'stateStarted'),
            hue ?? scheme.primary,
          )
        : (Icons.bookmark_border, words(context, 'stateWaiting'), muted);
    return Semantics(
      label: label,
      child: NexIconTile(glyph, color: color),
    );
  }
  return icon == null ? null : NexIconTile(icon, color: hue);
}

/// The state a record is in, as a small tag at the end of its heading — the
/// thing a person scans a list for. An order keeps its stage in the line
/// under its name instead: the end of its row is already its money.
Widget? notebookRowState(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  Map<String, Object?> body,
  bool done,
) {
  if (family == NotebookFamily.orders) return null;
  final status = template.status?.options
      .where((option) => option.key == body[template.statusKey])
      .firstOrNull;
  if (status == null) return null;
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return Container(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: NexSpacing.xs,
      vertical: 2,
    ),
    decoration: BoxDecoration(
      // The row itself is the highest surface, so the tag has to step down
      // from it to read as a tag at all.
      color: done ? null : scheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(NexRadius.sm),
    ),
    child: Text(
      status.label.inContext(context),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}

/// The end of an order row: what was agreed, and the state of paying it back,
/// aligned as a ledger. The second line is the state in words rather than
/// another number — «Balance 0» made a settled order read like arithmetic,
/// and a row with no second line at all could be either settled or never
/// paid. Finding the order that still owes something is now a scan for
/// the open-balance mark, not a comparison of two numbers on every row.
Widget? notebookRowTrailing(
  BuildContext context,
  NotebookFamily family,
  Map<String, Object?> body,
) {
  if (family != NotebookFamily.orders) return null;
  final settlement = notebookOrderSettlement(body);
  final total = settlement.total;
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final muted = theme.colorScheme.onSurfaceVariant;
  final l10n = AppLocalizations.of(context);
  final words = notebookScreenStrings;
  Widget mark(IconData icon, String text, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: theme.textTheme.labelSmall?.copyWith(color: color),
        ),
      ),
    ],
  );
  final stateLine = switch (settlement.state) {
    // An unfinished payment row keeps the total only: the number it would
    // show is not knowable, and the card on the record says exactly why.
    NotebookOrderState.noTotal ||
    NotebookOrderState.itemsUnpriced ||
    NotebookOrderState.awaitingAmount => null,
    NotebookOrderState.partial => mark(
      Icons.schedule_outlined,
      words(context, 'balanceOf', {
        'amount': nexTomanText(settlement.balance!, l10n),
      }),
      scheme.primary,
    ),
    NotebookOrderState.settled => mark(
      Icons.check_circle_outline,
      words(context, 'settlementSettled'),
      muted,
    ),
    NotebookOrderState.unpaid => mark(
      Icons.radio_button_unchecked,
      words(context, 'rowNotPaid'),
      muted,
    ),
    NotebookOrderState.overpaid => mark(
      Icons.warning_amber_outlined,
      words(context, 'rowOverpaid', {
        'amount': nexTomanText(settlement.balance!.abs(), l10n),
      }),
      scheme.error,
    ),
  };
  // A planner that records one agreed amount and no ledger of payments has
  // no settlement to tell — but it does have a number, and a list of orders
  // that hides every figure is a list nobody can act on.
  final amount = total ?? notebookMoneyAmount(body['amountRial']);
  if (amount == null) return null;
  return ConstrainedBox(
    // Wide enough for the longest state line at this size — «Overpaid
    // 400,000 toman» — because a money figure cut off by an ellipsis is a
    // number nobody can act on.
    constraints: const BoxConstraints(maxWidth: 192),
    child: Padding(
      // A breath between the order's name and its money: the two were
      // touching, and a long title made them read as one line.
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.sm,
        0,
        0,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            nexTomanText(amount, l10n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: theme.textTheme.labelLarge,
          ),
          ?stateLine,
        ],
      ),
    ),
  );
}

/// A home-care week in seven marks, filled on the days that already have an
/// entry: the rhythm is visible before any row is read, and a gap is a
/// gentle question rather than an alarm. It names the week and says how many
/// of its days are filled, so the strip is a statement rather than a pattern
/// to work out.
class _NotebookWeekStrip extends StatelessWidget {
  const _NotebookWeekStrip({
    required this.records,
    required this.solar,
    required this.dateKey,
  });

  final List<ModuleRecord> records;
  final bool solar;
  final String? dateKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final words = notebookScreenStrings;
    final persian = NexModuleStrings.persian(context);
    final now = DateTime.now();
    final start = notebookWeekStart(now, solar: solar);
    final filled = <int>{};
    for (final record in records) {
      final day =
          notebookDay(dateKey == null ? null : record.body[dateKey]) ??
          record.updatedAt;
      if (notebookWeekStart(day, solar: solar) != start) continue;
      filled.add(
        DateTime(day.year, day.month, day.day).difference(start).inDays,
      );
    }
    final todayOffset = now.difference(start).inDays.clamp(0, 6);
    final count = nexDigits('${filled.length}/7', persian: persian);
    return Padding(
      key: const ValueKey('notebook-week-strip'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: Semantics(
        label: '${words(context, 'weekStripNote')}: $count',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    words(context, 'week'),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  count,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Row(
              children: [
                for (var offset = 0; offset < 7; offset++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: filled.contains(offset)
                                  ? scheme.primary
                                  : scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(NexRadius.sm),
                              border: offset == todayOffset
                                  ? Border.all(color: scheme.outline)
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nexDigits(
                              '${start.add(Duration(days: offset)).day}',
                              persian: persian,
                            ),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: offset == todayOffset
                                  ? scheme.onSurface
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The band that begins a place in time in a list that reads by it: a week in
/// home care, a month in a journal. The newest week says «This week»; older
/// ones say their day; a month says its own name.
class _NotebookWeekBand extends StatelessWidget {
  const _NotebookWeekBand({
    required this.week,
    required this.current,
    required this.solar,
  });

  final DateTime week;
  final DateTime current;
  final bool solar;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final previous = notebookWeekStart(
      current.subtract(const Duration(days: 7)),
      solar: solar,
    );
    final label = week == current
        ? words(context, 'week')
        : week == previous
        ? words(context, 'lastWeek')
        : words(context, 'weekOf', {'date': nexModuleDateLabel(context, week)});
    return _NotebookBand(
      label: label,
      bandKey: ValueKey('notebook-week-${notebookDateText(week)}'),
    );
  }
}

class _NotebookBand extends StatelessWidget {
  const _NotebookBand({required this.label, this.bandKey});

  final String label;
  final Key? bandKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      key: bandKey,
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.sm,
        bottom: NexSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Divider(color: theme.colorScheme.outlineVariant, height: 1),
          ),
        ],
      ),
    );
  }
}

/// The card above a record that is already saved: who this is, what came
/// before, and what the family's one number means. It replaces no field and
/// changes no value; it is the reason reopening a record feels like
/// returning to it rather than starting over.
