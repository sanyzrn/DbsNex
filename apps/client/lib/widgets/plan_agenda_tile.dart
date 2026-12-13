import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import 'due_label.dart';
import 'feature_label.dart';
import 'plan_calendar_model.dart';
import 'plan_calendar_sheets.dart';

/// One scannable row in the Plan calendar's selected-day agenda.
///
/// Designed for narrow phones (320dp+) in both Persian RTL and English LTR:
/// a fixed-width leading clock column lets busy days scan vertically at a
/// glance, followed by a clear type pill, status cue, 1–2 line title, and a
/// non-destructive tap target that opens the original item or its controls.
class PlanAgendaTile extends StatelessWidget {
  const PlanAgendaTile({
    super.key,
    required this.entry,
    required this.solar,
    required this.dailyNudgeMemories,
    this.onTap,
    this.onMoveOrSnooze,
  });

  final PlanAgendaEntry entry;
  final bool solar;
  final bool dailyNudgeMemories;
  final VoidCallback? onTap;
  final VoidCallback? onMoveOrSnooze;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = l10n.localeName == 'fa';
    final minimal = context.nexVisualStyle.minimal;
    final style = nexPlanKindStyle(context, entry.kind);
    final accent = entry.isOverdue ? scheme.error : style.color;
    final muted = entry.isOptional || entry.isAdvanceAlert || entry.isDone;

    final clock = nexDueClock(context, entry.at);
    final title = _headline(context, l10n);
    final detail = _detailLine(context, l10n, persian: persian);
    final statusBadge = _statusBadge(context, l10n, scheme, accent);

    final background = entry.isOptional || entry.isAdvanceAlert
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final borderSide = minimal
        ? BorderSide.none
        : BorderSide(
            color: entry.isOverdue
                ? scheme.error.withValues(alpha: 0.45)
                : entry.isAdvanceAlert
                ? accent.withValues(alpha: 0.35)
                : scheme.outlineVariant.withValues(
                    alpha: entry.isOptional ? 0.55 : 0.75,
                  ),
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: Material(
        key: ValueKey('plan-entry-${entry.id}'),
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NexRadius.lg),
          side: borderSide,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Leading accent strip distinguishes due items from softer
                // advance heads-ups and optional Daily Nudge markers.
                Container(
                  width: entry.isOptional || entry.isAdvanceAlert ? 3 : 4,
                  color: accent.withValues(
                    alpha: entry.isOptional
                        ? 0.4
                        : entry.isAdvanceAlert
                        ? 0.5
                        : 0.85,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      NexSpacing.sm + 2,
                      NexSpacing.sm + 2,
                      NexSpacing.sm,
                      NexSpacing.sm + 2,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Leading clock + glyph column for rapid vertical scan.
                        SizedBox(
                          width: 60,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  clock,
                                  maxLines: 1,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: muted
                                        ? scheme.onSurfaceVariant
                                        : entry.isOverdue
                                        ? scheme.error
                                        : scheme.onSurface,
                                    fontWeight: muted
                                        ? FontWeight.w500
                                        : FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: NexSpacing.xs),
                              Icon(
                                entry.isAdvanceAlert
                                    ? Icons.notifications_none_outlined
                                    : style.icon,
                                size: 16,
                                color: accent.withValues(
                                  alpha: muted ? 0.75 : 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: NexSpacing.xs + 2),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: NexSpacing.xs,
                                runSpacing: NexSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _Pill(
                                    label: style.label,
                                    color: accent,
                                    outlined:
                                        entry.isOptional ||
                                        entry.isAdvanceAlert,
                                  ),
                                  ?statusBadge,
                                ],
                              ),
                              const SizedBox(height: NexSpacing.xs),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: nexDirectionOf(title),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: entry.isOptional
                                      ? FontWeight.w500
                                      : FontWeight.w600,
                                  color: entry.isDone
                                      ? scheme.onSurfaceVariant
                                      : scheme.onSurface,
                                  decoration: entry.isDone
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              if (detail != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: entry.isOverdue
                                        ? scheme.error
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (onMoveOrSnooze != null)
                          IconButton(
                            tooltip: nexLabel(
                              context,
                              'Move or snooze',
                              'جابه‌جایی یا تعویق',
                            ),
                            icon: const Icon(Icons.more_time),
                            onPressed: onMoveOrSnooze,
                          )
                        else if (onTap != null)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: NexSpacing.xs,
                            ),
                            child: Icon(
                              Icons.navigate_next,
                              size: 20,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _headline(BuildContext context, AppLocalizations l10n) {
    if (entry.kind == PlanEntryKind.dailyNudge) return l10n.nudgeTitle;
    if (entry.title.isNotEmpty) return entry.title;
    final note = entry.note;
    if (note != null) return l10n.noteType(note.type.wireName);
    return nexLabel(context, 'Scheduled note', 'یادداشت زمان‌بندی‌شده');
  }

  Widget? _statusBadge(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    Color accent,
  ) {
    if (entry.isAdvanceAlert) {
      return _Pill(
        label: nexLabel(context, 'Advance alert', 'پیش‌آگاهی'),
        color: accent,
        outlined: true,
      );
    }
    if (entry.isOptional) {
      return _Pill(
        label: nexLabel(context, 'Optional', 'اختیاری'),
        color: scheme.onSurfaceVariant,
        outlined: true,
      );
    }
    if (entry.isOverdue) {
      return _Pill(label: l10n.remindOverdue, color: scheme.error);
    }
    if (entry.isDone) {
      return _Pill(
        label: nexLabel(context, 'Done', 'انجام شد'),
        color: scheme.onSurfaceVariant,
        outlined: true,
      );
    }
    if (entry.isSnoozed) {
      return _Pill(label: l10n.commitmentSnoozed, color: accent);
    }
    if (entry.kind == PlanEntryKind.noteReminder &&
        entry.repeat != NoteRepeat.once) {
      return _Pill(
        label: nexRepeatLabel(l10n, entry.repeat),
        color: accent,
        outlined: true,
      );
    }
    return null;
  }

  String? _detailLine(
    BuildContext context,
    AppLocalizations l10n, {
    required bool persian,
  }) {
    switch (entry.kind) {
      case PlanEntryKind.recurring:
        if (entry.isAdvanceAlert && entry.actualDueAt != null) {
          final dueText = nexReadableDate(
            entry.actualDueAt!,
            solar: solar,
            persian: persian,
            time: true,
          );
          return nexLabel(
            context,
            'Actual due: $dueText',
            'سررسید اصلی: $dueText',
          );
        }
        final parts = <String>[];
        if (entry.originalDueAt case final orig?) {
          final origText = nexReadableDate(
            orig,
            solar: solar,
            persian: persian,
            time: true,
          );
          parts.add(
            nexLabel(
              context,
              'Moved from $origText',
              'جابه‌جا شده از $origText',
            ),
          );
        }
        if (entry.sameDayAdvanceAt case final alert?) {
          final clock = nexDueClock(context, alert);
          parts.add(
            nexLabel(
              context,
              'Advance alert from $clock',
              'پیش‌آگاهی از ساعت $clock',
            ),
          );
        }
        return parts.isEmpty ? null : parts.join(' · ');
      case PlanEntryKind.scheduledNote:
        return nexLabel(
          context,
          'Appears in timeline at ${nexDueClock(context, entry.at)}',
          'ساعت ${nexDueClock(context, entry.at)} در خط زمانی ظاهر می‌شود',
        );
      case PlanEntryKind.noteReminder:
        if (entry.clearsOnDone && !entry.isDone) {
          return l10n.remindClearsOnCard;
        }
        return null;
      case PlanEntryKind.archiveReturn:
        return nexLabel(
          context,
          'Returns to timeline from Archive',
          'از بایگانی به خط زمانی برمی‌گردد',
        );
      case PlanEntryKind.dailyNudge:
        return dailyNudgeMemories
            ? nexLabel(
                context,
                'Only if something is waiting or a memory matches',
                'فقط اگر موردی در انتظار یا خاطره‌ای باشد',
              )
            : nexLabel(
                context,
                'Only if something is waiting — quiet days stay silent',
                'فقط اگر موردی در انتظار باشد؛ روزهای خلوت ساکت است',
              );
    }
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    this.outlined = false,
  });

  final String label;
  final Color color;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: outlined ? Colors.transparent : color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(NexRadius.pill),
        border: outlined
            ? Border.all(color: color.withValues(alpha: 0.45))
            : null,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Compact pill chip used in the Plan calendar's horizontal type filter strip.
class PlanFilterChip extends StatelessWidget {
  const PlanFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.icon,
    this.badge,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final minimal = context.nexVisualStyle.minimal;
    final bg = selected
        ? color.withValues(alpha: 0.16)
        : scheme.surfaceContainerLow;
    final fg = selected ? color : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.pill),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.sm + 4,
                vertical: NexSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(NexRadius.pill),
                border: minimal
                    ? null
                    : Border.all(
                        color: selected
                            ? color.withValues(alpha: 0.55)
                            : scheme.outlineVariant.withValues(alpha: 0.65),
                      ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: selected ? color : fg),
                    const SizedBox(width: NexSpacing.xs + 2),
                  ],
                  Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: selected ? color : scheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: NexSpacing.xs + 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: (selected ? color : scheme.onSurfaceVariant)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(NexRadius.pill),
                      ),
                      child: Text(
                        badge!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: selected ? color : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
