import 'dart:convert' show LineSplitter;

import 'package:nex_client/modules/module_api.dart';

import 'studio_template.dart';

export 'studio_template.dart';

/// Text as this module's search compares it: case, Arabic/Persian kaf and
/// yeh, and run-together whitespace all folded away.
String studioFold(String text) => text
    .toLowerCase()
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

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
    for (final item
        in raw['history'] is List ? raw['history'] as List : const [])
      if (item is Map && item['body'] is String && item['title'] is String)
        Map<String, Object?>.fromEntries(
          item.entries
              .where((e) => e.key is String)
              .map((e) => MapEntry(e.key as String, e.value)),
        ),
  ].take(10).toList();

  bool matches(String query) =>
      studioFold('$title $body $category $notes').contains(studioFold(query));

  /// The stored use counter, kept as a whole number; anything unread is
  /// treated as never used rather than guessed at.
  int get uses => raw['uses'] is int ? raw['uses'] as int : 0;

  /// When this prompt was last copied, as stored; null when it never was.
  DateTime? get lastUsedAt {
    final value = raw['lastUsedAt'];
    if (value is! String) return null;
    return DateTime.tryParse(value);
  }
}

Map<String, Object?> promptRevision(Map<String, Object?> raw) => {
  for (final key in ['title', 'body', 'category', 'notes', 'block', 'favorite'])
    if (raw.containsKey(key)) key: raw[key],
};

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
