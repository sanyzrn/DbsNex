/// A greeting written with a slot for a name, said without one.
///
/// The slot goes, and the comma before it: "Still up?", not "Still up, ?".
/// A marker rather than an empty string, because the slot is not always last
/// — two of the phrasings in each language end in a question mark, and only
/// a trailing comma used to be taken off.
String nexUnnamedGreeting(String Function(String name) phrase) =>
    phrase('\u0000').replaceFirst(RegExp('[,،]?\\s*\u0000'), '').trim();
