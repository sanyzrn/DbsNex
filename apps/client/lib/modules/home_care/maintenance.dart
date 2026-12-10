import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// The room reading of the maintenance notebook (2.9.19): every record the
/// notebook holds, gathered under the room or place its record names — the
/// kitchen's appliances together, the bathroom's, the yard's — so the
/// question "what does this room need?" is one band read. A record without
/// a room keeps its place in the view's own «no room» corner, the way every
/// grouped view leaves what it cannot name rather than dropping it.
const homeCareRoomsView = NotebookViewSpec(
  'rooms',
  'By room',
  'به اتاق',
  grouper: homeCareRoomGroup,
  icon: Icons.chair_outlined,
);

NotebookGroup? homeCareRoomGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final room = notebookText(body['room']).trim();
  if (room.isEmpty) return null;
  // Bands read largest-first, and a room list reads alphabetically: the
  // order says the name backwards, so «آشپزخانه» is read before «هال» the
  // way a dictionary reads — Persian names in the Persian alphabet's own
  // order, Latin after them, mixed lists sorted by the same key.
  return NotebookGroup(
    key: 'room:${notebookNameSortKey(room)}',
    order: _ReversedKey(notebookNameSortKey(room)),
    label: (context) => room,
  );
}

/// The order of a band that reads last-in-first: whatever key it holds,
/// it sorts against its own kind by that key reversed. Comparable rather
/// than an inverted string, so surrogate pairs and joined letters keep
/// their own order instead of being turned inside out.
class _ReversedKey implements Comparable<Object> {
  const _ReversedKey(this.key);

  final String key;

  @override
  int compareTo(Object other) =>
      other is _ReversedKey ? other.key.compareTo(key) : 0;
}

/// The maintenance notebook's own reading of its records, for its glance
/// (2.9.19): what is overdue now, the next turn that is booked, and how
/// many completions the histories have logged — the counts the tile's two
/// lines and the quick view's rows say, in the module's own words. The
/// next turn is the earliest due day still ahead, and the overdue one the
/// earliest that has passed — the first thing to do and the thing already
/// late, not a count alone.
({int overdue, int completions, ModuleRecord? next, ModuleRecord? over})
homeCareMaintenanceReading(
  List<ModuleRecord> records,
  NotebookTemplate template,
  DateTime now,
) {
  final rhythm = template.rhythm;
  final today = DateTime(now.year, now.month, now.day);
  var overdue = 0;
  var completions = 0;
  ModuleRecord? next;
  ModuleRecord? over;
  DateTime dayOf(ModuleRecord record) =>
      notebookDay(record.body[rhythm?.due]) ??
      notebookDay(record.body['warrantyUntil']) ??
      DateTime(2100, 1, 1);
  for (final record in records) {
    if (record.body['template'] != template.key) continue;
    if (record.body['archived'] == true) continue;
    completions += notebookRows(record.body[rhythm?.log]).length;
    final due = notebookDay(record.body[rhythm?.due]);
    if (due == null) continue;
    if (due.isBefore(today)) {
      overdue++;
      if (over == null || dayOf(record).isBefore(dayOf(over))) over = record;
      continue;
    }
    if (next == null || dayOf(record).isBefore(dayOf(next))) next = record;
  }
  return (overdue: overdue, completions: completions, next: next, over: over);
}
