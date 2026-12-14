import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import '../module_photo_reference.dart';

/// App-owned module photos, including nested fields and active drafts.
/// Legacy names lack a module ID: retain the old beauty photo-field contract
/// for them rather than mistaking arbitrary text for an owned reference.
Set<String> backupModulePhotos(Database db) {
  if (db.select('PRAGMA table_info(module_records)').isEmpty) return {};
  final names = <String>{};
  for (final row in db.select(
    'SELECT module, kind, id, body FROM module_records '
    "WHERE kind NOT IN ('__recovery', '__reminder')",
  )) {
    final module = row['module'];
    final encoded = row['body'];
    if (module is! String || encoded is! String) continue;
    Object? decoded;
    try {
      decoded = jsonDecode(encoded);
    } on FormatException {
      continue;
    }
    if (decoded is! Map || decoded['discarded'] == true) continue;
    final kind = row['kind'];
    final isDraft =
        kind == 'draft' || (kind is String && kind.endsWith(':draft'));
    final fields = isDraft ? decoded['fields'] : decoded;
    if (fields is! Map) continue;
    if (module == 'beauty_services' &&
        (kind == 'page' ||
            (kind == 'draft' && (row['id'] as String).startsWith('page:')))) {
      for (final key in ['photo', 'reference']) {
        if (fields[key] case final String value) {
          final name = ownedModulePhotoName(module, value);
          if (name != null) names.add(name);
        }
      }
    }
    final values = <Object?>[fields];
    while (values.isNotEmpty) {
      final value = values.removeLast();
      if (value is Map) {
        values.addAll(value.values);
      } else if (value is List) {
        values.addAll(value);
      } else if (value is String) {
        final name = value.trim();
        if (name.startsWith('module-$module-') &&
            ownedModulePhotoName(module, name) != null) {
          names.add(name);
        }
      }
    }
  }
  return names;
}
