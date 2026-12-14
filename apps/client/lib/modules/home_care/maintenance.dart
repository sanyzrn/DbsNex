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

/// Location reading for the plant-care notebook: groups plants by their place
/// (`location`) alphabetically, leaving unplaced plants in the "no date/place"
/// corner rather than dropping them.
const homeCareLocationView = NotebookViewSpec(
  'locations',
  'By location',
  'به محل',
  grouper: homeCareLocationGroup,
  icon: Icons.place_outlined,
);

NotebookGroup? homeCareLocationGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final location = notebookText(body['location']).trim();
  if (location.isEmpty) return null;
  return NotebookGroup(
    key: 'location:${notebookNameSortKey(location)}',
    order: _ReversedKey(notebookNameSortKey(location)),
    label: (context) => location,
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
