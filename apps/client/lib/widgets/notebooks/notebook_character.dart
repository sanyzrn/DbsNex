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
  String dateKey = 'visitDate',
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
({int day, int year}) notebookDayStamp(DateTime day, {required bool solar}) {
  if (!solar) return (day: day.day, year: day.year);
  final date = nexPersianDate(day);
  return (day: date.day, year: date.year);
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

/// The family's second sentence under a list record. Null leaves the row
/// exactly as it was.
String? notebookRowNote(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  ModuleRecord record,
  List<ModuleRecord> siblings,
  Map<String, int> sessionNumbers,
) {
  final words = notebookScreenStrings;
  switch (family) {
    case NotebookFamily.beauty:
      final key = notebookClientKey(record.body);
      final day = _notebookDayOf(record, template.dateKey);
      final earlier =
          (notebookVisitsByClient(siblings)[key] ?? const <ModuleRecord>[])
              .where((visit) => visit.id != record.id)
              .where(
                (visit) =>
                    !_notebookDayOf(visit, template.dateKey).isAfter(day),
              )
              .toList();
      if (earlier.isEmpty) return words(context, 'firstRecordedVisit');
      return '${words(context, 'earlierVisits', {'n': earlier.length})} · '
          '${words(context, 'lastSeen', {'date': nexModuleDateLabel(context, _notebookDayOf(earlier.first, template.dateKey))})}';
    case NotebookFamily.sessions:
      final number = sessionNumbers[record.id];
      final previous = notebookPreviousSession(
        template,
        record,
        siblings,
        body: record.body,
      );
      final parts = [
        if (number != null) words(context, 'sessionNumber', {'n': number}),
        if (previous != null)
          words(context, 'buildingOn', {
            'date': nexModuleDateLabel(
              context,
              _notebookDayOf(previous, template.dateKey),
            ),
          }),
      ];
      return parts.isEmpty ? null : parts.join(' · ');
    case NotebookFamily.homeCare:
      final day = notebookDay(record.body[template.dateKey]);
      return day == null
          ? null
          : nexDueWhen(AppLocalizations.of(context), day, DateTime.now());
    case NotebookFamily.journals:
      final echo = notebookRecordEcho(template, record.body);
      return echo.isEmpty ? null : echo;
    case NotebookFamily.library:
      final person = notebookText(record.body['person']);
      if (person.isNotEmpty) return words(context, 'lentTo', {'name': person});
      final finished = notebookDay(record.body['ended']);
      if (finished != null) {
        return words(context, 'finishedOn', {
          'date': nexModuleDateLabel(context, finished),
        });
      }
      final echo = notebookExcerpt(record.body['opinion']);
      return echo.isEmpty ? null : echo;
    case NotebookFamily.orders:
    case NotebookFamily.plain:
      return null;
  }
}

/// The mark a row begins with. Sessions count and journals lead with the
/// day; the other families keep their notebook's icon.
Widget? notebookRowLeading(
  BuildContext context,
  NotebookFamily family,
  NotebookTemplate template,
  ModuleRecord record,
  int? sessionNumber,
  IconData? icon,
  Color? hue,
) {
  final theme = Theme.of(context);
  final muted = theme.colorScheme.onSurfaceVariant;
  final persian = NexModuleStrings.persian(context);
  if (family == NotebookFamily.sessions && sessionNumber != null) {
    return Semantics(
      label: notebookScreenStrings(context, 'sessionNumber', {
        'n': sessionNumber,
      }),
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Text(
          nexDigits('$sessionNumber', persian: persian),
          style: theme.textTheme.titleSmall?.copyWith(color: hue ?? muted),
        ),
      ),
    );
  }
  if (family == NotebookFamily.journals) {
    final day = notebookDay(record.body[template.dateKey]);
    if (day != null) {
      final stamp = notebookDayStamp(
        day,
        solar: NexModuleCalendar.solarOf(context),
      );
      return SizedBox(
        width: 40,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              nexDigits('${stamp.day}', persian: persian),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.onSurface,
                height: 1,
              ),
            ),
            Text(
              nexDigits('${stamp.year}', persian: persian),
              style: theme.textTheme.labelSmall?.copyWith(color: muted),
            ),
          ],
        ),
      );
    }
  }
  return icon == null ? null : NexIconTile(icon, color: hue);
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
  final settlement = notebookOrderSettlement(body);
  final total = settlement.total;
  if (total == null) return null;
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
  final amounts = Column(
    crossAxisAlignment: fullWidth
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        nexTomanText(total, l10n),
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

/// A home-care week in seven marks, filled on the days that already have an
/// entry: the rhythm is visible before any row is read, and a gap is a
/// gentle question rather than an alarm.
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
    return Padding(
      key: const ValueKey('notebook-week-strip'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
      child: Semantics(
        label: notebookScreenStrings(context, 'weekStripNote'),
        child: Row(
          children: [
            for (var offset = 0; offset < 7; offset++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: filled.contains(offset)
                              ? theme.colorScheme.primary
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(NexRadius.sm),
                          border: offset == todayOffset
                              ? Border.all(color: theme.colorScheme.outline)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        nexDigits(
                          '${start.add(Duration(days: offset)).day}',
                          persian: NexModuleStrings.persian(context),
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: offset == todayOffset
                              ? theme.colorScheme.onSurface
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The band that begins a week in a home-care list. The newest says «This
/// week»; older ones say their day.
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
    final theme = Theme.of(context);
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
    return Padding(
      key: ValueKey('notebook-week-${notebookDateText(week)}'),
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
