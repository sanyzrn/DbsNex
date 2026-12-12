import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';

/// The date windows the filter sheet offers. Presets rather than a calendar:
/// every fielded request for "find that thing" is about recency, and a
/// two-handle date picker is a form for a query that used to be one tap.
enum NoteDatePreset {
  any,
  today,
  last7Days,
  last30Days;

  DateTimeRange? resolve(DateTime now) => switch (this) {
    any => null,
    today => DateTimeRange(
      start: DateTime(now.year, now.month, now.day),
      end: now,
    ),
    last7Days => DateTimeRange(
      start: DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 6)),
      end: now,
    ),
    last30Days => DateTimeRange(
      start: DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 29)),
      end: now,
    ),
  };

  static NoteDatePreset fromWire(Object? raw) => switch (raw) {
    'today' => today,
    'last7Days' => last7Days,
    'last30Days' => last30Days,
    _ => any,
  };
}

/// A named combination of search text and active filters (K08).
///
/// Stores only the criteria — never a snapshot of matching notes — so selecting
/// the view always runs against the current library, and renaming or deleting
/// it never touches any notes.
class SavedFilterView {
  SavedFilterView({
    required this.id,
    required String name,
    String query = '',
    Iterable<String> tagIds = const [],
    Iterable<NoteType> types = const [],
    this.datePreset = NoteDatePreset.any,
  }) : name = name.trim(),
       query = query.trim(),
       tagIds = List.unmodifiable(
         (tagIds
             .map((id) => id.trim())
             .where((id) => id.isNotEmpty)
             .toSet()
             .toList()
           ..sort()),
       ),
       types = List.unmodifiable(
         (types.toSet().toList()..sort((a, b) => a.index.compareTo(b.index))),
       );

  final String id;
  final String name;
  final String query;
  final List<String> tagIds;
  final List<NoteType> types;
  final NoteDatePreset datePreset;

  bool get isEmpty =>
      query.isEmpty &&
      tagIds.isEmpty &&
      types.isEmpty &&
      datePreset == NoteDatePreset.any;

  bool get isQueryOnly =>
      query.isNotEmpty &&
      tagIds.isEmpty &&
      types.isEmpty &&
      datePreset == NoteDatePreset.any;

  int get filterCount =>
      tagIds.length + types.length + (datePreset == NoteDatePreset.any ? 0 : 1);

  bool matchesCriteria({
    required String query,
    required Set<String> tagIds,
    required Set<NoteType> types,
    required NoteDatePreset datePreset,
  }) {
    if (this.query != query.trim()) return false;
    if (this.datePreset != datePreset) return false;
    if (this.tagIds.length != tagIds.length ||
        !tagIds.containsAll(this.tagIds)) {
      return false;
    }
    if (this.types.length != types.length || !types.containsAll(this.types)) {
      return false;
    }
    return true;
  }

  SavedFilterView copyWith({
    String? id,
    String? name,
    String? query,
    Iterable<String>? tagIds,
    Iterable<NoteType>? types,
    NoteDatePreset? datePreset,
  }) => SavedFilterView(
    id: id ?? this.id,
    name: name ?? this.name,
    query: query ?? this.query,
    tagIds: tagIds ?? this.tagIds,
    types: types ?? this.types,
    datePreset: datePreset ?? this.datePreset,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'query': query,
    'tagIds': tagIds,
    'types': [for (final type in types) type.wireName],
    'datePreset': datePreset.name,
  };

  static SavedFilterView? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || id.trim().isEmpty) return null;
    if (name is! String || name.trim().isEmpty) return null;
    final query = raw['query'] is String ? raw['query'] as String : '';
    final tagIds = <String>[
      if (raw['tagIds'] is List)
        for (final entry in raw['tagIds'] as List)
          if (entry is String && entry.trim().isNotEmpty) entry.trim(),
    ];
    final types = <NoteType>[
      if (raw['types'] is List)
        for (final entry in raw['types'] as List)
          if (entry is String) ?_typeFromWire(entry),
    ];
    final view = SavedFilterView(
      id: id.trim(),
      name: name,
      query: query,
      tagIds: tagIds,
      types: types,
      datePreset: NoteDatePreset.fromWire(raw['datePreset']),
    );
    return view.isEmpty ? null : view;
  }

  static NoteType? _typeFromWire(String wire) {
    for (final type in NoteType.values) {
      if (type.wireName == wire) return type;
    }
    return null;
  }
}
