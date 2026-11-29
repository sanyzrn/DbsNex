/// One line the editor can show about a template's syntax: a blank whose
/// spec cannot be read, or two blanks sharing a name with different specs.
class StudioDiagnostic {
  const StudioDiagnostic.conflict(this.name, this.line)
    : snippet = '',
      kind = StudioDiagnosticKind.conflict;

  const StudioDiagnostic.malformed(this.snippet, this.line)
    : name = '',
      kind = StudioDiagnosticKind.malformed;

  final StudioDiagnosticKind kind;

  /// The shared name, for a conflict.
  final String name;

  /// The raw `{{...}}` text that could not be read, for malformed syntax.
  final String snippet;

  /// The 1-based line the problem sits on.
  final int line;
}

enum StudioDiagnosticKind { conflict, malformed }

/// The input a blank asks for. The plain `{{name}}` of every template so far
/// is [text]; the rest are opt-in and never required to write a prompt.
enum StudioSlotKind { text, multiline, number, choice, multi }

/// What the template knows about one distinct blank. `{{topic}}`,
/// `{{topic=default}}`, `{{topic=[a|b]}}` and `{{topic+=[a|b]}}` all share
/// the name `topic` and get one field in the workbench.
class StudioSlot {
  const StudioSlot({
    required this.name,
    required this.kind,
    this.optional = false,
    this.defaultValue = '',
    this.choices = const [],
  });

  final String name;
  final StudioSlotKind kind;

  /// `{{topic?}}`: never blocks Copy, and an empty value simply is not
  /// there in the result.
  final bool optional;

  /// `{{topic=default}}`: what the workbench pre-fills. The default lives
  /// in the field, so clearing it really clears it.
  final String defaultValue;

  /// `[a|b]`: the offered values, verbatim. Empty for text blanks.
  final List<String> choices;
}

/// One `{{...}}` occurrence in the body, kept apart from the distinct-slot
/// map so repeated blanks can each be highlighted where they sit.
class StudioMatch {
  const StudioMatch(this.name, this.start, this.end);
  final String name;
  final int start;
  final int end;
}

/// Deliberate double-brace blanks avoid mistaking JSON, links or checklists
/// for variables. Substitution is single-pass: inserted values stay literal.
///
/// ## v2 syntax
///
/// A blank may carry markers after its name, in any order, then a spec:
///
/// | Example | Meaning |
/// |---|---|
/// | `{{topic}}` | plain text — exactly as before |
/// | `{{topic?}}` | optional: never blocks Copy; empty simply is omitted |
/// | `{{topic*}}` | a taller field for longer answers |
/// | `{{topic#}}` | a number: numeric keyboard, checked before Copy |
/// | `{{topic=default}}` | a default, pre-filled and editable |
/// | `{{topic=[a\|b]}}` | one of the listed values |
/// | `{{topic+=[a\|b]}}` | any of the listed values, joined with ", " |
///
/// Markers combine: `{{notes?*}}` is optional and tall, `{{count#=3}}` a
/// number pre-filled with 3. A choice value cannot itself contain `|` or
/// `]`, and a default cannot contain `{{` — those belong to the syntax.
///
/// Compatibility: a v1 `{{name}}` parses identically, including Persian
/// names, the 40-character bound and JSON/Markdown staying literal. The one
/// deliberate change: text that v1 silently left literal because it could
/// not read it (`{{a=b}}`, `{{a?}}`) now parses as the blank it plainly
/// meant to be, and unreadable leftovers (`{{a: b}}`) are reported as a
/// diagnostic instead of passing unnoticed. Two blanks sharing a name with
/// different specs keep the first spec; the conflict is reported.
class PromptTemplate {
  PromptTemplate(this.body);
  final String body;

  /// `{{`, optional space, a bounded name, markers, a bounded spec, optional
  /// space, `}}`. The spec is bounded to 80 characters on one line.
  static final pattern = RegExp(
    r'(?<!\{)\{\{[ \t]*'
    r'([A-Za-z0-9_\u0600-\u06FF][A-Za-z0-9_\u0600-\u06FF .-]{0,39})'
    r'[ \t]*([?*#]{0,3})[ \t]*(\+=|=)?'
    r'([^}\n]{0,80})[ \t]*\}\}(?!\})',
  );

  static final _namePattern = RegExp(
    r'^[A-Za-z0-9_\u0600-\u06FF][A-Za-z0-9_\u0600-\u06FF .-]{0,39}$',
  );

  late final _SlotParse _parsed = _parse();

  /// Every blank occurrence, in document order — repeated names included.
  late final List<StudioMatch> matches = _parsed.matches;

  /// The distinct blanks, keyed by name.
  late final Map<String, StudioSlot> slots = _parsed.slots;

  /// Distinct blank names in first-appearance order.
  late final List<String> slotNames = List.unmodifiable(slots.keys);

  /// How many distinct blanks the template has.
  late final int slotCount = slots.length;

  /// Syntax problems worth showing the author. Never blocks saving: the
  /// affected text simply stays literal.
  late final List<StudioDiagnostic> diagnostics = _parsed.diagnostics;

  /// The values the result still needs: nothing beyond whitespace, no
  /// default pre-filled (the workbench seeds defaults itself) and not
  /// optional. `0` is a real value.
  List<String> missing(Map<String, String> values) => [
    for (final slot in slots.values)
      if (!slot.optional && _blank(values[slot.name] ?? '')) slot.name,
  ];

  /// Number blanks whose value is neither empty nor a number. Copy waits
  /// for these; a blank value is [missing]'s to report, not this's.
  List<String> numericIssues(Map<String, String> values) => [
    for (final slot in slots.values)
      if (slot.kind == StudioSlotKind.number &&
          !_blank(values[slot.name] ?? '') &&
          !_isNumber(values[slot.name]!))
        slot.name,
  ];

  /// The single-pass, literal, never-recursive fill. An empty value leaves
  /// the blank's own text in place unless the blank is optional — so a
  /// partial result never silently invents content.
  String fill(Map<String, String> values) {
    final buffer = StringBuffer();
    var cursor = 0;
    for (final m in matches) {
      final slot = slots[m.name]!;
      final value = values[m.name] ?? '';
      buffer.write(body.substring(cursor, m.start));
      if (!_blank(value)) {
        buffer.write(value);
      } else if (!slot.optional) {
        buffer.write(body.substring(m.start, m.end));
      }
      cursor = m.end;
    }
    buffer.write(body.substring(cursor));
    return buffer.toString();
  }

  static bool _blank(String s) => s.trim().isEmpty;

  static final _localizedDigit = RegExp(r'[۰-۹٠-٩]');

  // Normalize only for validation. The filled prompt uses what was typed.
  static bool _isNumber(String value) {
    final normalized = value
        .replaceAllMapped(_localizedDigit, (match) {
          final digit = match[0]!.codeUnitAt(0);
          return (digit - (digit >= 0x06F0 ? 0x06F0 : 0x0660)).toString();
        })
        .replaceAll(RegExp(r'[٫،,]'), '.')
        .replaceAll('−', '-');
    return double.tryParse(normalized)?.isFinite ?? false;
  }

  _SlotParse _parse() {
    final slots = <String, StudioSlot>{};
    final matches = <StudioMatch>[];
    final diagnostics = <StudioDiagnostic>[];
    final specs = <String, String>{};
    var line = 1;
    var scanned = 0;
    for (final m in pattern.allMatches(body)) {
      for (; scanned < m.start; scanned++) {
        if (body.codeUnitAt(scanned) == 0x0A) line++;
      }
      final name = m.group(1)!.trim();
      final markers = m.group(2) ?? '';
      final specKind = m.group(3) ?? '';
      final rest = (m.group(4) ?? '').trim();
      if (!_namePattern.hasMatch(name)) continue;
      final slot = _slot(name, markers, specKind, rest);
      if (slot == null) {
        diagnostics.add(
          StudioDiagnostic.malformed(body.substring(m.start, m.end), line),
        );
        continue;
      }
      matches.add(StudioMatch(name, m.start, m.end));
      final spec = '$markers$specKind$rest';
      if (specs.containsKey(name)) {
        if (specs[name] != spec) {
          diagnostics.add(StudioDiagnostic.conflict(name, line));
        }
        continue;
      }
      specs[name] = spec;
      slots[name] = slot;
    }
    return _SlotParse(
      Map.unmodifiable(slots),
      List.unmodifiable(matches),
      List.unmodifiable(diagnostics),
    );
  }

  /// Builds the slot a spec describes, or null when the spec cannot be read
  /// (the blank then stays literal and a diagnostic is raised).
  StudioSlot? _slot(String name, String markers, String specKind, String rest) {
    if (rest.contains('{{')) return null;
    // Plain name, optionally with ? * # markers. A default or choice list
    // needs its `=`; text after a bare name is a spec nobody can read.
    if (specKind.isEmpty) {
      if (rest.isNotEmpty) return null;
      return StudioSlot(
        name: name,
        // `#` wins over `*` when both are given: the keyboard matters more.
        kind: markers.contains('#')
            ? StudioSlotKind.number
            : markers.contains('*')
            ? StudioSlotKind.multiline
            : StudioSlotKind.text,
        optional: markers.contains('?'),
      );
    }
    final choices = rest.startsWith('[') ? _choices(rest) : null;
    if (choices != null) {
      if (specKind == '+=' && choices.any((choice) => choice.contains(', '))) {
        return null;
      }
      return StudioSlot(
        name: name,
        kind: specKind == '+=' ? StudioSlotKind.multi : StudioSlotKind.choice,
        optional: markers.contains('?'),
        choices: choices,
      );
    }
    if (rest.startsWith('[')) return null; // brackets that do not close
    if (specKind == '+=') return null; // "+=" without a choice list
    return StudioSlot(
      name: name,
      kind: markers.contains('#')
          ? StudioSlotKind.number
          : markers.contains('*')
          ? StudioSlotKind.multiline
          : StudioSlotKind.text,
      optional: markers.contains('?'),
      defaultValue: rest,
    );
  }

  /// `[a|b|c]` → the values, or null when it is not a readable choice list:
  /// unclosed brackets, or an empty value among the choices.
  List<String>? _choices(String rest) {
    if (!rest.endsWith(']')) return null;
    final inner = rest.substring(1, rest.length - 1);
    if (inner.isEmpty) return null;
    final values = <String>[];
    for (final part in inner.split('|')) {
      final value = part.trim();
      if (value.isEmpty || value.contains('[') || value.contains(']')) {
        return null;
      }
      if (!values.contains(value)) values.add(value);
    }
    return values;
  }
}

class _SlotParse {
  const _SlotParse(this.slots, this.matches, this.diagnostics);
  final Map<String, StudioSlot> slots;
  final List<StudioMatch> matches;
  final List<StudioDiagnostic> diagnostics;
}
