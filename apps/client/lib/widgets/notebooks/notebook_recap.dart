part of 'notebook_screen.dart';

class _NotebookRecap extends StatelessWidget {
  const _NotebookRecap({
    required this.family,
    required this.template,
    required this.seed,
    required this.record,
    required this.siblings,
    this.clients = const [],
  });

  final NotebookFamily family;
  final NotebookTemplate template;
  final Map<String, Object?> seed;
  final ModuleRecord? record;
  final List<ModuleRecord> siblings;

  /// The shared client list, so a returning client's earlier visits are the
  /// ones the same identity rules give them: the stable id first, and a
  /// legacy name alone only where it names one customer.
  final List<ModuleRecord> clients;

  @override
  Widget build(BuildContext context) {
    final body = switch (family) {
      NotebookFamily.beauty => _beauty(context),
      NotebookFamily.orders => _orders(context),
      NotebookFamily.sessions =>
        notebookCourseKey(template, seed).isEmpty ? null : _sessions(context),
      NotebookFamily.homeCare => _homeCare(context),
      // A page that is already written needs no recap: the entry below it is
      // the entry. The invitation belongs to the blank one only.
      NotebookFamily.journals => record == null ? _journals(context) : null,
      NotebookFamily.library => _library(context),
      NotebookFamily.plain => null,
    };
    if (body == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      key: ValueKey('notebook-recap-${family.name}'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Container(
        padding: const EdgeInsetsDirectional.all(NexSpacing.sm),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(NexRadius.lg),
        ),
        child: body,
      ),
    );
  }

  Widget _line(
    BuildContext context,
    IconData icon,
    String text, {
    bool strong = false,
    String? semanticsLabel,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: strong
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: NexSpacing.xs),
          Expanded(
            child: Text(
              text,
              semanticsLabel: semanticsLabel,
              style: strong
                  ? theme.textTheme.bodyMedium
                  : theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _beauty(BuildContext context) {
    final words = notebookScreenStrings;
    final idsByName = notebookClientIdsByName(clients);
    final person = notebookClientVisitKey(seed, idsByName);
    if (person.isEmpty) return const SizedBox.shrink();
    final day = record == null
        ? DateTime.now()
        : _notebookDayOf(record!, template.dateKey);
    final history = notebookVisitsByClientIndex(
      siblings,
      dateKey: template.dateKey,
      idsByName: idsByName,
    );
    final earlier =
        [
          for (final visit in history[person] ?? const <ModuleRecord>[])
            if (visit.id != record?.id &&
                notebookVisitNoService(visit.body) == null &&
                visit.body['template'] == template.key &&
                !_notebookDayOf(visit, template.dateKey).isAfter(day))
              visit,
        ]..sort((a, b) {
          final byDay = _notebookDayOf(
            b,
            template.dateKey,
          ).compareTo(_notebookDayOf(a, template.dateKey));
          return byDay != 0 ? byDay : b.updatedAt.compareTo(a.updatedAt);
        });
    final last = earlier.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(
          context,
          Icons.history,
          '${words(context, 'returningClient')} · '
          '${last == null ? words(context, 'firstRecordedVisit') : words(context, 'lastSeen', {'date': nexModuleDateLabel(context, _notebookDayOf(last, template.dateKey))})}',
          strong: true,
        ),
        if (last != null)
          for (final visit in earlier.take(2))
            _line(
              context,
              Icons.event_note_outlined,
              [
                nexModuleDateLabel(
                  context,
                  _notebookDayOf(visit, template.dateKey),
                ),
                if (notebookText(visit.body['service']).isNotEmpty)
                  notebookText(visit.body['service']),
                if (notebookText(visit.body['result']).isNotEmpty)
                  notebookText(visit.body['result'])
                else if (notebookRecordEcho(template, visit.body)
                    case final echo when echo.isNotEmpty)
                  echo,
              ].join(' · '),
            ),
        if (earlier.length > 2)
          _line(
            context,
            Icons.more_horiz,
            words(context, 'earlierVisits', {'n': earlier.length}),
          ),
      ],
    );
  }

  Widget _orders(BuildContext context) {
    final reading = notebookMoneyReading(seed);
    if (reading.total == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final words = notebookScreenStrings;
    // The amounts here hide with the amounts everywhere: the recap is part
    // of the same screen, not a place the privacy forgot.
    final masked = notebookAmountsHidden(context);
    String amount(BigInt value) =>
        masked ? notebookMaskedAmount : nexTomanText(value, l10n);
    String? semanticFor(String line) => masked
        ? line.replaceAll(notebookMaskedAmount, words(context, 'amountHidden'))
        : null;
    final totalLine = words(context, 'orderTotalLine', {
      'amount': amount(reading.total!),
    });
    final paidLine = reading.paid == null
        ? null
        : words(context, 'orderPaidLine', {'amount': amount(reading.paid!)});
    final balanceLine = reading.balance == null
        ? null
        : words(context, 'orderBalanceLine', {
            'amount': amount(reading.balance!),
          });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _line(
          context,
          Icons.receipt_long_outlined,
          totalLine,
          strong: true,
          semanticsLabel: semanticFor(totalLine),
        ),
        if (paidLine != null)
          _line(
            context,
            Icons.south_west,
            paidLine,
            semanticsLabel: semanticFor(paidLine),
          ),
        if (balanceLine != null)
          _line(
            context,
            reading.balance == BigInt.zero
                ? Icons.check_circle_outline
                : Icons.north_east,
            balanceLine,
            semanticsLabel: semanticFor(balanceLine),
          ),
      ],
    );
  }

  Widget _sessions(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final persian = NexModuleStrings.persian(context);
    final numbers = notebookSessionNumbers([
      ?record,
      ...siblings.where((sibling) => sibling.id != record?.id),
    ], template);
    final number = record == null ? null : numbers[record!.id];
    final previous = notebookPreviousSession(
      template,
      record,
      siblings,
      body: seed,
    );
    final echo = previous == null
        ? ''
        : notebookRecordEcho(template, previous.body);
    // The program a course promises (2.9.19), when the record itself names
    // its total: the number of this session over it, the sessions still
    // owed, and a bar that fills with the course — the tracker a person
    // reads first, ahead of anything the fields below say.
    final progress = number == null
        ? null
        : notebookCourseProgress(seed, number);
    // The course's own attendance, as its consistency: consecutive present
    // sessions, counted only where the notebook keeps attendance at all.
    final keepsAttendance = template.fields.any(
      (field) => field.key == 'attendance' && !field.hidden,
    );
    final List<ModuleRecord> course;
    if (keepsAttendance) {
      final same =
          siblings
              .where(
                (sibling) =>
                    sibling.body['template'] == template.key &&
                    sibling.body['archived'] != true &&
                    notebookCourseKey(template, sibling.body) ==
                        notebookCourseKey(template, seed),
              )
              .toList()
            ..sort((a, b) {
              final byDay = _notebookDayOf(
                b,
                template.dateKey,
              ).compareTo(_notebookDayOf(a, template.dateKey));
              return byDay != 0 ? byDay : b.id.compareTo(a.id);
            });
      course = same;
    } else {
      course = const <ModuleRecord>[];
    }
    final streak = course.isEmpty ? 0 : notebookAttendanceStreak(course);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (progress != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  words(context, 'sessionOfTotal', {
                    'n': nexDigits('${progress.number}', persian: persian),
                    'total': nexDigits('${progress.total}', persian: persian),
                  }),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              Text(
                words(context, 'sessionsRemaining', {
                  'n': nexDigits('${progress.remaining}', persian: persian),
                }),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Padding(
            key: const ValueKey('notebook-course-progress'),
            padding: const EdgeInsetsDirectional.only(top: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(NexRadius.xs),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: progress.number / progress.total,
              ),
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (number != null && progress == null)
          _line(
            context,
            Icons.timeline,
            words(context, 'sessionNumber', {'n': number}),
            strong: true,
          ),
        if (streak >= 2)
          _line(
            context,
            Icons.local_fire_department_outlined,
            words(context, 'sessionsStreak', {
              'n': nexDigits('$streak', persian: persian),
            }),
          ),
        if (previous != null)
          _line(
            context,
            Icons.subdirectory_arrow_right,
            '${words(context, 'buildingOn', {'date': nexModuleDateLabel(context, _notebookDayOf(previous, template.dateKey))})}'
            '${echo.isEmpty ? '' : ' · $echo'}',
          ),
        if (previous == null && (number == null || number == 1))
          _line(context, Icons.timeline, words(context, 'firstSession')),
      ],
    );
  }

  Widget _homeCare(BuildContext context) {
    final words = notebookScreenStrings;
    final previous = _notebookEarlier(template, record, siblings).firstOrNull;
    final echo = previous == null
        ? ''
        : notebookRecordEcho(template, previous.body);
    return _line(
      context,
      previous == null ? Icons.spa_outlined : Icons.history,
      previous == null
          ? words(context, 'firstEntry')
          : '${words(context, 'lastTime', {'date': nexModuleDateLabel(context, _notebookDayOf(previous, template.dateKey))})}'
                '${echo.isEmpty ? '' : ' · $echo'}',
      strong: true,
    );
  }

  Widget _journals(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      notebookScreenStrings(context, 'journalQuiet'),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
    );
  }

  Widget _library(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final state = notebookText(seed['state']);
    final options = template.status?.options ?? const <NotebookOption>[];
    final muted = theme.colorScheme.onSurfaceVariant;
    final lent = notebookText(seed['person']);
    final started = notebookDay(seed['started']);
    final ended = notebookDay(seed['ended']);
    final dates = [
      if (started != null)
        words(context, 'startedOn', {
          'date': nexModuleDateLabel(context, started),
        }),
      if (ended != null)
        words(context, 'finishedOn', {
          'date': nexModuleDateLabel(context, ended),
        }),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (options.isNotEmpty)
          Row(
            children: [
              for (final (index, option) in options.indexed) ...[
                if (index > 0)
                  Expanded(
                    child: Divider(
                      color: theme.colorScheme.outlineVariant,
                      height: 1,
                    ),
                  ),
                Semantics(
                  selected: option.key == state,
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: NexSpacing.xs,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: option.key == state
                          ? theme.colorScheme.primaryContainer
                          : null,
                      borderRadius: BorderRadius.circular(NexRadius.sm),
                    ),
                    child: Text(
                      option.label.inContext(context),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: option.key == state
                            ? theme.colorScheme.onPrimaryContainer
                            : muted,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        if (dates.isNotEmpty) ...[
          const SizedBox(height: NexSpacing.xs),
          _line(context, Icons.menu_book_outlined, dates, strong: true),
        ],
        if (lent.isNotEmpty)
          _line(
            context,
            Icons.person_outline,
            words(context, 'lentTo', {'name': lent}),
          ),
      ],
    );
  }
}
