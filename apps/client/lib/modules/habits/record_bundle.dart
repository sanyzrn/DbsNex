import 'package:nex_client/modules/module_api.dart';

import 'habit_badges.dart';
import 'habit_notes.dart';
import 'habit_reminder.dart';

/// The platform's record bundle, with a habit's reminder setting captured
/// beside it — what its Undo needs to put a deleted habit back exactly as
/// it was. Before the platform bundle learned to capture extra records
/// (`also`), this file was a fork of the whole class, fix for fix.
typedef RecordBundle = NexModuleRecordBundle;

/// Captures [id], its checks, its day notes, its badges, its edit draft and
/// its reminder setting.
Future<RecordBundle> captureHabitBundle(
  NexModuleStore store,
  String id,
) async => RecordBundle.capture(
  store,
  'habit',
  id,
  'check',
  'habit',
  also: [
    (kind: habitRemindKind, id: id),
    for (final mark in await store.list('paperDay'))
      if (mark.body['habit'] == id) (kind: 'paperDay', id: mark.id),
    for (final note in await store.list(habitDayNoteKind))
      if (note.body['habit'] == id) (kind: habitDayNoteKind, id: note.id),
    for (final badge in await store.list(habitBadgeKind))
      if (badge.body['habit'] == id) (kind: habitBadgeKind, id: badge.id),
  ],
);
