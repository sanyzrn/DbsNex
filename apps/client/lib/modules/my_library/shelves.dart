import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'templates.dart';

/// The bookshelf reading of the library's notebook: every book gathered
/// under the shelf its state names — the one being read first, then the
/// books waiting on the shelf, then the ones still to buy, and the books
/// already finished out of the way — so «what am I reading?» is one band
/// and «what was that quote from?» scans the finished shelf alone. A book
/// without a state keeps its place in the view's own «no state» corner, the
/// way every grouped view leaves what it cannot name rather than dropping
/// it. The shelf says its words in the form's own — the state options
/// themselves, exactly as the list and the editor read them.
const myLibraryShelvesView = NotebookViewSpec(
  'shelves',
  'Bookshelf',
  'قفسهٔ کتاب‌ها',
  grouper: _myLibraryShelfGroup,
  icon: Icons.collections_bookmark_outlined,
);

NotebookGroup? _myLibraryShelfGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) => myLibraryShelfGroup(template, body);

/// Where a record's shelf sits: the reading shelf reads first, and the
/// finished one last, on a scale of the shelves alone. A state the form no
/// longer names is left in the view's own corner rather than guessed at.
NotebookGroup? myLibraryShelfGroup(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final state = notebookText(body['state']);
  if (state.isEmpty) return null;
  final option = template.status?.options
      .where((option) => option.key == state)
      .firstOrNull;
  if (option == null) return null;
  final shelf = myLibraryShelfOrder.indexOf(state);
  return NotebookGroup(
    key: 'shelf:$state',
    // Bands read largest-first, so the reading shelf's 4 reads before the
    // wishlist's 2 and the finished shelf's 1; a shelf of the person's own
    // state keeps its place after the built-in four.
    order: shelf < 0 ? 0.5 : 4.0 - shelf,
    label: (context) => option.label.inContext(context),
  );
}
