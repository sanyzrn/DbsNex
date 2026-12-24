import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import 'due_label.dart';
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
    final minimal =
        context.nexVisualStyle.minimal && !MediaQuery.highContrastOf(context);
    final style = nexPlanKindStyle(context, entry.kind);
    final accent = entry.isOverdue ? scheme.error : style.color;
    final muted = entry.isOptional || entry.isAdvanceAlert || entry.isDone;

    final clock = entry.isDateOnly
        ? l10n.planDateOnly
        : nexDueClock(context, entry.at);
    final title = _headline(l10n);
    final detail = _detailLine(context, l10n, persian: persian);
    final statusBadge = _statusBadge(l10n, scheme, accent);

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

    const clockWidth = NexSpacing.xl * 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexSurface(
        key: ValueKey('plan-entry-${entry.id}'),
        color: background,
        border: borderSide,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // Keeps the day readable as a column of times even when
              // details cause individual rows to grow.
              PositionedDirectional(
                start: NexSpacing.sm + clockWidth,
                top: 0,
                bottom: 0,
                width: NexSpacing.sm,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VerticalDivider(
                      width: NexSpacing.sm,
                      thickness: 1,
                      color: accent.withValues(alpha: 0.32),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: muted ? background : accent,
                        border: muted ? Border.all(color: accent) : null,
                      ),
                      child: const SizedBox.square(dimension: NexSpacing.sm),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(NexSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: clockWidth,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: NexSpacing.sm,
                        ),
                        child: Column(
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
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: NexSpacing.xs),
                            Icon(
                              entry.isAdvanceAlert
                                  ? Icons.notifications_none_outlined
                                  : style.icon,
                              size: 16,
                              color: accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: NexSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                          const SizedBox(height: NexSpacing.xs),
                          Wrap(
                            spacing: NexSpacing.xs,
                            runSpacing: NexSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _Pill(
                                label: style.label,
                                color: accent,
                                outlined:
                                    entry.isOptional || entry.isAdvanceAlert,
                              ),
                              ?statusBadge,
                            ],
                          ),
                          if (detail != null) ...[
                            const SizedBox(height: NexSpacing.xs),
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
                        tooltip: l10n.planMoveOrSnooze,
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
            ],
          ),
        ),
      ),
    );
  }

  String _headline(AppLocalizations l10n) {
    if (entry.kind == PlanEntryKind.dailyNudge) return l10n.nudgeTitle;
    if (entry.loanDue case final due?) {
      return due.lent ? l10n.planLoanReceivable : l10n.planLoanPayable;
    }
    if (entry.moduleDue case final due?) {
      if (due.isSensitive) {
        return '${due.moduleTitle} · ${l10n.plannerPrivateItem}';
      }
      final label = due.label;
      if (entry.title.isEmpty) return label ?? due.moduleTitle;
      return label == null ? entry.title : '${entry.title} · $label';
    }
    if (entry.title.isNotEmpty) return entry.title;
    final note = entry.note;
    if (note != null) return l10n.noteType(note.type.wireName);
    return l10n.planScheduledNote;
  }

  Widget? _statusBadge(
    AppLocalizations l10n,
    ColorScheme scheme,
    Color accent,
  ) {
    if (entry.isAdvanceAlert) {
      return _Pill(label: l10n.planAdvanceAlert, color: accent, outlined: true);
    }
    if (entry.isOptional) {
      return _Pill(
        label: l10n.planOptional,
        color: scheme.onSurfaceVariant,
        outlined: true,
      );
    }
    if (entry.isOverdue) {
      return _Pill(label: l10n.remindOverdue, color: scheme.error);
    }
    if (entry.isDone) {
      return _Pill(
        label: l10n.planReminderDone,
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
          return l10n.planActualDue(dueText);
        }
        final parts = <String>[];
        if (entry.originalDueAt case final orig?) {
          final origText = nexReadableDate(
            orig,
            solar: solar,
            persian: persian,
            time: true,
          );
          parts.add(l10n.planMovedFrom(origText));
        }
        if (entry.sameDayAdvanceAt case final alert?) {
          final clock = nexDueClock(context, alert);
          parts.add(l10n.planAdvanceFrom(clock));
        }
        return parts.isEmpty ? null : parts.join(' · ');
      case PlanEntryKind.scheduledNote:
        return l10n.planTimelineArrival(nexDueClock(context, entry.at));
      case PlanEntryKind.noteReminder:
        if (entry.clearsOnDone && !entry.isDone) {
          return l10n.remindClearsOnCard;
        }
        return null;
      case PlanEntryKind.archiveReturn:
        return l10n.planArchiveReturnDetail;
      case PlanEntryKind.loanDue:
        return null;
      case PlanEntryKind.moduleDue:
        return entry.moduleDue?.moduleTitle;
      case PlanEntryKind.dailyNudge:
        return dailyNudgeMemories
            ? l10n.planNudgeWithMemories
            : l10n.planNudgeWithoutMemories;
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
