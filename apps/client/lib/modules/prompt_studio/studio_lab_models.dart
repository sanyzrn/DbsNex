part of 'studio_lab.dart';

/// One saved wording of the prompt: the current text, or one snapshot of its
/// bounded history. The lab never stores its own copies — it reads what the
/// editor's version history already keeps.
class StudioVersion {
  const StudioVersion({
    required this.isCurrent,
    required this.title,
    required this.body,
    required this.at,
    required this.key,
  });

  final bool isCurrent;
  final String title;
  final String body;

  /// The version timestamp, when available.
  final String at;

  DateTime? get atDateTime => at.isEmpty ? null : DateTime.tryParse(at);

  /// The value a recorded run stores to say which wording it tested.
  final String key;

  static List<StudioVersion> of(PromptEntry entry) => [
    StudioVersion(
      isCurrent: true,
      title: entry.title,
      body: entry.body,
      at: entry.text('updatedAt'),
      key: entry.versionId,
    ),
    for (final version in entry.history)
      StudioVersion(
        isCurrent: false,
        title: version['title'] is String ? version['title'] as String : '',
        body: version['body'] is String ? version['body'] as String : '',
        at: version['at'] is String ? version['at'] as String : '',
        key: version['versionId'] as String,
      ),
  ];
}

/// What a person made of an answer: kept, needs work, or not judged yet.
enum StudioVerdict { untested, good, flawed }

StudioVerdict _verdictOf(Object? raw) => switch (raw) {
  'good' => StudioVerdict.good,
  'flawed' => StudioVerdict.flawed,
  _ => StudioVerdict.untested,
};

/// One recorded result: what a model answered, pasted by hand, and what the
/// person made of it. Stored under the entry's `runs` — metadata, exactly like
/// value sets and the use counter, so recording a result never creates a
/// version of the prompt and never blocks a concurrent editor save.
class StudioRun {
  const StudioRun({
    required this.id,
    required this.output,
    required this.note,
    required this.verdict,
    required this.at,
    required this.version,
  });

  final String id;
  final String output;
  final String note;
  final StudioVerdict verdict;
  final String at;

  /// The saved identity of the wording that was tested.
  final String version;

  static List<StudioRun> of(PromptEntry entry) {
    final source = entry.raw['runs'];
    if (source is! List) return const [];
    return [
      for (final item in source)
        if (item is Map && item['output'] is String)
          StudioRun(
            id: item['id'] is String ? item['id'] as String : '',
            output: item['output'] as String,
            note: item['note'] is String ? item['note'] as String : '',
            verdict: _verdictOf(item['verdict']),
            at: item['at'] is String ? item['at'] as String : '',
            version: item['version'] is String ? item['version'] as String : '',
          ),
    ];
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'output': output,
    'note': note,
    'verdict': switch (verdict) {
      StudioVerdict.good => 'good',
      StudioVerdict.flawed => 'flawed',
      StudioVerdict.untested => 'untested',
    },
    'at': at,
    'version': version,
  };
}
