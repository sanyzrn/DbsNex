import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_ai/src/cloud/local_budget.dart';

void main() {
  group('block deduplication', () {
    test('double-tagged [nex] + ```nex block parses once', () {
      const reply = '[nex]\n```nex\n{"action":"delete","id":"n1"}\n```';
      final actions = parseAssistantActions(reply);
      expect(actions, hasLength(1));
      expect(actions.single.kind, AssistantActionKind.delete);
      expect(actions.single.noteId, 'n1');
      expect(hasInvalidAssistantAction(reply), isFalse);
      expect(withoutActionBlock(reply), isEmpty);
    });
  });

  group('resilient coercion and strict refusals', () {
    test('accepts string/int bools, string ints, and bare string arrays', () {
      final pin = parseAssistantAction(
        '{"action":"pin","id":"n1","pinned":"false"}',
      )!;
      expect(pin.flag, isFalse);

      final check = parseAssistantAction(
        '{"action":"check","id":"n1","index":"2","done":"yes"}',
      )!;
      expect(check.index, 2);
      expect(check.flag, isTrue);

      final tag = parseAssistantAction(
        '{"action":"tag","id":"n1","add":"work","remove":"home"}',
      )!;
      expect(tag.addTags, ['work']);
      expect(tag.removeTags, ['home']);
    });

    test('normalizes unpadded and space-separated timestamps', () {
      final remind = parseAssistantAction(
        '{"action":"remind","id":"n1","at":"2026-3-5 9:5"}',
      )!;
      expect(remind.at, DateTime(2026, 3, 5, 9, 5));

      expect(
        parseAssistantAction(
          '{"action":"remind","id":"n1","at":"2026-02-30T09:00"}',
        ),
        isNull,
      );
    });

    test('strictly refuses unreadable booleans and invalid clears', () {
      expect(
        parseAssistantAction('{"action":"pin","id":"n1","pinned":"maybe"}'),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"check","id":"n1","index":0,"done":"maybe"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"remind","id":"n1","at":"2026-05-01T09:00","clears":"nope"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"remind","id":"n1","at":"2026-05-01T09:00","repeat":"daily","clears":true}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"commitment","name":"rent","every":1,"unit":"months","notify":"later"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"commitment","name":"rent","every":1,"unit":"months","paused":"later"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"delete_folder","folder":"Work","delete_notes":"maybe"}',
        ),
        isNull,
      );
    });
  });

  group('expanded actions and aliases', () {
    test('create supports title, tags, folder, clears, and deliver_at', () {
      final full = parseAssistantAction(
        '{"action":"create","text":"Pay tax","title":"Tax","add":["finance"],"folder":"Docs","at":"2026-05-01T09:00","repeat":"once","clears":true}',
      )!;
      expect(full.kind, AssistantActionKind.create);
      expect(full.title, 'Tax');
      expect(full.addTags, ['finance']);
      expect(full.folderName, 'Docs');
      expect(full.clears, isTrue);

      final scheduled = parseAssistantAction(
        '{"action":"create","text":"Birthday","deliver_at":"2026-05-02T08:00"}',
      )!;
      expect(scheduled.deliverAt, DateTime(2026, 5, 2, 8, 0));

      // Conflicts refused.
      expect(
        parseAssistantAction(
          '{"action":"create","items":["a"],"deliver_at":"2026-05-02T08:00"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"create","text":"a","at":"2026-05-01T09:00","deliver_at":"2026-05-02T08:00"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"create","text":"a","folder":"Docs","deliver_at":"2026-05-02T08:00"}',
        ),
        isNull,
      );
    });

    test('content, reaction, archive, and scheduled actions', () {
      expect(
        parseAssistantAction('{"action":"append","id":"n1","text":"more"}')
            ?.kind,
        AssistantActionKind.append,
      );
      expect(
        parseAssistantAction('{"action":"caption","id":"n1","text":"desc"}')
            ?.text,
        'desc',
      );
      expect(
        parseAssistantAction('{"action":"caption","id":"n1"}')?.text,
        isNull,
      );
      expect(
        parseAssistantAction('{"action":"emoji","id":"n1","emoji":"⭐"}')?.emoji,
        '⭐',
      );
      expect(
        parseAssistantAction('{"action":"emoji","id":"n1"}')?.emoji,
        isNull,
      );
      expect(
        parseAssistantAction('{"action":"emoji","id":"n1","emoji":"🦄"}'),
        isNull,
      );
      expect(
        parseAssistantAction(
          '{"action":"archive","id":"n1","until":"2026-06-01T09:00"}',
        )?.kind,
        AssistantActionKind.archive,
      );
      expect(
        parseAssistantAction('{"action":"set_aside","id":"n1"}')?.kind,
        AssistantActionKind.archive,
      );
      // Malformed set_aside without id must NOT become an archived lookup.
      expect(
        parseAssistantAction(
          '{"action":"set_aside","until":"2026-06-01T09:00"}',
        ),
        isNull,
      );
      expect(
        parseAssistantAction('{"action":"bring_back","id":"n1"}')?.kind,
        AssistantActionKind.unarchive,
      );
      expect(
        parseAssistantAction(
          '{"action":"schedule","id":"n1","at":"2026-06-01T09:00"}',
        )?.kind,
        AssistantActionKind.schedule,
      );
      expect(
        parseAssistantAction(
          '{"action":"reschedule","text":"later","at":"2026-06-01T09:00"}',
        )?.text,
        'later',
      );
      expect(
        parseAssistantAction('{"action":"send_now","id":"n1"}')?.kind,
        AssistantActionKind.sendNow,
      );
      expect(
        parseAssistantAction('{"action":"discard_scheduled","id":"n1"}')?.kind,
        AssistantActionKind.discardScheduled,
      );
    });

    test('folders, threads, tags, commitments, and lookups', () {
      expect(
        parseAssistantAction('{"action":"folder","id":"n1","folder":"Work"}')
            ?.folderName,
        'Work',
      );
      expect(
        parseAssistantAction('{"action":"unfolder","id":"n1"}')?.kind,
        AssistantActionKind.unfolder,
      );
      expect(
        parseAssistantAction(
          '{"action":"rename_folder","folder":"Old","name":"New"}',
        )?.kind,
        AssistantActionKind.renameFolder,
      );
      expect(
        parseAssistantAction('{"action":"pin_folder","folder":"Work"}')?.flag,
        isTrue,
      );
      expect(
        parseAssistantAction('{"action":"unpin_folder","folder":"Work"}')?.flag,
        isFalse,
      );
      expect(
        parseAssistantAction(
          '{"action":"delete_folder","folder":"Work","delete_notes":true}',
        )?.flag,
        isTrue,
      );
      expect(
        parseAssistantAction(
          '{"action":"thread_remove","ids":["n1"],"name":"Trip"}',
        )?.kind,
        AssistantActionKind.threadRemove,
      );
      expect(
        parseAssistantAction(
          '{"action":"thread_rename","thread":"Trip","name":"Holiday"}',
        )?.kind,
        AssistantActionKind.threadRename,
      );
      expect(
        parseAssistantAction('{"action":"thread_delete","name":"Trip"}')?.kind,
        AssistantActionKind.threadDelete,
      );
      expect(
        parseAssistantAction('{"action":"delete_tag","tag":"old"}')?.kind,
        AssistantActionKind.deleteTag,
      );
      expect(
        parseAssistantAction('{"action":"merge_tag","tag":"job","into":"work"}')
            ?.kind,
        AssistantActionKind.mergeTag,
      );
      final commitment = parseAssistantAction(
        '{"action":"commitment","name":"pills","every":"8","unit":"hours","notify":false,"lead_hours":2,"paused":true}',
      )!;
      expect(commitment.every, 8);
      expect(commitment.notify, isFalse);
      expect(commitment.leadHours, 2);
      expect(commitment.flag, isTrue);
      expect(
        parseAssistantAction('{"action":"commitment_skip","name":"gym"}')?.kind,
        AssistantActionKind.commitmentSkip,
      );
      expect(
        parseAssistantAction(
          '{"action":"commitment_snooze","name":"rent","at":"2026-06-01T09:00"}',
        )?.kind,
        AssistantActionKind.commitmentSnooze,
      );
      expect(
        parseAssistantAction('{"action":"commitment_pause","name":"vitamins"}')
            ?.flag,
        isTrue,
      );
      expect(
        parseAssistantAction('{"action":"commitment_resume","name":"vitamins"}')
            ?.flag,
        isFalse,
      );
      final searchFolder = parseAssistantAction(
        '{"action":"search","folder":"Reading"}',
      )!;
      expect(searchFolder.isRead, isTrue);
      expect(searchFolder.folderName, 'Reading');
      for (final kind in ['folders', 'archived', 'scheduled']) {
        final action = parseAssistantAction('{"action":"$kind"}')!;
        expect(action.isRead, isTrue, reason: kind);
      }
    });
  });

  group('settings allowlist and validation', () {
    test('has 30 keys, validates enums/bools/time, and closes private keys', () {
      expect(assistantSettableKeys, hasLength(30));

      final validSamples = <String, Object>{
        'theme': 'night',
        'language': 'fa',
        'ai_language': 'auto',
        'text_size': 'large',
        'palette': 'porcelain',
        'accent': '1d4ed8',
        'haptics': true,
        'solar_calendar': 'on',
        'secondary_calendar': false,
        'show_greeting': 'yes',
        'show_digest': 'no',
        'show_search': 1,
        'show_tags': 0,
        'show_tool_dates': true,
        'show_tips': false,
        'timeline_grid': true,
        'timeline_arrange': 'tag',
        'card_density': 'compact',
        'daily_nudge': true,
        'daily_nudge_time': '8:05',
        'daily_nudge_memories': false,
        'enter_submits_capture': false,
        'edit_photo_before_capture': true,
        'thread_suggestions': true,
        'brief_style': 'planner',
        'brief_length': 'short',
        'response_style': 'formal',
        'answer_length': 'brief',
        'creativity': 'precise',
        'notes_only': false,
      };
      expect(validSamples.keys.toSet(), assistantSettableKeys);
      for (final entry in validSamples.entries) {
        final action = parseAssistantAction(
          '{"action":"setting","key":"${entry.key}","value":${entry.value is String ? '"${entry.value}"' : entry.value}}',
        );
        expect(action, isNotNull, reason: '${entry.key}=${entry.value}');
      }
      expect(
        parseAssistantAction(
          '{"action":"setting","key":"daily_nudge_time","value":"8:05"}',
        )?.settingValue,
        '08:05',
      );
      expect(
        parseAssistantAction(
          '{"action":"setting","key":"theme","value":"neon"}',
        ),
        isNull,
      );
      for (final closed in [
        'api_key',
        'sync_url',
        'app_lock',
        'app_lock_timing',
        'retention',
        'ai_provider',
        'entitlement',
        'online_link_previews',
        'use_tools',
        'ai_memory',
        'memory',
        'notes_context',
        'brief_unlimited',
        'background',
        'comfort_mode',
      ]) {
        expect(
          parseAssistantAction(
            '{"action":"setting","key":"$closed","value":"on"}',
          ),
          isNull,
          reason: '$closed must remain closed',
        );
      }
    });
  });

  group('prompt clock and compact settings', () {
    test(
      'includes Solar Hijri in _nowLine and currentSettings in compact mode',
      () {
        final adapter = CloudAIAdapter(config: const AiProviderConfig());
        final prompt = adapter.chatSystemPrompt(
          AiChatOptions(
            canAct: true,
            now: DateTime(2026, 3, 12, 14, 5),
            currentSettings: 'theme=dark, solar_calendar=on',
          ),
          compactActions: true,
        );
        expect(prompt, contains('Solar Hijri: 1404-12-21, 21 Esfand 1404'));
        expect(prompt, contains('theme=dark, solar_calendar=on'));
        expect(
          LocalBudget.estimate(assistantActionPromptCompact),
          lessThan(1150),
        );
      },
    );
  });
}
