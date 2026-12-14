part of 'notebook_screen.dart';

/// The reminder controls for a notebook record:
/// 1. Automatic reminder (synced to this record's date and time when saved:
///    off, at its time, 1 hour before, 1 day before).
/// 2. Custom date & time reminder (for saved records: one-time alarm at any
///    date and time the person picks).
///
/// The two modes are labeled clearly and mutually exclusive by default so a
/// person never sets both by accident and gets duplicate notifications.
class _NotebookReminderSection extends StatefulWidget {
  const _NotebookReminderSection({
    required this.template,
    required this.raw,
    required this.choice,
    required this.onChoice,
    this.reminderFields = const {},
    this.onReminderFields,
    this.store,
    this.kind = 'page',
    this.recordId,
    this.initial,
    this.onCustomSet,
  });

  final NotebookTemplate template;
  final Map<String, Object?> raw;
  final String choice;
  final ValueChanged<String> onChoice;
  final Set<String> reminderFields;
  final ValueChanged<Set<String>>? onReminderFields;

  /// The record's own store, id and day: present only on a record that
  /// exists, where the generic reminder control can offer a reminder of
  /// the record's own choosing — a moment of its own, beside the leads.
  final NexModuleStore? store;
  final String kind;
  final String? recordId;
  final DateTime? initial;

  /// Called when the person picks a custom date & time reminder so the editor
  /// can disarm any automatic lead reminder and prevent duplicate alerts.
  final ValueChanged<DateTime>? onCustomSet;

  @override
  State<_NotebookReminderSection> createState() =>
      _NotebookReminderSectionState();
}

class _NotebookReminderSectionState extends State<_NotebookReminderSection> {
  DateTime? _customAt;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCustom());
  }

  @override
  void didUpdateWidget(_NotebookReminderSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recordId != widget.recordId ||
        oldWidget.store != widget.store) {
      unawaited(_loadCustom());
    }
  }

  Future<void> _loadCustom() async {
    final store = widget.store;
    final id = widget.recordId;
    if (store == null || id == null) return;
    try {
      final stored = await store.get('__reminder', '${widget.kind}:$id');
      final atRaw = stored?['at'];
      final at = atRaw is String ? DateTime.tryParse(atRaw) : null;
      if (mounted) {
        setState(() {
          _customAt = at != null && at.isAfter(DateTime.now()) ? at : null;
        });
      }
    } catch (_) {
      // Quietly ignore; custom reminder status is advisory.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = notebookScreenStrings;
    final l10n = AppLocalizations.of(context);
    final persian = NexModuleStrings.persian(context);
    final leads = [
      for (final lead in NotebookReminderLead.values)
        (key: lead.key, label: lead.label.inContext(context)),
    ];
    final dueFields = notebookReminderDueFields(widget.template);
    final multiDue = dueFields.length > 1;
    final schedule = notebookReminderSchedule(widget.template, {
      ...widget.raw,
      'remind': true,
      'reminderLead': widget.choice == 'off' ? 'at' : widget.choice,
      if (multiDue) 'reminderFields': widget.reminderFields.toList(),
    });
    final hasUpcoming = schedule.isNotEmpty;
    final customAt = _customAt;
    return Padding(
      key: const ValueKey('notebook-reminder'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: NexSpacing.xs),
              Expanded(
                child: Text(
                  words(context, 'reminder'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            words(context, 'reminderAutoNote'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.xs),
          NexAdaptiveSegments<String>(
            segments: [
              ButtonSegment(
                value: 'off',
                icon: const Icon(Icons.notifications_off_outlined),
                label: Text(words(context, 'reminderOff')),
              ),
              for (final lead in leads)
                ButtonSegment(value: lead.key, label: Text(lead.label)),
            ],
            selected: {widget.choice},
            onSelectionChanged: (selection) => widget.onChoice(selection.first),
          ),
          if (widget.choice != 'off' && multiDue)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Wrap(
                spacing: NexSpacing.xs,
                runSpacing: NexSpacing.xs,
                children: [
                  for (final field in dueFields)
                    FilterChip(
                      key: ValueKey('notebook-reminder-field-${field.key}'),
                      label: Text(field.label.inContext(context)),
                      selected: widget.reminderFields.contains(field.key),
                      onSelected: widget.onReminderFields == null
                          ? null
                          : (selected) {
                              final next = {...widget.reminderFields};
                              if (selected) {
                                next.add(field.key);
                              } else {
                                next.remove(field.key);
                              }
                              widget.onReminderFields!(next);
                            },
                    ),
                ],
              ),
            ),
          if (widget.choice != 'off' && hasUpcoming)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in schedule)
                    Text(
                      multiDue && item.label != null
                          ? words(context, 'reminderRingsFor', {
                              'label': item.label!.inContext(context),
                              'when': nexDueWhen(l10n, item.at, DateTime.now()),
                            })
                          : words(context, 'reminderRings', {
                              'when': nexDueWhen(l10n, item.at, DateTime.now()),
                            }),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          if (widget.choice != 'off' && !hasUpcoming)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Text(
                words(context, 'reminderNeedFuture'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (widget.choice != 'off' && hasUpcoming && customAt != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Text(
                key: const ValueKey('notebook-reminder-replace-note'),
                words(context, 'reminderWillReplaceCustom'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          // A record that exists can ask for a custom one-time reminder at a
          // moment of its own choosing. Setting it turns off any automatic
          // lead reminder so the person never receives duplicate alerts.
          if (widget.store != null && widget.recordId != null) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.sm),
              child: Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant,
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.sm),
              child: Row(
                children: [
                  Icon(
                    Icons.alarm_add_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Expanded(
                    child: Text(
                      words(context, 'reminderCustomTitle'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              words(context, 'reminderCustomNote'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (customAt != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
                child: Text(
                  key: const ValueKey('notebook-reminder-custom-status'),
                  words(context, 'reminderCustomSetAt', {
                    'date': nexModuleDateLabel(context, customAt),
                    'time': nexDigits(
                      '${nexPad2(customAt.hour)}:${nexPad2(customAt.minute)}',
                      persian: persian,
                    ),
                  }),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: NexModuleReminderControl(
                  store: widget.store!,
                  sourceKind: widget.kind,
                  sourceId: widget.recordId!,
                  body: notebookReminderText(
                    widget.template,
                    widget.raw,
                    persian: persian,
                    solar: NexModuleCalendar.solarOf(context),
                  ),
                  initial: widget.initial,
                  onSet: (at) {
                    setState(() => _customAt = at);
                    widget.onCustomSet?.call(at);
                  },
                  onCleared: () => setState(() => _customAt = null),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
