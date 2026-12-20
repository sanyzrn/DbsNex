/// A greeting written with a slot for a name, said without one.
///
/// The slot goes, and the comma before it: "Still up?", not "Still up, ?".
/// A marker rather than an empty string, because the slot is not always last
/// — two of the phrasings in each language end in a question mark, and only
/// a trailing comma used to be taken off.
String nexUnnamedGreeting(String Function(String name) phrase) =>
    phrase('\u0000').replaceFirst(RegExp('[,،]?\\s*\u0000'), '').trim();

final _englishSalutation = RegExp(
  r'^(?:hey|hi|hello|good morning|good afternoon|good evening)(?=\s|[,!?.]|$)',
  caseSensitive: false,
);
final _englishGreetingStarter = RegExp(
  r'^(?:Ready|Hope|How|What|Still|Time|Glad|Nice|Welcome|Here)(?=\W|$)',
);

/// Address the reader locally, including for previously cached AI greetings.
String nexNamedEnglishGreeting(String phrase, String name) {
  final salutation = _englishSalutation.matchAsPrefix(phrase);
  if (salutation != null) {
    final opening = salutation.group(0)!;
    final rest = phrase.substring(salutation.end).trimLeft();
    if (rest.isEmpty) return '$opening $name';
    if (rest.startsWith(',') ||
        rest.startsWith('!') ||
        rest.startsWith('?') ||
        rest.startsWith('.')) {
      return '$opening $name$rest';
    }
    return '$opening $name, $rest';
  }
  // Lowercase common sentence openers, but leave proper names and acronyms.
  final tail = phrase.replaceFirstMapped(
    _englishGreetingStarter,
    (match) => match[0]!.toLowerCase(),
  );
  return 'Hey $name, $tail';
}
