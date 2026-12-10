import 'package:flutter/material.dart' show Icons;
import 'package:nex_data/nex_data.dart' show ModuleRecord;

import 'module_dates.dart' show nexModuleDateLabel;
import 'module_notebooks.dart';

/// The built-in timeline view: one band a day, the day the notebook keeps
/// its records by. A record with no day of its own is not invented one —
/// those gather in the view's own "no date" corner rather than disappearing,
/// because a view that silently drops records is a view nobody trusts.
NotebookGroup? notebookTimelineGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final key = template.dateKey ?? notebookTitleDateKey(template);
  final day = key == null ? null : notebookDay(body[key]);
  if (day == null) return null;
  return NotebookGroup(
    key: notebookDateText(day),
    order: day,
    label: (context) => nexModuleDateLabel(context, day),
  );
}

/// The timeline every notebook can be read in — offered wherever the
/// template keeps a day at all, and the example every module-specific view
/// in `NotebookTemplate.views` is written against.
const notebookTimelineView = NotebookViewSpec(
  'timeline',
  'Timeline',
  'خط زمانی',
  grouper: notebookTimelineGroup,
  icon: Icons.timeline_outlined,
);

/// Groups the records a grouped view holds: bands by the grouper's own
/// order — ascending, so a list that reads newest first puts the newest band
/// first — with the records a grouper leaves out gathered in the last band,
/// whose `group` is null and whose words belong to the view itself. A view
/// must never quietly drop a record: that is the one rule here.
List<({NotebookGroup? group, int count, List<ModuleRecord> rows})>
notebookGroupedRows(
  NotebookGrouper grouper,
  NotebookTemplate template,
  List<ModuleRecord> rows,
) {
  final bands = <String, ({NotebookGroup group, List<ModuleRecord> rows})>{};
  final undated = <ModuleRecord>[];
  for (final row in rows) {
    final group = grouper(template, row.body);
    if (group == null) {
      undated.add(row);
      continue;
    }
    final band = bands[group.key];
    if (band == null) {
      bands[group.key] = (group: group, rows: [row]);
    } else {
      band.rows.add(row);
    }
  }
  final sorted = bands.values.toList()
    ..sort((a, b) => b.group.order.compareTo(a.group.order));
  return [
    for (final band in sorted)
      (group: band.group, count: band.rows.length, rows: band.rows),
    if (undated.isNotEmpty)
      (group: null, count: undated.length, rows: undated),
  ];
}
