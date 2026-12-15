import 'package:nex_client/modules/module_api.dart';

import 'habit_model.dart';

/// One day's note and photo for a habit (the everyday journal beside the
/// tick). Stored under kind `dayNote`, id `<habit-id>:<YYYY-MM-DD>`, so a
/// note is its own record and never changes what a check-in counts.
const habitDayNoteKind = 'dayNote';

/// A photo reference is a filename the module's own photo store issued, never
/// a path or a web address. Anything else reads as no photo.
String _cleanPhoto(Object? raw) {
  if (raw is! String) return '';
  final value = raw.trim();
  if (value.isEmpty || value.length > 300) return '';
  if (value.contains('/') || value.contains('\\') || value.contains('..')) {
    return '';
  }
  return value;
}

class HabitDayNote {
  const HabitDayNote({
    required this.habitId,
    required this.dateKey,
    required this.note,
    this.photo = '',
    required this.at,
    this.extra = const {},
  });

  factory HabitDayNote.fromRecord(ModuleRecord record) =>
      HabitDayNote.fromBody(record.id, record.body);

  factory HabitDayNote.fromBody(String id, Map<String, Object?> body) {
    return HabitDayNote(
      habitId: body['habit'] is String ? body['habit'] as String : '',
      dateKey: body['date'] is String ? body['date'] as String : '',
      note: body['note'] is String ? body['note'] as String : '',
      photo: _cleanPhoto(body['photo']),
      at:
          DateTime.tryParse('${body['at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      extra: {
        for (final entry in body.entries)
          if (entry.key != 'habit' &&
              entry.key != 'date' &&
              entry.key != 'note' &&
              entry.key != 'photo' &&
              entry.key != 'at')
            entry.key: entry.value,
      },
    );
  }

  static String idFor(String habitId, String dateKey) => '$habitId:$dateKey';

  final String habitId;
  final String dateKey;
  final String note;
  final String photo;
  final DateTime at;

  /// Fields a later version wrote are kept and written back untouched.
  final Map<String, Object?> extra;

  bool get isEmpty => note.trim().isEmpty && photo.isEmpty;

  HabitDayNote copyWith({String? note, String? photo, DateTime? at}) =>
      HabitDayNote(
        habitId: habitId,
        dateKey: dateKey,
        note: note ?? this.note,
        photo: photo ?? this.photo,
        at: at ?? this.at,
        extra: extra,
      );

  Map<String, Object?> toJson() => {
    ...extra,
    'habit': habitId,
    'date': dateKey,
    'note': note,
    if (photo.isNotEmpty) 'photo': photo,
    'at': at.toIso8601String(),
  };
}

/// Saves [habitId]'s note for [dateKey]; an empty note and empty photo
/// removes the record so no empty shells gather in the store.
Future<void> saveHabitDayNote(
  NexModuleStore store,
  String habitId,
  String dateKey, {
  required String note,
  required String photo,
}) async {
  final id = HabitDayNote.idFor(habitId, dateKey);
  final existing = await store.get(habitDayNoteKind, id);
  final cleanedNote = note.trim();
  final cleanedPhoto = _cleanPhoto(photo);
  if (cleanedNote.isEmpty && cleanedPhoto.isEmpty) {
    if (existing != null) await store.delete(habitDayNoteKind, id);
    return;
  }
  final previous = existing == null
      ? null
      : HabitDayNote.fromBody(id, existing);
  await store.put(habitDayNoteKind, id, {
    ...?existing,
    'habit': habitId,
    'date': dateKey,
    'note': cleanedNote,
    if (cleanedPhoto.isNotEmpty) 'photo': cleanedPhoto else 'photo': '',
    'at': previous?.at.toIso8601String() ?? DateTime.now().toIso8601String(),
  });
}

/// Deletes a day's note, returning what it held so Undo can put it back.
Future<Map<String, Object?>?> deleteHabitDayNote(
  NexModuleStore store,
  String habitId,
  String dateKey,
) async {
  final id = HabitDayNote.idFor(habitId, dateKey);
  final existing = await store.get(habitDayNoteKind, id);
  if (existing != null) await store.delete(habitDayNoteKind, id);
  return existing;
}

/// Puts a deleted note's exact record back, for Undo.
Future<void> restoreHabitDayNote(
  NexModuleStore store,
  String habitId,
  String dateKey,
  Map<String, Object?>? body,
) async {
  final id = HabitDayNote.idFor(habitId, dateKey);
  if (body == null) {
    await store.delete(habitDayNoteKind, id);
  } else {
    await store.put(habitDayNoteKind, id, body);
  }
}

/// Notes for one habit, keyed by civil day, from every `dayNote` record.
Map<String, HabitDayNote> habitDayNotesOf(
  String habitId,
  Iterable<HabitDayNote> notes,
) {
  final out = <String, HabitDayNote>{};
  for (final note in notes) {
    if (note.habitId != habitId) continue;
    if (tryParseDateKey(note.dateKey) == null || note.isEmpty) continue;
    out[note.dateKey] = note;
  }
  return out;
}

/// Whether [habitId] has a note or photo for [dateKey].
bool hasHabitDayNote(
  Iterable<HabitDayNote> notes,
  String habitId,
  String dateKey,
) => notes.any(
  (note) => note.habitId == habitId && note.dateKey == dateKey && !note.isEmpty,
);
