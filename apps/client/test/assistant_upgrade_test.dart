import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/assistant_screen.dart';
import 'package:nex_client/screens/memory_screen.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

http.Response _reply(String content) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'choices': [
        {
          'message': {'content': content},
        },
      ],
    }),
  ),
  200,
  headers: const {'content-type': 'application/json'},
);

void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create();
    await harness.preferences.setAiEnabled(true);
    await harness.preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test-key'),
    );
    addTearDown(() => harness.dispose());
  });

  Future<void> openSheet(
    WidgetTester tester, {
    required http.Client client,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AiChatSheet(
            preferences: harness.preferences,
            services: harness.services,
            history: harness.preferences.chatHistory,
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> ask(WidgetTester tester, String text) async {
    final field = find.descendant(
      of: find.byType(AiChatSheet),
      matching: nexInputs(),
    );
    await enterNexText(tester, field, text);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pumpAndSettle();
  }

  test('questionKeywords strips English and Persian scaffolding', () {
    expect(
      questionKeywords('What did I write about the dentist?'),
      containsAll(['write', 'dentist']),
    );
    expect(
      questionKeywords('یادداشت‌های من درباره دندانپزشک چه بود؟'),
      contains('دندانپزشک'),
    );
  });

  testWidgets('empty library still enables actions and creates a note', (
    tester,
  ) async {
    final bodies = <String>[];
    await openSheet(
      tester,
      client: MockClient((request) async {
        bodies.add(request.body);
        return _reply('```nex\n{"action":"create","text":"first note"}\n```');
      }),
    );
    await ask(tester, 'save first note');
    expect(bodies.single, contains('action'));
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final notes = await harness.services.timeline(limit: 10);
    expect(notes.map((n) => n.content), contains('first note'));
  });

  testWidgets('sentence search finds matches without duplicates in context', (
    tester,
  ) async {
    await harness.services.captureText('dentist appointment at 4pm');
    final requests = <String>[];
    await openSheet(
      tester,
      client: MockClient((request) async {
        requests.add(request.body);
        return _reply('Found it.');
      }),
    );
    await ask(tester, 'What did I save about the dentist?');
    final payload = jsonDecode(requests.single) as Map<String, dynamic>;
    final allText = (payload['messages'] as List)
        .map((m) => m['content'] as String)
        .join('\n');
    expect(RegExp('dentist appointment at 4pm').allMatches(allText).length, 1);
  });

  testWidgets('link edit/append preserve URL and archived notes stay read-only', (
    tester,
  ) async {
    final link = (await harness.services.captureLink('https://example.com'))!;
    await harness.services.setCaption(link.id, 'old caption');
    var turn = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        turn++;
        return switch (turn) {
          1 => _reply(
            '```nex\n{"action":"edit","id":"${link.id}","text":"new caption"}\n```',
          ),
          2 => _reply('```nex\n{"action":"archive","id":"${link.id}"}\n```'),
          _ => _reply(
            '```nex\n{"action":"edit","id":"${link.id}","text":"blocked"}\n```',
          ),
        };
      }),
    );
    await ask(tester, 'update link caption');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final afterEdit = (await harness.services.getById(link.id))!;
    expect(afterEdit.linkUrl, 'https://example.com');
    expect(afterEdit.caption, 'new caption');

    await ask(tester, 'archive link');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect((await harness.services.getById(link.id))!.isSetAside(), isTrue);

    await ask(tester, 'edit archived link');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('read-only'), findsOneWidget);
    expect((await harness.services.getById(link.id))!.caption, 'new caption');
  });

  testWidgets('to_checklist preserves metadata and empty merge is refused', (
    tester,
  ) async {
    final note = (await harness.services.captureText('bread\nmilk'))!;
    await harness.services.setTitle(note.id, 'Shop');
    await harness.services.addTag(noteId: note.id, name: 'errands');
    await harness.services.setNoteEmoji(note.id, '⭐');
    final blank1 = (await harness.services.captureText(' '))!;
    final blank2 = (await harness.services.captureText(' '))!;
    var turn = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        turn++;
        return turn == 1
            ? _reply('```nex\n{"action":"to_checklist","id":"${note.id}"}\n```')
            : _reply(
                '```nex\n{"action":"merge","ids":["${blank1.id}","${blank2.id}"]}\n```',
              );
      }),
    );
    await ask(tester, 'make checklist');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final list = (await harness.services.timeline(limit: 10))
        .where((n) => n.type == NoteType.checklist)
        .single;
    expect(list.title, 'Shop');
    expect(list.emoji, '⭐');
    expect(list.tags.map((t) => t.name), contains('errands'));

    await ask(tester, 'merge empty notes');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('no text to save'), findsOneWidget);
  });

  testWidgets('folder actions clamp to 32 chars, show counts, read contents, '
      'and undo', (tester) async {
    final note = (await harness.services.captureText('novel notes'))!;
    final longName = 'A' * 40;
    final clamped = 'A' * 32;
    var step = 0;
    final requests = <String>[];
    await openSheet(
      tester,
      client: MockClient((request) async {
        requests.add(request.body);
        step++;
        return switch (step) {
          1 => _reply(
            '```nex\n{"action":"folder","id":"${note.id}","folder":"$longName"}\n```',
          ),
          2 => _reply('```nex\n{"action":"search","folder":"$clamped"}\n```'),
          3 => _reply('You have novel notes inside.'),
          _ => _reply(
            '```nex\n{"action":"delete_folder","folder":"$clamped","delete_notes":false}\n```',
          ),
        };
      }),
    );
    await ask(tester, 'put note in folder');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final index = await harness.services.worker.folderIndex();
    expect(index.folders.single.name, clamped);

    await ask(tester, 'what is in $clamped');
    await tester.pumpAndSettle();
    expect(find.text('You have novel notes inside.'), findsOneWidget);
    expect(requests.last, contains('novel notes'));

    await ask(tester, 'delete that folder');
    expect(find.textContaining('keep its 1 note on Home?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect((await harness.services.worker.folderIndex()).folders, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();
    expect((await harness.services.worker.folderIndex()).folders, hasLength(1));
  });

  testWidgets('archived and scheduled lookups always wait for confirmation', (
    tester,
  ) async {
    var calls = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        calls++;
        return calls == 1
            ? _reply('```nex\n{"action":"archived"}\n```')
            : _reply('Done reading archive.');
      }),
    );
    await ask(tester, 'show my archived notes');
    expect(calls, 1);
    expect(
      find.text('Read your archived notes for this answer?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets(
    'paused and early-window commitment_met return distinct refusals',
    (tester) async {
      final now = DateTime.now();
      await harness.services.saveCommitment(
        NexCommitment(
          id: 'paused-1',
          title: 'Vitamins',
          cadence: NexCadence.days,
          every: 1,
          dueAt: now.add(const Duration(hours: 1)),
          paused: true,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await harness.services.saveCommitment(
        NexCommitment(
          id: 'early-1',
          title: 'Rent',
          cadence: NexCadence.months,
          every: 1,
          dueAt: now.add(const Duration(days: 20)),
          createdAt: now,
          updatedAt: now,
        ),
      );
      var step = 0;
      await openSheet(
        tester,
        client: MockClient((_) async {
          step++;
          return step == 1
              ? _reply(
                  '```nex\n{"action":"commitment_met","name":"Vitamins"}\n```',
                )
              : _reply(
                  '```nex\n{"action":"commitment_met","name":"Rent"}\n```',
                );
        }),
      );
      await ask(tester, 'done vitamins');
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(find.textContaining('paused'), findsOneWidget);

      await ask(tester, 'done rent');
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(find.textContaining('starting'), findsOneWidget);
    },
  );

  testWidgets(
    'setting change supports Undo and per-line dismiss removes line',
    (tester) async {
      var step = 0;
      await openSheet(
        tester,
        client: MockClient((_) async {
          step++;
          return step == 1
              ? _reply(
                  '```nex\n{"action":"setting","key":"timeline_grid","value":"on"}\n```'
                  '\n```nex\n{"action":"setting","key":"card_density","value":"compact"}\n```',
                )
              : _reply(
                  '```nex\n{"action":"setting","key":"notes_only","value":"off"}\n```',
                );
        }),
      );
      await ask(tester, 'grid and compact');
      expect(find.byTooltip('Remove this action'), findsNWidgets(2));
      await tester.tap(find.byTooltip('Remove this action').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(harness.preferences.timelineGrid, isTrue);
      expect(harness.preferences.cardDensity, isNot(NexCardDensity.compact));

      await tester.tap(find.widgetWithText(TextButton, 'Undo'));
      await tester.pumpAndSettle();
      expect(harness.preferences.timelineGrid, isFalse);
    },
  );

  testWidgets('live context-count change to 0 clears volunteered notes', (
    tester,
  ) async {
    await harness.services.captureText('alpha recent secret note');
    final requests = <String>[];
    await openSheet(
      tester,
      client: MockClient((request) async {
        requests.add(request.body);
        return _reply('Hello.');
      }),
    );
    await harness.preferences.setAiNotesContextCount(0);
    await tester.pumpAndSettle();
    await ask(tester, 'hi');
    expect(requests.single, isNot(contains('alpha recent secret note')));
  });

  testWidgets('AssistantScreen exposes Memory shortcut opening MemoryScreen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AssistantScreen(preferences: harness.preferences),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);
    await tester.tap(find.text('Memory'));
    await tester.pumpAndSettle();
    expect(find.byType(MemoryScreen), findsOneWidget);
  });

  testWidgets('save reply as note, new conversation, and history search', (
    tester,
  ) async {
    for (var i = 0; i < 4; i++) {
      await harness.preferences.chatHistory.save('old-$i', [
        ChatMessage(role: ChatRole.user, content: 'topic $i'),
        const ChatMessage(role: ChatRole.assistant, content: 'answer'),
      ]);
    }
    await openSheet(
      tester,
      client: MockClient((_) async => _reply('Saved reply body')),
    );
    await ask(tester, 'write a note');
    await tester.tap(find.byTooltip('Save as note'));
    await tester.pumpAndSettle();
    expect(
      (await harness.services.timeline(limit: 10)).map((n) => n.content),
      contains('Saved reply body'),
    );

    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Saved reply body'), findsNothing);

    await tester.tap(find.byTooltip('Conversations'));
    await tester.pumpAndSettle();
    expect(find.text('topic 3'), findsOneWidget);
    final search = find.descendant(
      of: find.byType(ChatHistorySheet),
      matching: nexInputs(),
    );
    await enterNexText(tester, search, 'topic 1');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('history-thread-old-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('history-thread-old-3')), findsNothing);
  });
}
