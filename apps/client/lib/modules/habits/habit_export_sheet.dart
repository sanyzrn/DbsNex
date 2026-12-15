import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'habit_insights.dart';
import 'habit_model.dart';
import 'habit_notes.dart';
import 'module.dart';

/// Export and share: a short text summary, a check-ins CSV for
/// spreadsheets, or the module's whole data as JSON. Everything is built
/// here from the person's own records and nothing leaves until they tap
/// Copy or Share.
Future<void> showHabitExportSheet(
  BuildContext context, {
  required List<Habit> habits,
  required List<HabitCheck> checks,
  required List<HabitDayNote> notes,
  required List<ModuleRecord> badges,
  required int firstDay,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) => _ExportSheet(
    habits: habits,
    checks: checks,
    notes: notes,
    badges: badges,
    firstDay: firstDay,
  ),
);

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({
    required this.habits,
    required this.checks,
    required this.notes,
    required this.badges,
    required this.firstDay,
  });

  final List<Habit> habits;
  final List<HabitCheck> checks;
  final List<HabitDayNote> notes;
  final List<ModuleRecord> badges;
  final int firstDay;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  int _format = 0;
  bool _busy = false;

  String _text(BuildContext context) {
    final now = DateTime.now();
    switch (_format) {
      case 1:
        return habitExportCsv(
          habits: widget.habits,
          checks: widget.checks,
          notes: widget.notes,
        );
      case 2:
        return habitExportJson(
          habits: widget.habits,
          checks: widget.checks,
          notes: widget.notes,
          badges: widget.badges,
          now: now,
        );
      default:
        return habitSummaryText(
          context,
          habits: widget.habits,
          checks: widget.checks,
          now: now,
          firstDay: widget.firstDay,
        );
    }
  }

  Future<void> _copy(String text) async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    try {
      await nexModuleCopyText(text);
      if (!mounted) return;
      nexShowBanner(context, message: strings(context, 'exportCopied'));
    } catch (_) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: strings(context, 'saveError'),
        kind: NexBannerKind.failed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share(String text) async {
    if (_busy) return;
    setState(() => _busy = true);
    final strings = habitsStrings;
    try {
      await nexModuleShareText(text);
    } catch (_) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: strings(context, 'saveError'),
        kind: NexBannerKind.failed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = habitsStrings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final preview = _text(context);
    final formats = [
      ('exportSummary', 'exportSummaryHint'),
      ('exportCsv', 'exportCsvHint'),
      ('exportJson', 'exportJsonHint'),
    ];
    return SafeArea(
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.sm + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings(context, 'exportTitle'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: NexSpacing.sm),
            Wrap(
              spacing: NexSpacing.xs,
              runSpacing: NexSpacing.xs,
              children: [
                for (final (i, entry) in formats.indexed)
                  ChoiceChip(
                    key: ValueKey(
                      'habit-export-${const ['summary', 'csv', 'json'][i]}',
                    ),
                    label: Text(strings(context, entry.$1)),
                    selected: _format == i,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _format = i),
                  ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
            Text(
              strings(context, formats[_format].$2),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.sm),
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(NexRadius.md),
              ),
              padding: const EdgeInsets.all(NexSpacing.sm),
              child: SingleChildScrollView(
                child: SelectableText(
                  preview,
                  key: const ValueKey('habit-export-preview'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: NexSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('habit-export-copy'),
                    onPressed: _busy ? null : () => unawaited(_copy(preview)),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(strings(context, 'exportCopy')),
                  ),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    key: const ValueKey('habit-export-share'),
                    onPressed: _busy ? null : () => unawaited(_share(preview)),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: Text(strings(context, 'exportShare')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.xs),
          ],
        ),
      ),
    );
  }
}
