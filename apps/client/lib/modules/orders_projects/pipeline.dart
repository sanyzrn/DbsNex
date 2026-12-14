import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// The status pipeline of an orders notebook (2.9.18): one band a stage,
/// the stages in the order the work moves through — received, in progress,
/// ready, delivered — so the list reads like the board over the workbench.
/// The stage a record is in is its own field; nothing here writes, invents
/// a stage or reorders the template's own options, and a record whose stage
/// is unset keeps its place in the view's own «no date» corner rather than
/// guessing one.
///
/// The rows inside a band keep the list's own reading — the money at the
/// end, the deadline said before the stage, in red when it has passed —
/// so the overdue work is what a band shows first, without a second way
/// of computing it.
const ordersPipelineView = NotebookViewSpec(
  'pipeline',
  'Stages',
  'مراحل',
  grouper: ordersPipelineGroup,
  icon: Icons.view_week_outlined,
);

NotebookGroup? ordersPipelineGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final status = template.status;
  if (status == null) return null;
  final key = notebookText(body[template.statusKey]);
  if (key.isEmpty) return null;
  final index = status.options.indexWhere((option) => option.key == key);
  if (index < 0) return null;
  final option = status.options[index];
  return NotebookGroup(
    key: option.key,
    // Bands read largest-first, so the earliest stage — the work that has
    // not started — is the one read first, and «delivered» rests at the
    // bottom of the board, where finished work belongs.
    order: status.options.length - index,
    label: (context) => option.label.inContext(context),
  );
}

/// Progress-stage reading for checklist-driven order notebooks (`tailoring`,
/// `confectionery`) that track steps as a checklist rather than a single
/// status dropdown.
const ordersChecklistView = NotebookViewSpec(
  'stages',
  'Stages',
  'مراحل کار',
  grouper: ordersChecklistGroup,
  icon: Icons.view_week_outlined,
);

NotebookGroup? ordersChecklistGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final field = template.fields
      .where(
        (f) =>
            !f.hidden &&
            f.input == NotebookInput.checks &&
            (f.key == 'stages' || f.key == 'steps'),
      )
      .firstOrNull;
  if (field == null || field.options.isEmpty) return null;
  final raw = body[field.key];
  final checked = raw is List ? raw.whereType<String>().toSet() : <String>{};
  var highest = -1;
  for (var i = 0; i < field.options.length; i++) {
    if (checked.contains(field.options[i].key)) highest = i;
  }
  if (highest < 0) {
    return NotebookGroup(
      key: 'not_started',
      order: field.options.length + 1,
      label: (context) =>
          notebookWords('Not started', 'شروع نشده').inContext(context),
    );
  }
  final option = field.options[highest];
  return NotebookGroup(
    key: option.key,
    order: field.options.length - highest,
    label: (context) => option.label.inContext(context),
  );
}

/// The next stage of a record, or null when there is none to move to: the
/// one stage ahead of the record's own, for a record that is not finished
/// and whose stage the template itself names. The quick move on a record
/// and the band a row sits in say the same thing because both read this.
NotebookOption? ordersNextStage(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final status = template.status;
  if (status == null) return null;
  if (template.complete(body)) return null;
  final key = notebookText(body[template.statusKey]);
  final index = status.options.indexWhere((option) => option.key == key);
  if (index < 0 || index + 1 >= status.options.length) return null;
  return status.options[index + 1];
}
