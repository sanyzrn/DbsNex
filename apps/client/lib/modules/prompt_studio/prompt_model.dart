import 'dart:convert' show LineSplitter;

import 'package:nex_client/modules/module_api.dart';

import 'studio_template.dart';

export 'studio_template.dart';

/// Text as this module's search compares it: case, Arabic/Persian kaf and
/// yeh, Arabic-Indic and Persian digits, tatweel, zero-width joiners and
/// Arabic harakat, and run-together whitespace all folded away. The digits
/// matter because a Persian keyboard writes «۳» where a body says «3», and
/// the zero-width joiner because «می‌روم» and «میروم» are the same word to
/// a reader.
String studioFold(String text) {
  final buffer = StringBuffer();
  for (final unit in text.codeUnits) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      buffer.writeCharCode(unit - 0x0660 + 0x30);
    } else if (unit >= 0x06F0 && unit <= 0x06F9) {
      buffer.writeCharCode(unit - 0x06F0 + 0x30);
    } else if (unit == 0x064A) {
      buffer.write('ی');
    } else if (unit == 0x0643) {
      buffer.write('ک');
    } else if (unit == 0x0640 ||
        unit == 0x200C ||
        unit == 0x200D ||
        (unit >= 0x064B && unit <= 0x0652)) {
      // Tatweel, ZWNJ, ZWJ and the harakat carry no letters: skip them.
    } else {
      buffer.writeCharCode(unit);
    }
  }
  return buffer.toString().toLowerCase().replaceAll(_spacePattern, ' ').trim();
}

final RegExp _spacePattern = RegExp(r'\s+');

class PromptEntry {
  PromptEntry(this.id, this.raw);
  factory PromptEntry.fromRecord(ModuleRecord r) => PromptEntry(r.id, r.body);
  final String id;
  final Map<String, Object?> raw;
  String text(String key) => raw[key] is String ? raw[key] as String : '';
  String get title => text('title');
  String get body => text('body');
  late final int slotCount = PromptTemplate(body).slotCount;
  String get category => text('category');
  String get notes => text('notes');
  bool get block => raw['block'] == true;
  bool get favorite => raw['favorite'] == true;

  /// Whether a record from an older version — or outside the app — carries
  /// the fields this version reads. An invalid record stays visible for
  /// repair or confirmed deletion; it never becomes a valid empty prompt.
  bool get valid =>
      raw['v'] == 1 &&
      title.trim().isNotEmpty &&
      title.length <= 100 &&
      body.trim().isNotEmpty &&
      body.length <= 50000 &&
      category.length <= 40 &&
      notes.length <= 2000;

  /// Bounded, defensively read revision snapshots: only entries whose title
  /// and body are strings survive, unknown fields are kept as they are, and
  /// only the first ten are ever returned.
  List<Map<String, Object?>> get history => [
    for (final (index, item) in storedHistory.indexed)
      if (item is Map && item['body'] is String && item['title'] is String)
        {
          for (final field in item.entries)
            if (field.key is String) field.key as String: field.value,
          'versionId': promptVersionId(item['versionId'], historyIndex: index),
        },
  ].take(10).toList();

  List<Object?> get storedHistory => switch (raw['history']) {
    final List<Object?> value => value,
    _ => const [],
  };

  String get versionId => promptVersionId(raw['versionId']);

  /// One `contains` over [searchBlob]; an empty query matches everything.
  bool matches(String query) {
    final needle = studioFold(query);
    return needle.isEmpty || searchBlob.contains(needle);
  }

  /// The stored use counter, kept as a whole number; anything unread is
  /// treated as never used rather than guessed at.
  int get uses => raw['uses'] is int ? raw['uses'] as int : 0;

  /// When this prompt was last copied, as stored; null when it never was.
  DateTime? get lastUsedAt {
    final value = raw['lastUsedAt'];
    if (value is! String) return null;
    return DateTime.tryParse(value);
  }

  /// When the record's text was last written, as stored; the epoch when a
  /// record predates the field. What "last changed" sorts by.
  DateTime get lastChangedAt =>
      DateTime.tryParse(text('updatedAt')) ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// The record's own tags: non-empty trimmed strings, at most twelve, each
  /// at most forty characters, in stored order. A record without tags has
  /// none — never null.
  List<String> get tags {
    final source = raw['tags'];
    if (source is! List) return const [];
    final out = <String>[];
    for (final tag in source) {
      if (out.length >= 12) break;
      if (tag is String) {
        final value = tag.trim();
        if (value.isEmpty || value.length > 40 || out.contains(value)) {
          continue;
        }
        out.add(value);
      }
    }
    return out;
  }

  /// The whole record folded once, when it is loaded, so a keystroke in the
  /// search field is one `contains` over each record instead of folding every
  /// body in the library again. Tags are folded in, so a tag alone finds its
  /// prompt.
  late final String searchBlob = studioFold(
    '$title $body $category $notes ${tags.join(' ')}',
  );
}

Map<String, Object?> promptRevision(Map<String, Object?> raw) => {
  for (final key in ['title', 'body', 'category', 'notes', 'block', 'favorite'])
    if (raw.containsKey(key)) key: raw[key],
};

String promptVersionId(Object? storedId, {int? historyIndex}) {
  if (storedId is String && storedId.isNotEmpty) return storedId;
  return historyIndex == null
      ? 'legacy:initial'
      : 'legacy:history:$historyIndex';
}

const studioRunLimit = 20;

/// A whole-line difference between two texts, in the order they appear:
/// equal runs, removals and additions. Used by the version sheet to show
/// what actually changed between two revisions without a dependency.
List<StudioDiffLine> promptDiff(String before, String after) {
  // `dart:convert` is one of the module kit's allowed imports; the split is
  // spelled through it rather than by hand so every line ending this app
  // has ever written keeps splitting the same way.
  final a = const LineSplitter().convert(before);
  final b = const LineSplitter().convert(after);
  // One common-prefix/suffix pass per line: prompts are small (50 KB bound)
  // and this stays linear in what changed, without a diff library.
  var start = 0;
  while (start < a.length && start < b.length && a[start] == b[start]) {
    start++;
  }
  var endA = a.length, endB = b.length;
  while (endA > start && endB > start && a[endA - 1] == b[endB - 1]) {
    endA--;
    endB--;
  }
  return [
    for (var i = 0; i < start; i++) StudioDiffLine.equal(a[i]),
    for (var i = start; i < endA; i++) StudioDiffLine.removed(a[i]),
    for (var i = start; i < endB; i++) StudioDiffLine.added(b[i]),
    for (var i = endA; i < a.length; i++) StudioDiffLine.equal(a[i]),
  ];
}

enum StudioDiffKind { equal, removed, added }

class StudioDiffLine {
  const StudioDiffLine._(this.kind, this.text);
  const StudioDiffLine.equal(String text) : this._(StudioDiffKind.equal, text);
  const StudioDiffLine.removed(String text)
    : this._(StudioDiffKind.removed, text);
  const StudioDiffLine.added(String text) : this._(StudioDiffKind.added, text);

  final StudioDiffKind kind;
  final String text;
}
