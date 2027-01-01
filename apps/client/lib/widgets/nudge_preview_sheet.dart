import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/daily_nudge.dart';
import '../platform/daily_nudge_content.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import 'nex_dialog.dart';
import 'nex_shelf.dart';

/// Opens a local-only preview of what today's Daily Nudge looks like.
/// Never calls an AI provider.
Future<void> nexShowNudgePreviewSheet(
  BuildContext context, {
  required NexServices services,
  required NexPreferences preferences,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) =>
      _NudgePreviewSheet(services: services, preferences: preferences),
);

class _NudgePreviewSheet extends StatefulWidget {
  const _NudgePreviewSheet({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<_NudgePreviewSheet> createState() => _NudgePreviewSheetState();
}

class _NudgePreviewSheetState extends State<_NudgePreviewSheet> {
  late final Future<NexNudgeSnapshot> _snapshot = _load();

  Future<NexNudgeSnapshot> _load() async {
    await widget.services.settleReminderAcks();
    return widget.services.worker.nudgeSnapshot();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prefs = widget.preferences;
    final persian = l10n.localeName == 'fa';
    final minutes = prefs.dailyNudgeMinutes;
    final timeText = TimeOfDay(
      hour: minutes ~/ 60,
      minute: minutes % 60,
    ).format(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          NexSpacing.md,
          NexSpacing.sm,
          NexSpacing.md,
          NexSpacing.lg,
        ),
        child: FutureBuilder<NexNudgeSnapshot>(
          future: _snapshot,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: NexSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final raw = snapshot.data!;
            final filtered = NexNudgeSnapshot(
              notes: raw.notes,
              commitments: raw.commitments,
              hasData: raw.hasData,
              memories: prefs.dailyNudgeMemories ? raw.memories : const [],
            );
            final now = DateTime.now();
            final title =
                NexDailyNudgeContent.headline(
                  filtered,
                  now,
                  persian: persian,
                ) ??
                DailyNudge.greeting(prefs, minutes, persian: persian);
            final bodies = NexDailyNudgeContent.local(
              filtered,
              now,
              persian: persian,
              solarCalendar: prefs.solarCalendar,
            );
            final body = bodies.isEmpty ? null : bodies.first;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.nudgePreviewHeading,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  l10n.nudgePreviewScheduledAt(timeText),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                NexPanel(
                  padding: const EdgeInsets.all(NexSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            body == null
                                ? Icons.notifications_off_outlined
                                : Icons.notifications_active_outlined,
                            size: 18,
                            color: body == null
                                ? scheme.onSurfaceVariant
                                : scheme.primary,
                          ),
                          const SizedBox(width: NexSpacing.sm),
                          Expanded(
                            child: Text(
                              body == null ? l10n.nudgeTitle : title,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      Text(
                        body ?? l10n.nudgePreviewQuiet,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: body == null
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (prefs.appLockEnabled) ...[
                  const SizedBox(height: NexSpacing.sm),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.nudgePreviewLockNote,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: NexSpacing.md),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.closeLabel),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
