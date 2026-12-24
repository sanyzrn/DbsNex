import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_segments.dart';
import '../../platform/display_date.dart';
import '../nex_dialog.dart';
import '../nex_time_picker.dart';
import 'planner_logic.dart';

/// Choice returned by [nexShowPlannerQuickAddSheet].
enum PlannerQuickAddKind { reminder, recurring, scheduledNote }

class PlannerQuickAddResult {
  const PlannerQuickAddResult({
    required this.kind,
    required this.title,
    required this.when,
    this.recurrence = PlannerRecurrence.once,
  });

  final PlannerQuickAddKind kind;
  final String title;
  final DateTime when;
  final PlannerRecurrence recurrence;

  NoteRepeat get repeat => recurrence.toNoteRepeat();
  NexCadence get cadence => recurrence.toCadence();
}

/// Fast single-step creator opened by the `+` FAB or a free slot in Timeline.
///
/// Manual selections for date, time, kind, and repeat always take precedence
/// over smart text suggestions.
Future<PlannerQuickAddResult?> nexShowPlannerQuickAddSheet(
  BuildContext context, {
  required DateTime initialDate,
  required TimeOfDay initialTime,
  required bool solar,
  required DateTime now,
}) => nexShowSheet<PlannerQuickAddResult>(
  context: context,
  builder: (_) => _PlannerQuickAddSheet(
    initialDate: initialDate,
    initialTime: initialTime,
    solar: solar,
    now: now,
  ),
);

class _PlannerQuickAddSheet extends StatefulWidget {
  const _PlannerQuickAddSheet({
    required this.initialDate,
    required this.initialTime,
    required this.solar,
    required this.now,
  });

  final DateTime initialDate;
  final TimeOfDay initialTime;
  final bool solar;
  final DateTime now;

  @override
  State<_PlannerQuickAddSheet> createState() => _PlannerQuickAddSheetState();
}

class _PlannerQuickAddSheetState extends State<_PlannerQuickAddSheet> {
  final _controller = TextEditingController();
  late DateTime _day = DateUtils.dateOnly(widget.initialDate);
  late TimeOfDay _time = widget.initialTime;
  PlannerQuickAddKind _kind = PlannerQuickAddKind.reminder;
  PlannerRecurrence _recurrence = PlannerRecurrence.once;
  bool _manualDate = false;
  bool _manualTime = false;
  bool _manualKind = false;
  bool _manualRecurrence = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  DateTime _effectiveDay(ParsedQuickEntry parsed) =>
      !_manualDate && parsed.day != null ? parsed.day! : _day;

  TimeOfDay _effectiveTime(ParsedQuickEntry parsed) =>
      !_manualTime && parsed.hasTime
      ? TimeOfDay(hour: parsed.hour!, minute: parsed.minute!)
      : _time;

  PlannerQuickAddKind _effectiveKind(ParsedQuickEntry parsed) =>
      !_manualKind && parsed.suggestRecurring
      ? PlannerQuickAddKind.recurring
      : _kind;

  PlannerRecurrence _effectiveRecurrence(
    ParsedQuickEntry parsed,
    PlannerQuickAddKind kind,
  ) {
    final chosen =
        !_manualRecurrence && parsed.recurrence != PlannerRecurrence.once
        ? parsed.recurrence
        : _recurrence;
    if (kind == PlannerQuickAddKind.scheduledNote) {
      return PlannerRecurrence.once;
    }
    if (kind == PlannerQuickAddKind.recurring &&
        chosen == PlannerRecurrence.once) {
      return PlannerRecurrence.daily;
    }
    if (kind == PlannerQuickAddKind.reminder &&
        chosen == PlannerRecurrence.monthly) {
      return PlannerRecurrence.once;
    }
    return chosen;
  }

  Future<void> _pickDate(DateTime current) async {
    final now = DateTime.now();
    final picked = await nexPickDate(
      context,
      initial: current,
      first: DateTime(now.year - 1),
      last: DateTime(now.year + 5),
      solar: widget.solar,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = DateUtils.dateOnly(picked);
      _manualDate = true;
    });
  }

  Future<void> _pickTime(TimeOfDay current) async {
    final picked = await nexPickTime(context, initial: current);
    if (picked == null || !mounted) return;
    setState(() {
      _time = picked;
      _manualTime = true;
    });
  }

  void _cycleRecurrence(PlannerQuickAddKind kind, PlannerRecurrence current) {
    setState(() {
      _manualRecurrence = true;
      if (kind == PlannerQuickAddKind.recurring) {
        _recurrence = switch (current) {
          PlannerRecurrence.daily => PlannerRecurrence.weekly,
          PlannerRecurrence.weekly => PlannerRecurrence.monthly,
          PlannerRecurrence.monthly ||
          PlannerRecurrence.once => PlannerRecurrence.daily,
        };
      } else {
        _recurrence = switch (current) {
          PlannerRecurrence.once => PlannerRecurrence.daily,
          PlannerRecurrence.daily => PlannerRecurrence.weekly,
          PlannerRecurrence.weekly ||
          PlannerRecurrence.monthly => PlannerRecurrence.once,
        };
      }
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = l10n.plannerQuickAddEmpty);
      return;
    }
    final parsed = planParseQuickEntry(raw, anchorDay: _day, now: widget.now);
    final d = _effectiveDay(parsed);
    final t = _effectiveTime(parsed);
    final kind = _effectiveKind(parsed);
    final recurrence = _effectiveRecurrence(parsed, kind);
    final when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (kind == PlannerQuickAddKind.scheduledNote &&
        !when.isAfter(DateTime.now())) {
      setState(() => _error = l10n.remindPast);
      return;
    }
    Navigator.pop(
      context,
      PlannerQuickAddResult(
        kind: kind,
        title: raw,
        when: when,
        recurrence: recurrence,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName.startsWith('fa');
    final parsed = planParseQuickEntry(
      _controller.text,
      anchorDay: _day,
      now: widget.now,
    );
    final day = _effectiveDay(parsed);
    final time = _effectiveTime(parsed);
    final kind = _effectiveKind(parsed);
    final recurrence = _effectiveRecurrence(parsed, kind);
    final dateText = nexReadableDate(
      day,
      solar: widget.solar,
      persian: persian,
    );
    final timeText = nexDigits(
      MaterialLocalizations.of(context).formatTimeOfDay(
        time,
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
      persian: persian,
    );
    final recurrenceLabel = switch (recurrence) {
      PlannerRecurrence.once => l10n.plannerQuickAddRepeatOnce,
      PlannerRecurrence.daily => l10n.plannerQuickAddRepeatDaily,
      PlannerRecurrence.weekly => l10n.plannerQuickAddRepeatWeekly,
      PlannerRecurrence.monthly => l10n.plannerQuickAddRepeatMonthly,
    };

    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.plannerQuickAddTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          NexAutoDirection(
            controller: _controller,
            builder: (context, direction) => TextField(
              key: const ValueKey('planner-quick-add-input'),
              controller: _controller,
              textDirection: direction,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: l10n.plannerQuickAddHint,
                errorText: _error,
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          NexAdaptiveSegments<PlannerQuickAddKind>(
            segments: [
              ButtonSegment(
                value: PlannerQuickAddKind.reminder,
                label: Text(l10n.plannerQuickAddTypeReminder),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.recurring,
                label: Text(l10n.plannerQuickAddTypeRecurring),
              ),
              ButtonSegment(
                value: PlannerQuickAddKind.scheduledNote,
                label: Text(l10n.plannerQuickAddTypeScheduled),
              ),
            ],
            selected: {kind},
            onSelectionChanged: (next) => setState(() {
              _kind = next.first;
              _manualKind = true;
              _error = null;
            }),
          ),
          const SizedBox(height: NexSpacing.sm),
          Wrap(
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              ActionChip(
                key: const ValueKey('planner-quick-add-date'),
                avatar: Icon(
                  Icons.event_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(dateText),
                onPressed: () => unawaited(_pickDate(day)),
              ),
              ActionChip(
                key: const ValueKey('planner-quick-add-time'),
                avatar: Icon(
                  Icons.schedule_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(timeText),
                onPressed: () => unawaited(_pickTime(time)),
              ),
              if (kind != PlannerQuickAddKind.scheduledNote)
                ActionChip(
                  key: const ValueKey('planner-quick-add-repeat'),
                  avatar: Icon(
                    Icons.repeat_outlined,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  label: Text(recurrenceLabel),
                  onPressed: () => _cycleRecurrence(kind, recurrence),
                ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('planner-quick-add-submit'),
            onPressed: _submit,
            icon: const Icon(Icons.add),
            label: Text(l10n.plannerQuickAddSubmit),
          ),
        ],
      ),
    );
  }
}
