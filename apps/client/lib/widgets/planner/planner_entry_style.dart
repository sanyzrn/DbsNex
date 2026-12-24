import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../modules/module_hero.dart';
import '../../modules/module_registry.dart';
import '../../platform/display_date.dart';
import '../nex_dialog.dart';
import '../plan_calendar_model.dart';
import '../plan_calendar_sheets.dart';

/// Shared human-readable headline for any [PlanAgendaEntry], strictly masking
/// sensitive module titles and amounts.
String nexPlanEntryTitle(AppLocalizations l10n, PlanAgendaEntry entry) {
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

/// Shared source accent color (module's own hue when coming from a module).
Color nexPlanEntryColor(BuildContext context, PlanAgendaEntry entry) {
  if (entry.isOverdue) return Theme.of(context).colorScheme.error;
  if (entry.moduleDue case final due?) {
    return nexModuleAccent(context, due.moduleId);
  }
  return nexPlanKindStyle(context, entry.kind).color;
}

/// Shared source icon (module's own icon when coming from a module).
IconData nexPlanEntryIcon(PlanAgendaEntry entry, BuildContext context) {
  if (entry.isAdvanceAlert) return Icons.notifications_none_outlined;
  if (entry.moduleDue case final due?) {
    final mod = nexModulesById[due.moduleId];
    if (mod != null) return mod.icon;
  }
  return nexPlanKindStyle(context, entry.kind).icon;
}

/// Shared short source label for pills and captions.
String nexPlanEntrySourceLabel(BuildContext context, PlanAgendaEntry entry) {
  if (entry.moduleDue case final due?) return due.moduleTitle;
  return nexPlanKindStyle(context, entry.kind).shortLabel;
}

/// Short localized span such as `1h 30m` or `۱ ساعت و ۳۰ دقیقه`.
String nexPlanFormatSpan(AppLocalizations l10n, Duration duration) {
  final persian = l10n.localeName.startsWith('fa');
  final mins = duration.inMinutes;
  if (mins < 60) return l10n.plannerDurationMin(mins);
  final h = mins ~/ 60;
  final m = mins % 60;
  if (persian) {
    final hs = nexDigits('$h', persian: true);
    if (m == 0) return '$hs ساعت';
    return '$hs ساعت و ${nexDigits('$m', persian: true)} دقیقه';
  }
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

/// Explicit confirmation dialog before moving a mutable plan entry.
Future<bool> nexConfirmPlanMove(
  BuildContext context, {
  required String title,
  required DateTime from,
  required DateTime to,
  required bool solar,
}) async {
  final l10n = AppLocalizations.of(context);
  final persian = l10n.localeName.startsWith('fa');
  final fromLabel = nexReadableDate(
    from,
    solar: solar,
    persian: persian,
    time: true,
  );
  final toLabel = nexReadableDate(
    to,
    solar: solar,
    persian: persian,
    time: true,
  );
  final ok = await nexShowDialog<bool>(
    context: context,
    builder: (dialog) => NexAlertDialog(
      title: Text(l10n.plannerRescheduleConfirmTitle),
      content: NexDialogBody(
        child: Text(
          l10n.plannerRescheduleConfirmBody(title, fromLabel, toLabel),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(l10n.plannerKeepButton),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(l10n.plannerMoveConfirmButton),
        ),
      ],
    ),
  );
  return ok == true;
}
