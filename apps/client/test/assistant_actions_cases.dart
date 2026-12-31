part of 'assistant_test.dart';

void _assistantActions() {
  group('assistant actions', () {
    test('one action can name several notes, and becomes one per note', () {
      final actions = parseAssistantActions(
        '```nex\n{"action": "tag", "ids": ["a", "b", "c"], "add": ["work"]}\n```',
      );
      expect(actions.map((a) => a.kind), everyElement(AssistantActionKind.tag));
      expect(actions.map((a) => a.noteId), ['a', 'b', 'c']);
      expect(actions.first.addTags, ['work']);
    });

    test('notes go into a thread by name; a merge keeps its ids together', () {
      final thread = parseAssistantAction(
        '{"action": "thread", "ids": ["a", "b"], "name": "Trip"}',
      );
      expect(thread?.kind, AssistantActionKind.thread);
      expect(thread?.noteIds, ['a', 'b']);
      expect(thread?.threadName, 'Trip');
      expect(thread?.isRead, isFalse);
      final merge = parseAssistantActions(
        '{"action": "merge", "ids": ["a", "b"], "text": "both"}',
      );
      expect(merge.single.noteIds, ['a', 'b']);
    });

    test('a tag, a thread or the thread list can be read without asking', () {
      final tag = parseAssistantAction('{"action": "search", "tag": "work"}');
      expect(tag?.kind, AssistantActionKind.search);
      expect(tag?.tagName, 'work');
      expect(tag?.isRead, isTrue);
      final thread = parseAssistantAction(
        '{"action": "search", "thread": "Trip"}',
      );
      expect(thread?.threadName, 'Trip');
      final threads = parseAssistantAction('{"action": "threads"}');
      expect(threads?.kind, AssistantActionKind.threads);
      expect(threads?.isRead, isTrue);
    });

    test('the tags, the recurring items and Recently Deleted are reads', () {
      for (final (wire, kind) in [
        ('tags', AssistantActionKind.tags),
        ('commitments', AssistantActionKind.commitments),
        ('deleted', AssistantActionKind.deleted),
      ]) {
        final action = parseAssistantAction('{"action": "$wire"}');
        expect(action?.kind, kind);
        expect(action?.isRead, isTrue);
      }
    });

    test('reads a fenced action block', () {
      final action = parseAssistantAction('''
```nex
{"action": "create", "text": "buy oat milk"}
```
''');
      expect(action?.kind, AssistantActionKind.create);
      expect(action?.text, 'buy oat milk');
    });

    test('survives the fences models actually write', () {
      // Prose in front of the block, and `json` instead of `nex` — both
      // forbidden by the prompt and both routinely produced anyway.
      final action = parseAssistantAction('''
Sure, here you go:

```json
{"action": "delete", "id": "n-42"}
```
''');
      expect(action?.kind, AssistantActionKind.delete);
      expect(action?.noteId, 'n-42');
    });

    test('an answer that merely mentions JSON is not an action', () {
      expect(
        parseAssistantAction('You wrote three notes about the cooler.'),
        isNull,
      );
      expect(parseAssistantAction('```\nnot json at all\n```'), isNull);
    });

    test('an unfenced action survives whatever the model put in front', () {
      // Reported from a real conversation: the reply came back as
      // `🔍 {"action": "create", ...}` and the app showed that JSON to the
      // user as the assistant's answer. The parser required an unfenced reply
      // to *be* JSON, so one emoji in front turned a note into a wall of
      // protocol — and the emoji was there because this release had just
      // asked the assistant to use them.
      final action = parseAssistantAction(
        '🔍 {"action": "create", "text": "call the plumber"}',
      );
      expect(action?.kind, AssistantActionKind.create);
      expect(action?.text, 'call the plumber');

      // Same for a word in front, which is the older and commoner version of
      // the same failure.
      expect(
        parseAssistantAction('Sure: {"action": "delete", "id": "n1"}')?.kind,
        AssistantActionKind.delete,
      );
    });

    test('a brace inside note text does not end the object early', () {
      // The reason this is a scan and not a regex: `}` is legal inside a JSON
      // string, and a note about a shell script contains one.
      final action = parseAssistantAction(
        r'{"action": "create", "text": "run ${HOME}/bin/x"}',
      );
      expect(action?.text, r'run ${HOME}/bin/x');
    });

    test('a half-written action is refused rather than half-applied', () {
      // An edit with no id would otherwise be indistinguishable from an edit
      // of whichever note happened to be first.
      expect(parseAssistantAction('{"action":"edit","text":"x"}'), isNull);
      expect(parseAssistantAction('{"action":"delete"}'), isNull);
      // A tag action changing nothing is not an action.
      expect(
        parseAssistantAction('{"action":"tag","id":"n1","add":[]}'),
        isNull,
      );
    });

    test('tags split into what is added and what is taken away', () {
      final action = parseAssistantAction(
        '{"action":"tag","id":"n1","add":["work","urgent"],"remove":["home"]}',
      );
      expect(action?.kind, AssistantActionKind.tag);
      expect(action?.addTags, ['work', 'urgent']);
      expect(action?.removeTags, ['home']);
    });

    test('several blocks in one reply are all read, in order', () {
      // A real request often is more than one change: "tag these two and
      // delete the third" is three actions and one intention.
      final actions = parseAssistantActions('''
```nex
{"action": "tag", "id": "a", "add": ["work"]}
```
```nex
{"action": "delete", "id": "b"}
```
''');
      expect(actions.map((a) => a.kind), [
        AssistantActionKind.tag,
        AssistantActionKind.delete,
      ]);
      expect(actions.last.noteId, 'b');
    });

    test('bare JSON with no fence still counts', () {
      // Models drop the fence once the prompt has been in context a while.
      // Refusing it would mean acting works for the first few messages of a
      // conversation and then quietly stops.
      final actions = parseAssistantActions('{"action":"delete","id":"a"}');
      expect(actions.single.kind, AssistantActionKind.delete);
    });

    test('a search is a read, and marked as one', () {
      final action = parseAssistantAction(
        '{"action":"search","query":"cooler"}',
      );
      expect(action?.kind, AssistantActionKind.search);
      expect(action?.text, 'cooler');
      expect(action?.isRead, isTrue);
      expect(
        parseAssistantAction('{"action":"delete","id":"a"}')?.isRead,
        isFalse,
      );
    });

    test('a merge needs at least two notes', () {
      expect(
        parseAssistantAction('{"action":"merge","ids":["a"]}'),
        isNull,
        reason: 'merging one note is a rename with extra steps',
      );
      final action = parseAssistantAction(
        '{"action":"merge","ids":["a","b"],"text":"both"}',
      );
      expect(action?.noteIds, ['a', 'b']);
      expect(action?.text, 'both');
    });

    test('checklist conversion and ticking carry what they need', () {
      expect(
        parseAssistantAction('{"action":"to_checklist","id":"a"}')?.kind,
        AssistantActionKind.toChecklist,
      );
      final tick = parseAssistantAction(
        '{"action":"check","id":"a","index":2}',
      );
      expect(tick?.index, 2);
      // Without an index there is no item to tick.
      expect(parseAssistantAction('{"action":"check","id":"a"}'), isNull);
    });

    test('only the settings this app offered can be changed', () {
      final ok = parseAssistantAction(
        '{"action":"setting","key":"theme","value":"dark"}',
      );
      expect(ok?.settingKey, 'theme');
      expect(ok?.settingValue, 'dark');
      // The ones that must never move because a model read a sentence a
      // certain way.
      for (final key in ['api_key', 'sync_url', 'ai.key.openai', 'retention']) {
        expect(
          parseAssistantAction('{"action":"setting","key":"$key","value":"x"}'),
          isNull,
          reason: '$key is not the assistant\'s to change',
        );
      }
    });

    test('a reminder is a date and a repeat', () {
      // The verb an assistant is actually for, and the one this protocol was
      // missing while the daily brief was built almost entirely out of what
      // is due.
      final action = parseAssistantAction(
        '{"action":"remind","id":"n-1","at":"2026-03-14T09:00",'
        '"repeat":"weekly"}',
      );
      expect(action?.kind, AssistantActionKind.remind);
      expect(action?.noteId, 'n-1');
      expect(action?.at, DateTime(2026, 3, 14, 9));
      expect(action?.at?.isUtc, isFalse, reason: 'nine means nine here');
      expect(action?.repeat, NoteRepeat.weekly);
    });

    test('a new note can carry its reminder', () {
      // "Remind me on Saturday at nine to see the doctor" had no way
      // through: remind needs an id, and the note did not exist yet.
      final action = parseAssistantAction(
        '{"action":"create","text":"See the doctor",'
        '"at":"2026-03-14T09:00","repeat":"weekly"}',
      );
      expect(action?.kind, AssistantActionKind.create);
      expect(action?.text, 'See the doctor');
      expect(action?.at, DateTime(2026, 3, 14, 9));
      expect(action?.repeat, NoteRepeat.weekly);
      expect(
        parseAssistantAction(
          '{"action":"create","text":"See the doctor","at":"saturday"}',
        ),
        isNull,
        reason: 'saved without the reminder asked for would look done',
      );
      expect(
        parseAssistantAction('{"action":"create","text":"plain"}')?.at,
        isNull,
      );
    });

    test('a reminder with no date is the one that cancels it', () {
      final action = parseAssistantAction('{"action":"remind","id":"n-1"}');
      expect(action?.kind, AssistantActionKind.remind);
      expect(action?.at, isNull);
    });

    test('a date that cannot be read is refused, not treated as a cancel', () {
      // The failure this prevents is the worst one available here: the user
      // asked for a reminder, the model wrote a date wrong, and the app
      // silently removed the reminder they already had.
      expect(
        parseAssistantAction('{"action":"remind","id":"n-1","at":"friday"}'),
        isNull,
      );
      expect(
        parseAssistantAction('{"action":"remind","id":"n-1","at":""}'),
        isNull,
      );
    });

    test('an unknown repeat is once, not a parse failure', () {
      final action = parseAssistantAction(
        '{"action":"remind","id":"n-1","at":"2026-03-14T09:00",'
        '"repeat":"fortnightly"}',
      );
      expect(action?.repeat, NoteRepeat.once);
    });

    test('pin goes both ways, and defaults to pinning', () {
      expect(
        parseAssistantAction('{"action":"pin","id":"n-1"}')?.flag,
        isTrue,
        reason: '"pin this" said which one it meant',
      );
      expect(
        parseAssistantAction('{"action":"pin","id":"n-1","pinned":false}')
            ?.flag,
        isFalse,
      );
      final unpin = parseAssistantAction('{"action":"unpin","id":"n-1"}');
      expect(unpin?.kind, AssistantActionKind.pin);
      expect(unpin?.flag, isFalse);
    });

    test('a title with no text clears it', () {
      expect(
        parseAssistantAction('{"action":"title","id":"n-1","text":"Boiler"}')
            ?.text,
        'Boiler',
      );
      final cleared = parseAssistantAction('{"action":"title","id":"n-1"}');
      expect(cleared?.kind, AssistantActionKind.title);
      expect(cleared?.text, isNull);
    });

    test('a restore names a note that is deliberately not in the library', () {
      final action = parseAssistantAction('{"action":"restore","id":"n-9"}');
      expect(action?.kind, AssistantActionKind.restore);
      expect(action?.noteId, 'n-9');
    });

    test('a create with items is a checklist, not a note with lines in it', () {
      // "A shopping list with bread, milk and eggs" used to come back as a
      // text note — which looks almost right and has nothing to tick.
      final action = parseAssistantAction(
        '{"action":"create","items":["bread","milk","eggs"]}',
      );
      expect(action?.kind, AssistantActionKind.create);
      expect(action?.items, ['bread', 'milk', 'eggs']);
      // And still carries the text, so the confirmation card can show what
      // is about to be written without knowing it is a checklist.
      expect(action?.text, 'bread\nmilk\neggs');
    });

    test('a tag rename needs two different names', () {
      final action = parseAssistantAction(
        '{"action":"rename_tag","tag":"work","name":"job"}',
      );
      expect(action?.kind, AssistantActionKind.renameTag);
      expect(action?.tagName, 'work');
      expect(action?.text, 'job');
      // Renaming a tag to itself is not a change, and renaming it to nothing
      // is a tag nobody can see.
      expect(
        parseAssistantAction(
          '{"action":"rename_tag","tag":"work","name":"Work"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction('{"action":"rename_tag","tag":"work"}'),
        isNull,
      );
    });

    test('a tag colour must be one the app can paint', () {
      expect(
        parseAssistantAction(
          '{"action":"tag_color","tag":"work","color":"1d4ed8"}',
        )?.text,
        '#1D4ED8',
        reason: 'the missing hash is a thing models do, not a bad colour',
      );
      expect(
        parseAssistantAction(
          '{"action":"tag_color","tag":"work","color":"default"}',
        )?.text,
        isNull,
        reason: 'clearing it back to the shipped colour',
      );
      // "blue" stored in that slot is a tag that renders as no colour at all
      // with nothing on screen to say why.
      for (final bad in ['blue', '#12', '#GGGGGG']) {
        expect(
          parseAssistantAction(
            '{"action":"tag_color","tag":"work","color":"$bad"}',
          ),
          isNull,
          reason: '$bad is not a colour this app can store',
        );
      }
    });

    test('the settings list grew and its boundary did not move', () {
      // Everything on the list passes the same three tests: changed by hand
      // from a settings screen, visible the moment it changes, reversible in
      // one tap. These are the ones that do not.
      for (final key in [
        'api_key',
        'sync_url',
        'ai.key.openai',
        'retention',
        'app_lock',
        'app_lock_timing',
        'ai_provider',
        'entitlement',
      ]) {
        expect(
          parseAssistantAction('{"action":"setting","key":"$key","value":"x"}'),
          isNull,
          reason: '$key is not the assistant\'s to change',
        );
      }
      // And a few that are.
      for (final (key, value) in const [
        ('text_size', 'large'),
        ('daily_nudge', 'on'),
        ('palette', 'paper'),
        ('show_tags', 'off'),
      ]) {
        expect(
          parseAssistantAction(
            '{"action":"setting","key":"$key","value":"$value"}',
          )?.settingKey,
          key,
        );
        expect(
          parseAssistantAction('{"action":"setting","key":"$key","value":"x"}'),
          isNull,
          reason: '$key must reject invalid value x',
        );
      }
    });

    test('settings that left the settings screen left the list too', () {
      // Background patterns were replaced by whole-app palettes and Comfort
      // Mode was hidden. Offered to the model, the first reported a change
      // that showed nothing and the second turned on something with no
      // switch left to turn it off.
      for (final key in ['background', 'comfort_mode']) {
        expect(
          parseAssistantAction(
            '{"action":"setting","key":"$key","value":"on"}',
          ),
          isNull,
          reason: '$key has no control a person can reach',
        );
      }
    });

    test('an accent is normalised before it is offered for confirmation', () {
      // Passed through raw, a colour without its `#` was confirmed by the user
      // and then silently rejected by the check that applies it.
      String? accent(String value) => parseAssistantAction(
        '{"action":"setting","key":"accent","value":"$value"}',
      )?.settingValue;
      expect(accent('1d4ed8'), '#1D4ED8');
      expect(accent('#1d4ed8'), '#1D4ED8');
      expect(accent('default'), 'default');
      expect(accent('blue'), isNull);
    });

    test('a recurring item needs to say how often', () {
      // "Every what?" has no sensible guess, and a wrong one is an insurance
      // renewal quietly set to every day.
      final yearly = parseAssistantAction(
        '{"action":"commitment","name":"car insurance","every":1,'
        '"unit":"years","at":"2027-03-14T09:00"}',
      );
      expect(yearly?.kind, AssistantActionKind.commitment);
      expect(yearly?.commitmentName, 'car insurance');
      expect(yearly?.cadence, NexCadence.years);
      expect(yearly?.every, 1);
      expect(yearly?.at, DateTime(2027, 3, 14, 9));

      expect(
        parseAssistantAction('{"action":"commitment","name":"x","every":1}'),
        isNull,
        reason: 'no unit is not an action',
      );
      expect(
        parseAssistantAction(
          '{"action":"commitment","name":"x","unit":"fortnights"}',
        ),
        isNull,
      );
    });

    test('a recurring item may be edited without restating its date', () {
      // Saying "make it every three months" should not force the model to
      // repeat a due date it was never told.
      final action = parseAssistantAction(
        '{"action":"commitment","name":"rent","every":3,"unit":"months"}',
      );
      expect(action?.cadence, NexCadence.months);
      expect(action?.every, 3);
      expect(action?.at, isNull);
    });

    test('a date that cannot be read refuses the whole thing', () {
      expect(
        parseAssistantAction(
          '{"action":"commitment","name":"rent","unit":"months","at":"soon"}',
        ),
        isNull,
      );
    });

    test('done and gone name the item rather than carrying a date', () {
      // Ticking one off rolls it forward by itself — the app works out when,
      // and a date from the model here would be the model overriding
      // arithmetic it cannot see.
      final met = parseAssistantAction(
        '{"action":"commitment_met","name":"drink water"}',
      );
      expect(met?.kind, AssistantActionKind.commitmentMet);
      expect(met?.commitmentName, 'drink water');
      expect(met?.at, isNull);

      final gone = parseAssistantAction(
        '{"action":"commitment_delete","name":"gym membership"}',
      );
      expect(gone?.kind, AssistantActionKind.commitmentDelete);
      expect(gone?.commitmentName, 'gym membership');
    });

    test('singular and plural units are both accepted', () {
      // Models write both, and refusing one of them is a feature that works
      // half the time.
      for (final unit in ['hour', 'hours']) {
        expect(
          parseAssistantAction(
            '{"action":"commitment","name":"tablet","every":8,"unit":"$unit"}',
          )?.cadence,
          NexCadence.hours,
        );
      }
    });

    test('an untagged fence is quoted material, never an action (AI-06)', () {
      expect(
        parseAssistantActions(
          'Your note says:\n```\n{"action":"delete","id":"a"}\n```',
        ),
        isEmpty,
      );
      // A tagged block still acts, and a bare object outside any fence too.
      expect(
        parseAssistantActions('```nex\n{"action":"delete","id":"a"}\n```'),
        hasLength(1),
      );
      expect(
        parseAssistantActions('Sure: {"action":"delete","id":"a"}'),
        hasLength(1),
      );
    });

    test('"done" sets the direction of a tick (AI-02)', () {
      final action = parseAssistantActions(
        '```nex\n{"action":"check","id":"a","index":0,"done":false}\n```',
      ).single;
      expect(action.flag, isFalse);
    });

    test('prose around a block survives without the block', () {
      const reply =
          'Deleting that one.\n```nex\n{"action":"delete","id":"a"}\n```';
      expect(withoutActionBlock(reply), 'Deleting that one.');
    });
  });
}
