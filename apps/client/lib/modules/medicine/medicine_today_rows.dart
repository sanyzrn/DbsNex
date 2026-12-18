part of 'medicine_today_page.dart';

const _doseButtonSize = Size(0, 48);

extension _MedicineTodayRows on _MedicineTodayPageState {
  Widget _nextDose(
    BuildContext context,
    _DoseSlot? slot, {
    required bool allLogged,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = medicineStrings;
    if (slot == null) {
      return NexPanel(
        child: Row(
          children: [
            Icon(
              allLogged ? Icons.task_alt_rounded : Icons.schedule_outlined,
              color: scheme.primary,
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Text(
                s(context, allLogged ? 'todayAllDone' : 'noUpcomingToday'),
                style: theme.textTheme.titleMedium,
              ),
            ),
          ],
        ),
      );
    }
    final accent = nexModuleAccent(context, 'medicine');
    final tint = Color.alphaBlend(
      accent.withValues(alpha: 0.14),
      scheme.surfaceContainerLow,
    );
    final ink = nexReadableOn(accent, tint);
    final body = slot.medicine.body;
    final time = MedicineFields.hm(context, slot.at);
    final largeText = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final timeStyle = largeText
        ? theme.textTheme.headlineMedium
        : theme.textTheme.headlineLarge;
    final nameStyle = largeText
        ? theme.textTheme.titleMedium
        : theme.textTheme.titleLarge;
    final nameInk = nexReadableOn(scheme.onSurface, tint);
    final detailInk = nexReadableOn(scheme.onSurfaceVariant, tint);
    return NexSurface(
      key: const ValueKey('medicine-today-next'),
      color: tint,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule_rounded, color: ink, size: 18),
                const SizedBox(width: NexSpacing.xs),
                Expanded(
                  child: Text(
                    s(context, 'nextUp'),
                    style: theme.textTheme.labelLarge?.copyWith(color: ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              time,
              semanticsLabel: s(context, 'scheduledTime', {'time': time}),
              style: timeStyle?.copyWith(color: ink),
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              MedicineModels.readString(body, 'name'),
              style: nameStyle?.copyWith(color: nameInk),
            ),
            if (_doseDetails(body) case final details?)
              Text(
                details,
                style: theme.textTheme.bodyMedium?.copyWith(color: detailInk),
              ),
          ],
        ),
      ),
    );
  }

  Widget _todayProgress(
    BuildContext context, {
    required int total,
    required int logged,
  }) {
    final theme = Theme.of(context);
    final caption = medicineStrings(context, 'todayProgress', {
      'logged': logged,
      'total': total,
    });
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              Text(
                medicineStrings(context, 'todaySchedule'),
                style: theme.textTheme.titleMedium,
              ),
              Text(
                caption,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: logged / total,
              minHeight: NexSpacing.xs,
              borderRadius: BorderRadius.circular(NexRadius.xs),
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _slotRow(BuildContext context, _DoseSlot slot, DateTime minute) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = medicineStrings;
    final body = slot.medicine.body;
    final log = slot.log;
    final taken = log?.body['action'] == MedicineModels.taken;
    final recorded = log == null
        ? null
        : MedicineModels.readDoseRecordedAt(log.body)?.toLocal();
    final busy = _busySlots.contains(_slotKey(slot));
    final key = '${slot.day}-${slot.medicine.id}-${slot.time}';
    final (label, icon, fill, foreground) = switch ((log != null, taken)) {
      (true, true) => (
        'statusTaken',
        Icons.check_circle_outline_rounded,
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      (true, false) => (
        'statusSkipped',
        Icons.remove_circle_outline_rounded,
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      _ when slot.at.isBefore(minute) => (
        'statusUnlogged',
        Icons.history_rounded,
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _ => (
        slot.at == minute ? 'statusDue' : 'statusUpcoming',
        Icons.schedule_rounded,
        scheme.surfaceContainerHigh,
        scheme.onSurface,
      ),
    };
    final ink = nexReadableOn(foreground, fill);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexPanel(
        key: ValueKey('medicine-today-panel-$key'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              key: ValueKey('medicine-today-$key'),
              onTap: () => unawaited(_open(slot.medicine)),
              borderRadius: BorderRadius.circular(NexRadius.sm),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            MedicineModels.readString(body, 'name'),
                            style: theme.textTheme.titleMedium,
                          ),
                          if (_doseDetails(body) case final details?)
                            Text(
                              details,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: NexSpacing.xs),
                    Icon(
                      Directionality.of(context) == TextDirection.rtl
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              children: [
                Text(
                  s(context, 'scheduledTime', {
                    'time': MedicineFields.hm(context, slot.at),
                  }),
                  style: theme.textTheme.bodyMedium,
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(NexRadius.lg),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NexSpacing.sm,
                      vertical: NexSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: ink),
                        const SizedBox(width: NexSpacing.xs),
                        Flexible(
                          child: Text(
                            s(context, label),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (log != null) ...[
              const SizedBox(height: NexSpacing.xs),
              Text(
                recorded == null
                    ? s(context, 'recordedTimeUnknown')
                    : s(context, 'recordedTime', {
                        'time': _recordedTime(context, slot.at, recorded),
                      }),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: NexSpacing.sm),
            if (log == null)
              Wrap(
                spacing: NexSpacing.sm,
                runSpacing: NexSpacing.xs,
                children: [
                  FilledButton.tonalIcon(
                    key: ValueKey('medicine-today-taken-$key'),
                    style: FilledButton.styleFrom(minimumSize: _doseButtonSize),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(s(context, 'recordTaken')),
                    onPressed: busy
                        ? null
                        : () => unawaited(_log(slot, MedicineModels.taken)),
                  ),
                  TextButton(
                    key: ValueKey('medicine-today-skipped-$key'),
                    style: TextButton.styleFrom(minimumSize: _doseButtonSize),
                    onPressed: busy
                        ? null
                        : () => unawaited(_log(slot, MedicineModels.skipped)),
                    child: Text(s(context, 'recordSkipped')),
                  ),
                ],
              )
            else
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  key: ValueKey('medicine-today-correct-$key'),
                  style: TextButton.styleFrom(minimumSize: _doseButtonSize),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(s(context, 'deleteTodayLog')),
                  onPressed: busy
                      ? null
                      : () => unawaited(_confirmLogDeletion(slot, log.id)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _doseDetails(Map<String, Object?> body) {
    final details = [
      MedicineModels.readPerson(body),
      MedicineModels.readString(body, 'strength').trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
    return details.isEmpty ? null : details;
  }

  String _recordedTime(
    BuildContext context,
    DateTime scheduled,
    DateTime recorded,
  ) {
    final time = MedicineFields.hm(context, recorded);
    return DateUtils.isSameDay(scheduled, recorded)
        ? time
        : medicineStrings(context, 'loggedAt', {
            'date': nexModuleDateLabel(context, recorded),
            'time': time,
          });
  }
}
