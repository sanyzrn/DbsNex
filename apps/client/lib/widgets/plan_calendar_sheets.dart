import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/daily_nudge.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../platform/reminders.dart';
import '../screens/scheduled_screen.dart';
import 'collection_page.dart';
import 'due_label.dart';
import 'feature_label.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';
import 'nex_shelf.dart';
import 'nex_time_picker.dart';
import 'plan_calendar_model.dart';
import 'schedule_picker.dart';

/// Snapshot of all core Nex records shown on the Plan calendar.
typedef NexPlanRecords = ({
  List<NexCommitment> commitments,
  List<ScheduledNote> scheduledNotes,
  List<Note> reminderNotes,
  List<Note> archiveReturns,
});

/// Reads all core Nex scheduled records together, releasing any due scheduled
/// notes first so already-arrived notes never appear as still waiting.
Future<NexPlanRecords> nexLoadPlanRecords(NexServices services) async {
  await services.releaseDueNotes();
  final (commitments, scheduled, reminders, setAside) = await (
    services.commitments(),
    services.scheduledNotes(),
    services.reminderNotes(),
    services.listSetAside(),
  ).wait;
  return (
    commitments: commitments,
    scheduledNotes: scheduled,
    reminderNotes: reminders,
    archiveReturns: [
      for (final note in setAside)
        if (note.setAsideUntil != null) note,
    ],
  );
}

/// Opens a note from the Plan calendar without executing any scheduled action.
Future<void> nexOpenPlanNote(
  BuildContext context, {
  required NexServices services,
  required Note note,
}) => nexOpenNoteFromCollection(
  context,
  services: services,
  preferences: services.preferences,
  note: note,
);

/// Shared visual identity for each [PlanEntryKind] across calendar dots,
/// filter chips, agenda badges and control sheets.
({String label, String shortLabel, IconData icon, Color color})
nexPlanKindStyle(BuildContext context, PlanEntryKind kind) {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  return switch (kind) {
    PlanEntryKind.recurring => (
      label: nexLabel(context, 'Recurring item', 'تکرارشونده'),
      shortLabel: nexLabel(context, 'Recurring items', 'تکرارشونده'),
      icon: Icons.event_repeat_outlined,
      color: scheme.primary,
    ),
    PlanEntryKind.scheduledNote => (
      label: nexLabel(context, 'Scheduled note', 'یادداشت زمان‌بندی‌شده'),
      shortLabel: nexLabel(context, 'Scheduled notes', 'یادداشت زمان‌بندی‌شده'),
      icon: Icons.schedule_send_outlined,
      color: NexHue.sky.on(context),
    ),
    PlanEntryKind.noteReminder => (
      label: nexLabel(context, 'Note reminder', 'یادآور یادداشت'),
      shortLabel: nexLabel(context, 'Reminders', 'یادآورها'),
      icon: Icons.notifications_outlined,
      color: NexHue.teal.on(context),
    ),
    PlanEntryKind.archiveReturn => (
      label: nexLabel(context, 'Archive return', 'بازگشت از بایگانی'),
      shortLabel: nexLabel(context, 'Archive', 'بایگانی'),
      icon: Icons.unarchive_outlined,
      color: NexHue.amber.on(context),
    ),
    PlanEntryKind.dailyNudge => (
      label: l10n.nudgeTitle,
      shortLabel: l10n.nudgeTitle,
      icon: Icons.wb_twilight_outlined,
      color: NexHue.slate.on(context),
    ),
  };
}

/// Opens controls for a scheduled note without delivering it.
///
/// Returns true if the note was rescheduled, delivered, discarded, or the full
/// Scheduled screen was opened (so the caller reloads).
Future<bool> nexShowScheduledNoteSheet(
  BuildContext context, {
  required NexServices services,
  required ScheduledNote note,
}) async {
  final choice = await nexShowSheet<String>(
    context: context,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final l10n = AppLocalizations.of(ctx);
      final preview = NexMarkdownText.preview(note.content).trim();
      final accent = NexHue.sky.on(ctx);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          NexSpacing.md,
          NexSpacing.xs,
          NexSpacing.md,
          NexSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(NexRadius.md),
                  ),
                  child: Icon(Icons.schedule_send_outlined, color: accent),
                ),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nexLabel(
                          ctx,
                          'Scheduled note',
                          'یادداشت زمان‌بندی‌شده',
                        ),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.scheduledArrives(
                          nexDueExact(
                            ctx,
                            note.releaseAt.toLocal(),
                            solarCalendar: services.solarCalendar,
                          ),
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (preview.isNotEmpty) ...[
              const SizedBox(height: NexSpacing.md),
              Container(
                padding: const EdgeInsets.all(NexSpacing.md),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                ),
                child: Text(
                  preview,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  textDirection: nexDirectionOf(preview),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
            const SizedBox(height: NexSpacing.sm),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: Text(l10n.scheduledChangeTime),
              onTap: () => Navigator.pop(ctx, 'reschedule'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.send_outlined, color: accent),
              title: Text(l10n.scheduledSendNow),
              onTap: () => Navigator.pop(ctx, 'send'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.list_alt_outlined),
              title: Text(l10n.scheduledTitle),
              onTap: () => Navigator.pop(ctx, 'all'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_outline, color: scheme.error),
              title: Text(
                l10n.scheduledDiscard,
                style: TextStyle(color: scheme.error),
              ),
              onTap: () => Navigator.pop(ctx, 'discard'),
            ),
          ],
        ),
      );
    },
  );
  if (!context.mounted || choice == null) return false;
  switch (choice) {
    case 'reschedule':
      final when = await nexPickScheduleTime(
        context: context,
        services: services,
      );
      if (when == null) return false;
      await services.rescheduleNote(note.id, when.toUtc());
      return true;
    case 'send':
      await services.releaseScheduledNow(note.id);
      return true;
    case 'all':
      await Navigator.of(context).push<void>(
        NexPageRoute<void>(builder: (_) => ScheduledScreen(services: services)),
      );
      return true;
    case 'discard':
      final l10n = AppLocalizations.of(context);
      final ok = await nexShowDialog<bool>(
        context: context,
        builder: (dialog) => NexAlertDialog(
          title: Text(l10n.scheduledDiscard),
          content: NexDialogBody(child: Text(l10n.scheduledDiscardConfirm)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(dialog).colorScheme.error,
              ),
              child: Text(l10n.scheduledDiscard),
            ),
          ],
        ),
      );
      if (ok != true) return false;
      await services.discardScheduled(note.id);
      if (context.mounted) {
        nexShowBanner(context, message: l10n.scheduledDiscard);
      }
      return true;
    default:
      return false;
  }
}

/// Opens Daily Nudge controls directly from the Plan calendar without firing
/// any notification.
Future<void> nexShowDailyNudgeSheet(
  BuildContext context, {
  required NexServices services,
  required NexPreferences preferences,
}) async {
  Future<void> toggleNudge(BuildContext ctx, bool value) async {
    if (value && NexReminders.supported) {
      final allowed = await services.reminders.requestPermission();
      if (!ctx.mounted) return;
      if (!allowed) {
        final failure = services.reminders.lastError;
        nexShowBanner(
          ctx,
          message: failure == null
              ? AppLocalizations.of(ctx).remindDenied
              : '${AppLocalizations.of(ctx).nudgeNotScheduled} ($failure)',
          kind: NexBannerKind.failed,
        );
        return;
      }
    }
    await preferences.setDailyNudge(value);
    if (!ctx.mounted) return;
    final failure = await DailyNudge.apply(services: services);
    if (!ctx.mounted || failure == null || !value) return;
    nexShowBanner(
      ctx,
      message: AppLocalizations.of(ctx).nudgeNotScheduled,
      kind: NexBannerKind.failed,
    );
  }

  Future<void> pickTime(BuildContext ctx) async {
    final minutes = preferences.dailyNudgeMinutes;
    final picked = await nexPickTime(
      ctx,
      initial: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    await preferences.setDailyNudgeMinutes(picked.hour * 60 + picked.minute);
    if (!ctx.mounted) return;
    await DailyNudge.apply(services: services);
  }

  await nexShowSheet<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: preferences,
      builder: (ctx, _) {
        final theme = Theme.of(ctx);
        final scheme = theme.colorScheme;
        final l10n = AppLocalizations.of(ctx);
        final persian = l10n.localeName == 'fa';
        final minutes = preferences.dailyNudgeMinutes;
        final clock = nexDigits(
          MaterialLocalizations.of(ctx).formatTimeOfDay(
            TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(ctx),
          ),
          persian: persian,
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.xs,
            NexSpacing.md,
            NexSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.nudgeTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: NexSpacing.xs),
              Text(
                nexLabel(
                  ctx,
                  'Optional daily check-in. It only notifies when something is waiting or a memory matches — quiet days stay silent.',
                  'یادآوری اختیاری روزانه. فقط وقتی موردی در انتظار باشد یا خاطره‌ای برای آن روز وجود داشته باشد اعلان می‌دهد؛ روزهای خلوت ساکت می‌ماند.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: NexSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.notifications_active_outlined),
                title: Text(l10n.nudgeTitle),
                subtitle: Text(l10n.nudgeSubtitle),
                value: preferences.dailyNudge,
                onChanged: (next) => unawaited(toggleNudge(ctx, next)),
              ),
              if (preferences.dailyNudge) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: Text(l10n.nudgeTime),
                  trailing: Text(
                    clock,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  onTap: () => unawaited(pickTime(ctx)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.history_outlined),
                  title: Text(l10n.nudgeMemoriesTitle),
                  subtitle: Text(l10n.nudgeMemoriesSubtitle),
                  value: preferences.dailyNudgeMemories,
                  onChanged: (next) =>
                      unawaited(preferences.setDailyNudgeMemories(next)),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
