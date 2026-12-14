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
  Map<String, NotebookTemplate>? templates,
]) =>
    (templates != null && templates[record.body['template']] != null
        ? notebookRecordDay(
            record.body,
            template: templates[record.body['template']],
          )
        : notebookDay(dateKey == null ? null : record.body[dateKey])) ??
    fallback ??
    record.updatedAt;

/// The day a week begins: Saturday where the solar calendar is read, Monday
/// elsewhere. A home-care notebook is looked at week by week, so one entry
/// falls in the same week whichever calendar is being read.
DateTime notebookWeekStart(DateTime day, {required bool solar}) {
  final start = solar ? DateTime.saturday : DateTime.monday;
  return DateTime(day.year, day.month, day.day - (day.weekday - start) % 7);
}

/// The stable ids of the shared client list, folded name by name.
///
/// Building it once per list is what lets a row note, a list and a recap
/// resolve identity the same way: a record keeps the id it was saved with,
/// and a legacy name-only record joins the one client that has that name.
Map<String, Set<String>> notebookClientIdsByName(List<ModuleRecord> clients) {
  final idsByName = <String, Set<String>>{};
  for (final client in clients) {
    final name = notebookClientId(notebookText(client.body['person']));
    if (name.isNotEmpty) (idsByName[name] ??= <String>{}).add(client.id);
  }
  return idsByName;
}

/// The key one record is grouped under, given the ids of the shared list.
///
/// The stable id is what keeps two customers with one name apart. A legacy
/// visit carries only a name, so it joins a client only when exactly one
/// client has that name; an ambiguous name is left unassigned rather than
/// given to the wrong person. Without a client list — a notebook that has no
/// shared customers — the name remains the only thing a record is known by.
String notebookClientVisitKey(
  Map<String, Object?> body,
  Map<String, Set<String>>? idsByName,
) {
  if (idsByName == null) return notebookClientKey(body);
  final person = body['person'];
  final name = notebookClientId(
    notebookText(person is Map ? person['name'] : person),
  );
  final id = notebookText(notebookMap(person)['id']);
  if (id.isNotEmpty) return 'id:$id';
  if (name.isEmpty) return '';
  final ids = idsByName[name];
  if (ids == null) return 'name:$name';
  return ids.length == 1 ? 'id:${ids.single}' : '';
}

/// Every visit of one client, newest first, so «سارا» and «سارا » are one
/// person through an unambiguous name while two customers who share a name
/// keep their own visits.
Map<String, List<ModuleRecord>> notebookVisitsByClient(
  List<ModuleRecord> pages, {
  String? dateKey = 'visitDate',
  List<ModuleRecord> clients = const [],
  Map<String, NotebookTemplate>? templates,
}) => notebookVisitsByClientIndex(
  pages,
  dateKey: dateKey,
  idsByName: clients.isEmpty ? null : notebookClientIdsByName(clients),
  templates: templates,
);

/// [notebookVisitsByClient] over an index already built by
/// [notebookClientIdsByName], for a screen that resolves the same customers
/// row by row without rebuilding the index for every one of them.
Map<String, List<ModuleRecord>> notebookVisitsByClientIndex(
  List<ModuleRecord> pages, {
  String? dateKey = 'visitDate',
  Map<String, Set<String>>? idsByName,
  Map<String, NotebookTemplate>? templates,
}) {
  final grouped = <String, List<ModuleRecord>>{};
  for (final page in pages) {
    if (page.body['archived'] == true) continue;
    final key = notebookClientVisitKey(page.body, idsByName);
    if (key.isEmpty) continue;
    (grouped[key] ??= []).add(page);
  }
  for (final visits in grouped.values) {
    visits.sort((a, b) {
      final byDay = _notebookDayOf(
        b,
        dateKey,
        null,
        templates,
      ).compareTo(_notebookDayOf(a, dateKey, null, templates));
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

/// The previous page in the same identified course, never another person's.
ModuleRecord? notebookPreviousSession(
  NotebookTemplate template,
  ModuleRecord? record,
  List<ModuleRecord> siblings, {
  required Map<String, Object?> body,
}) {
  final course = notebookCourseKey(template, body);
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
        if (notebookCourseKey(template, candidate.body) != course) {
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
    'first',
    'notes',
    'details',
    'opinion',
    'quote',
    'brief',
  ]) {
    final value = _notebookEchoValue(template, key, body[key]);
    if (value.isNotEmpty) return value;
  }
  for (final field in template.fields) {
    if (field.input != NotebookInput.notes) continue;
    // A field the person has hidden is not echoed from: the list reads the
    // form as it was arranged, the same as the editor does.
    if (field.hidden) continue;
    final value = _notebookEchoValue(template, field.key, body[field.key]);
    if (value.isNotEmpty) return value;
  }
  return '';
}

/// What one field's value reads as, as a line of prose: a text as itself,
/// a table as one line a row — the row's own columns in their own order —
/// because a formula's story is its rows, and «[object]» is not a story
/// anybody can hand over.
String _notebookEchoValue(
  NotebookTemplate template,
  String key,
  Object? value,
) {
  final field = template.fields.where((field) => field.key == key).firstOrNull;
  if (field != null && field.input == NotebookInput.rows) {
    final lines = [
      for (final row in notebookRows(value))
        [
          for (final column in field.columns)
            if (notebookText(row[column.key]).isNotEmpty)
              notebookText(row[column.key]),
        ].join(' · '),
    ].where((line) => line.isNotEmpty).join(' · ');
    return notebookExcerpt(lines);
  }
  return notebookExcerpt(value);
}

/// The craft line of a salon visit (2.9.18): what the person's own hands
/// did last time — the style, the colour formula, the materials — read
/// from the fields the notebook itself says repeat. The service's own
/// name is not repeated (the row already leads with it), the hidden fields
/// are not echoed from, and rows read as one line a row.
String notebookVisitCraft(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final parts = <String>[];
  for (final key in template.repeatVisitFields ?? const <String>[]) {
    if (key == 'service') continue;
    final field = template.fields
        .where((field) => field.key == key)
        .firstOrNull;
    if (field == null || field.hidden) continue;
    final value = _notebookEchoValue(template, key, body[key]);
    if (value.isNotEmpty) parts.add(value);
  }
  return notebookExcerpt(parts.join(' · '));
}

/// How many picture references a record holds — the before, the after, the
/// map — for the badge a client's history marks each visit with.
int notebookPhotoCount(NotebookTemplate template, Map<String, Object?> body) {
  var count = 0;
  for (final field in template.fields) {
    if (field.input != NotebookInput.photo &&
        field.input != NotebookInput.reference) {
      continue;
    }
    if (notebookText(body[field.key]).isNotEmpty) count++;
  }
  return count;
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
  Map<String, Set<String>>? clientsByName,
}) {
  final words = notebookScreenStrings;
  switch (family) {
    case NotebookFamily.beauty:
      final key = notebookClientVisitKey(record.body, clientsByName);
      final day = _notebookDayOf(record, template.dateKey);
      final history =
          visitsByClient ??
          notebookVisitsByClientIndex(
            siblings,
            dateKey: template.dateKey,
            idsByName: clientsByName,
          );
      final earlier = [
        for (final visit in history[key] ?? const <ModuleRecord>[])
          if (visit.id != record.id &&
              notebookVisitNoService(visit.body) == null &&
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
    if (!field.due ||
        field.hidden ||
        notebookDueFieldDone(template, field.key, body)) {
      continue;
    }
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
    // A course that promises its own total says how far it has run in the
    // mark itself — «۴/۱۲» — read at a glance the way a person counts a
    // program, and the plain number stays for a course that is open-ended.
    final total = notebookCourseTotal(record.body);
    final shown = total == null
        ? nexDigits('$sessionNumber', persian: persian)
        : nexDigits('$sessionNumber/$total', persian: persian);
    return Semantics(
      label: total == null
          ? words(context, 'sessionNumber', {'n': sessionNumber})
          : words(context, 'sessionOfTotal', {
              'n': sessionNumber,
              'total': total,
            }),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          shown,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style:
              (total == null
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.labelMedium)
                  ?.copyWith(color: hue ?? muted),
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
  Map<String, Object?> body, {
  bool fullWidth = false,
}) {
  if (family != NotebookFamily.orders) return null;
  // The whole ledger hides with the amounts: a balance alone, of a total
  // nobody can see, is arithmetic without a sum — the row keeps its stage
  // in the line under its name and hides the numbers as one thing.
  if (notebookAmountsHidden(context)) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: NexSpacing.sm),
      child: Text(
        notebookMaskedAmount,
        semanticsLabel: notebookScreenStrings(context, 'amountHidden'),
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
  final settlement = notebookOrderSettlement(body);
  final total = settlement.total;
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final muted = theme.colorScheme.onSurfaceVariant;
  final l10n = AppLocalizations.of(context);
  final words = notebookScreenStrings;
  Widget mark(
    IconData icon,
    String text,
    Color color, {
    bool prominent = false,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: prominent ? 16 : 14, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: fullWidth ? null : (prominent ? 2 : 1),
          overflow: fullWidth ? TextOverflow.visible : TextOverflow.ellipsis,
          textAlign: fullWidth ? TextAlign.start : TextAlign.end,
          style:
              (prominent
                      ? theme.textTheme.labelMedium
                      : theme.textTheme.labelSmall)
                  ?.copyWith(color: color),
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
      prominent: true,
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
  final amounts = Column(
    crossAxisAlignment: fullWidth
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        nexTomanText(amount, l10n),
        maxLines: fullWidth ? null : 1,
        overflow: fullWidth ? TextOverflow.visible : TextOverflow.ellipsis,
        textAlign: fullWidth ? TextAlign.start : TextAlign.end,
        style: theme.textTheme.labelLarge,
      ),
      ?stateLine,
    ],
  );
  if (fullWidth) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
      child: amounts,
    );
  }
  return ConstrainedBox(
    // Keep room for the title on regular rows. Compact rows stack the ledger.
    constraints: const BoxConstraints(maxWidth: 128),
    child: Padding(
      padding: const EdgeInsetsDirectional.only(
        start: NexSpacing.sm,
        end: NexSpacing.xs,
      ),
      child: amounts,
    ),
  );
}
