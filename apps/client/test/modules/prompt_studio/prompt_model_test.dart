import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/prompt_studio/prompt_model.dart';
import 'package:nex_client/modules/prompt_studio/studio_editor.dart'
    show blankSyntax;

void main() {
  test('slots support Persian and deduplicate in first-appearance order', () {
    final t = PromptTemplate('{{موضوع}} {{role}} {{موضوع}} {{ role }}');
    expect(t.slotNames, ['موضوع', 'role']);
    expect(t.fill({'موضوع': 'نکس', 'role': 'editor'}), 'نکس editor نکس editor');
  });
  test(
    'JSON, markdown, single braces, malformed and triple braces stay literal',
    () {
      final t = PromptTemplate(
        '{"key": "value"} [label](url) {topic} {{{role}}} {{bad:slot}}',
      );
      expect(t.slots, isEmpty);
      expect(t.fill({'key': 'wrong'}), t.body);
    },
  );
  test('replacement is literal and not recursive', () {
    final t = PromptTemplate('{{first}} / {{second}}');
    expect(
      t.fill({'first': r'$1 {{second}}', 'second': 'ok'}),
      r'$1 {{second}} / ok',
    );
  });
  test('blank values are missing while 0 is a real value', () {
    final t = PromptTemplate('{{a}} {{b}}');
    expect(t.missing({'a': '  ', 'b': '0'}), ['a']);
    expect(t.fill({'a': '  ', 'b': '0'}), '{{a}} 0');
  });
  test('slot names have a bounded grammar', () {
    expect(PromptTemplate('{{${'a' * 41}}}').slotNames, isEmpty);
    expect(PromptTemplate('{{two\nlines}}').slotNames, isEmpty);
    expect(PromptTemplate('{{file_name-1}}').slotNames, ['file_name-1']);
  });

  test('v2 markers parse: optional, tall, number, default, choices', () {
    final t = PromptTemplate(
      'a {{plain}} b {{opt?}} c {{tall*}} d {{count#}} e {{withDefault=fallback}} '
      'f {{pick=[one|two]}} g {{tags+=[a|b|c]}} h {{combo?*=note}}',
    );
    expect(t.slotNames, [
      'plain',
      'opt',
      'tall',
      'count',
      'withDefault',
      'pick',
      'tags',
      'combo',
    ]);
    expect(t.slots['plain']!.kind, StudioSlotKind.text);
    expect(t.slots['opt']!.optional, isTrue);
    expect(t.slots['tall']!.kind, StudioSlotKind.multiline);
    expect(t.slots['count']!.kind, StudioSlotKind.number);
    expect(t.slots['withDefault']!.defaultValue, 'fallback');
    expect(t.slots['pick']!.choices, ['one', 'two']);
    expect(t.slots['pick']!.kind, StudioSlotKind.choice);
    expect(t.slots['tags']!.kind, StudioSlotKind.multi);
    expect(t.slots['combo']!.kind, StudioSlotKind.multiline);
    expect(t.slots['combo']!.optional, isTrue);
    expect(t.slots['combo']!.defaultValue, 'note');
    expect(t.diagnostics, isEmpty);
  });

  test('defaults pre-fill, do not block Copy, and clear for real', () {
    final t = PromptTemplate('Hello {{name=friend}}');
    // The default is offered but the blank is still missing until filled.
    expect(t.missing({'name': ''}), ['name']);
    expect(t.fill({'name': ''}), 'Hello {{name=friend}}');
  });

  test('optional blanks never block and disappear when empty', () {
    final t = PromptTemplate('A {{x?}} B');
    expect(t.missing({}), isEmpty);
    expect(t.fill({}), 'A  B');
    expect(t.fill({'x': 'kept'}), 'A kept B');
  });

  test('number blanks report non-numeric values', () {
    final t = PromptTemplate('{{n#}} items');
    expect(t.numericIssues({'n': '12'}), isEmpty);
    expect(t.numericIssues({'n': '12.5'}), isEmpty);
    expect(t.numericIssues({'n': 'twelve'}), ['n']);
    expect(t.numericIssues({'n': '−۱۲٫۵'}), isEmpty);
    expect(t.numericIssues({'n': '١٢،٥'}), isEmpty);
    expect(t.numericIssues({'n': '۱۲,۵'}), isEmpty);
    expect(t.fill({'n': '−۱۲٫۵'}), '−۱۲٫۵ items');
    expect(t.numericIssues({'n': 'NaN'}), ['n']);
    expect(t.numericIssues({'n': 'Infinity'}), ['n']);
    expect(t.numericIssues({'n': ''}), isEmpty);
  });

  test(
    'visual choice syntax round-trips as single and multiple selections',
    () {
      for (final kind in [StudioSlotKind.choice, StudioSlotKind.multi]) {
        final syntax = blankSyntax(
          name: 'لحن',
          kind: kind,
          optional: true,
          choices: ['رسمی', 'دوستانه'],
        );
        final template = PromptTemplate(syntax);
        final slot = template.slots['لحن']!;
        expect(slot.kind, kind);
        expect(slot.optional, isTrue);
        expect(slot.choices, ['رسمی', 'دوستانه']);
      }
    },
  );

  test('multi-choice blanks join with ", " in the result', () {
    final t = PromptTemplate('Tone: {{tone+=[formal|warm|concise]}}');
    expect(t.fill({'tone': 'warm, concise'}), 'Tone: warm, concise');
  });

  test('conflicting specs for one name keep the first and report it', () {
    final t = PromptTemplate('{{mode=[a|b]}} {{mode=[c|d]}}');
    expect(t.slots['mode']!.choices, ['a', 'b']);
    expect(t.diagnostics, hasLength(1));
    expect(t.diagnostics.first.kind, StudioDiagnosticKind.conflict);
    expect(t.diagnostics.first.name, 'mode');
  });

  test('malformed specs stay literal and are diagnosed', () {
    final t = PromptTemplate('{{bad:spec}} ok');
    expect(t.slotNames, isEmpty);
    expect(t.fill({}), t.body);
    expect(t.diagnostics, isNotEmpty);
    expect(t.diagnostics.first.kind, StudioDiagnosticKind.malformed);
  });

  test('a malformed occurrence does not shadow or inherit a valid blank', () {
    final t = PromptTemplate('{{topic: bad}}\n{{topic}} {{topic+abc}}');
    expect(t.slotNames, ['topic']);
    expect(t.fill({'topic': 'Nex'}), '{{topic: bad}}\nNex {{topic+abc}}');
    expect(t.diagnostics.map((diagnostic) => diagnostic.line), [1, 2]);
  });

  test('v1 bodies keep parsing byte-for-byte: JSON, RTL and mixed content', () {
    final body = '{"json": "{{not a blank"} {{موضوع}} `{{code}}`\u200f{{rtl}}';
    final t = PromptTemplate(body);
    expect(t.slotNames, ['موضوع', 'code', 'rtl']);
  });

  test('usage counters and dates read defensively', () {
    expect(PromptEntry('a', {'uses': 3}).uses, 3);
    expect(PromptEntry('a', {'uses': 'x'}).uses, 0);
    expect(PromptEntry('a', {}).uses, 0);
    expect(PromptEntry('a', {}).lastUsedAt, isNull);
    expect(
      PromptEntry('a', {'lastUsedAt': '2026-01-02T03:04:05'}).lastUsedAt,
      DateTime(2026, 1, 2, 3, 4, 5),
    );
    expect(PromptEntry('a', {'lastUsedAt': 5}).lastUsedAt, isNull);
  });

  test('whole-line diffs mark equal, removed and added lines in order', () {
    final diff = promptDiff('one\ntwo\nthree', 'one\nTWO\nthree\nfour');
    // A prefix/suffix diff: the changed middle is removed then added, in
    // order, with the untouched head and tail kept as equal lines.
    expect(diff.map((l) => '${l.kind.name}:${l.text}').toList(), [
      'equal:one',
      'removed:two',
      'removed:three',
      'added:TWO',
      'added:three',
      'added:four',
    ]);
    expect(
      promptDiff('same', 'same').every((l) => l.kind == StudioDiffKind.equal),
      isTrue,
    );
    expect(promptDiff('', 'new').single.kind, StudioDiffKind.added);
  });
  test('malformed records are repairable, never converted into valid empty prompts', () {
    for (final raw in <Map<String, Object?>>[
      {},
      {'v': 99},
      {'v': 1, 'body': 4},
      {'v': 1, 'title': 'x', 'body': ' '},
      {'v': 1, 'title': 'x', 'body': 'a' * 50001},
    ]) {
      final p = PromptEntry('a', raw);
      expect(p.valid, isFalse);
      expect(() => p.history, returnsNormally);
    }
  });
  test(
    'search handles Persian Arabic variants, notes, category and whitespace',
    () {
      final p = PromptEntry('a', {
        'title': 'طراحی',
        'category': 'بسته بندی',
        'notes': 'My NOTE',
      });
      expect(p.matches('طراحي'), isTrue);
      expect(p.matches('بسته   بندی'), isTrue);
      expect(p.matches('my note'), isTrue);
    },
  );
  test('history skips malformed snapshots and is bounded', () {
    final p = PromptEntry('a', {
      'history': [
        null,
        3,
        <String, Object?>{},
        for (var i = 0; i < 30; i++)
          {'title': '$i', 'body': 'old', 'future': true},
      ],
    });
    expect(p.history.length, 10);
    expect(p.history.first['future'], true);
  });

  group('library search and tags', () {
    test('Persian and Arabic-Indic digits fold to the same search text', () {
      final p = PromptEntry('a', {
        'title': 'نسخهٔ 3',
        'body': 'پارامتر 12 را تنظیم کن',
      });
      expect(p.matches('۱۲'), isTrue);
      expect(p.matches('٣'), isTrue);
      expect(p.matches('نسخهٔ ۳'), isTrue);
    });
    test('zero-width joiners and tatweel are folded away', () {
      final p = PromptEntry('a', {'title': 'می‌روم', 'body': 'کتـــاب'});
      expect(p.matches('میروم'), isTrue);
      expect(p.matches('کتاب'), isTrue);
    });
    test('tags are read defensively: trimmed, bounded, never null', () {
      expect(PromptEntry('a', {}).tags, isEmpty);
      expect(PromptEntry('a', {'tags': 'work'}).tags, isEmpty);
      final messy = PromptEntry('a', {
        'tags': [' work ', 3, '', for (var i = 0; i < 20; i++) 'tag$i'],
      });
      expect(messy.tags.first, 'work');
      expect(messy.tags.length, 12);
      expect(messy.tags.contains(''), isFalse);
    });
    test('a tag alone finds its prompt, folded once into the search text', () {
      final p = PromptEntry('a', {
        'title': 'x',
        'body': 'y',
        'tags': ['SQL'],
      });
      expect(p.matches('sql'), isTrue);
      expect(
        PromptEntry('a', {'title': 'x', 'body': 'y'}).matches('sql'),
        isFalse,
      );
    });
    test('lastChangedAt reads updatedAt and falls back to the epoch', () {
      expect(
        PromptEntry('a', {
          'title': 't',
          'body': 'b',
          'updatedAt': '2026-11-01T09:00:00.000Z',
        }).lastChangedAt,
        DateTime.parse('2026-11-01T09:00:00.000Z'),
      );
      expect(
        PromptEntry('a', {'title': 't', 'body': 'b'}).lastChangedAt,
        DateTime.fromMillisecondsSinceEpoch(0),
      );
    });
  });
}
