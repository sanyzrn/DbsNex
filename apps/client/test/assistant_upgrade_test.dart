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
import 'package:nex_data/nex_data.dart'
    show FolderAction, FolderChange, HomeFolder;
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

  testWidgets('Issue 1: chained batch actions operate on fresh live state', (
    tester,
  ) async {
    final note = (await harness.services.captureText('initial'))!;
    final link = (await harness.services.captureLink('https://example.org'))!;
    await harness.services.setCaption(link.id, 'cap0');
    final archived = (await harness.services.captureText('was archived'))!;
    await harness.services.setAside(archived.id);
    var step = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        step++;
        return switch (step) {
          1 => _reply(
            '```nex\n{"action":"edit","id":"${note.id}","text":"v1"}\n```'
            '\n```nex\n{"action":"append","id":"${note.id}","text":"v2"}\n```'
            '\n```nex\n{"action":"append","id":"${note.id}","text":"v3"}\n```',
          ),
          2 => _reply(
            '```nex\n{"action":"edit","id":"${link.id}","text":"cap1"}\n```'
            '\n```nex\n{"action":"caption","id":"${link.id}","text":"cap2"}\n```',
          ),
          3 => _reply(
            '```nex\n{"action":"unarchive","id":"${archived.id}"}\n```'
            '\n```nex\n{"action":"edit","id":"${archived.id}","text":"edited"}\n```',
          ),
          4 => _reply(
            '```nex\n{"action":"archive","id":"${note.id}"}\n```'
            '\n```nex\n{"action":"edit","id":"${note.id}","text":"nope"}\n```',
          ),
          _ => _reply(
            '```nex\n{"action":"title","id":"${note.id}","text":"FreshTitle"}\n```'
            '\n```nex\n{"action":"tag","id":"${note.id}","add":["fresh"]}\n```'
            '\n```nex\n{"action":"to_checklist","id":"${note.id}"}\n```',
          ),
        };
      }),
    );

    await ask(tester, 'chain edits');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect((await harness.services.getById(note.id))!.content, 'v1\nv2\nv3');

    await ask(tester, 'chain captions');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect((await harness.services.getById(link.id))!.caption, 'cap2');

    await ask(tester, 'unarchive then edit');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final liveArchived = (await harness.services.getById(archived.id))!;
    expect(liveArchived.isSetAside(), isFalse);
    expect(liveArchived.content, 'edited');

    await ask(tester, 'archive then edit');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('read-only'), findsOneWidget);
    expect((await harness.services.getById(note.id))!.isSetAside(), isFalse);

    await ask(tester, 'title tag checklist');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final converted = (await harness.services.timeline(limit: 10))
        .where((n) => n.type == NoteType.checklist)
        .single;
    expect(converted.title, 'FreshTitle');
    expect(converted.tags.map((t) => t.name), contains('fresh'));
  });

  testWidgets('Issue 2: to_checklist and merge preserve attachments, '
      'reminders, and metadata, and reject incompatible types', (tester) async {
    final due1 = DateTime.now().add(const Duration(days: 3));
    final due2 = DateTime.now().add(const Duration(days: 5));
    final txt = (await harness.services.captureText('item one\nitem two'))!;
    await harness.services.setTitle(txt.id, 'Main');
    await harness.services.setNoteEmoji(txt.id, '🎯');
    final cover = NoteCardCover(
      background: '#112233',
      foreground: '#FFFFFF',
      text: 'Cover',
    );
    await harness.services.setNoteCardCover(txt.id, cover);
    await harness.services.addTag(noteId: txt.id, name: 'alpha');
    final thread = await harness.services.createThread('Project');
    await harness.services.addToThread(thread.id, txt.id);
    await harness.services.setDueAt(txt.id, due1, clears: true);
    await harness.services.pinNote(txt.id);
    final att = (await harness.services.attachStored(
      txt.id,
      mediaUri: '/tmp/voice.m4a',
      mediaHash: 'hash-voice-1',
      kind: AttachmentKind.voice,
      name: 'voice.m4a',
    ))!;
    await harness.services.setAttachmentCaption(att.id, 'memo cap');
    await harness.services.worker.attachmentSetOcr(att.id, 'ocr words');
    await harness.services.worker.attachmentSetTranscript(
      att.id,
      'transcript words',
    );

    final link = (await harness.services.captureLink('https://example.net'))!;
    final textA = (await harness.services.captureText('part A'))!;
    await harness.services.setDueAt(textA.id, due1);
    final textB = (await harness.services.captureText('part B'))!;
    await harness.services.setDueAt(textB.id, due2);
    final checkA = (await harness.services.captureChecklist(const [
      ChecklistItem(text: 'done one', done: true),
    ]))!;
    final checkB = (await harness.services.captureChecklist(const [
      ChecklistItem(text: 'open two', done: false),
    ]))!;
    final attB = (await harness.services.attachStored(
      textB.id,
      mediaUri: '/tmp/doc.pdf',
      mediaHash: 'hash-doc-2',
      kind: AttachmentKind.file,
      name: 'doc.pdf',
    ))!;
    await harness.services.setAttachmentCaption(attB.id, 'doc cap');

    var step = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        step++;
        return switch (step) {
          1 => _reply(
            '```nex\n{"action":"to_checklist","id":"${link.id}"}\n```',
          ),
          2 => _reply(
            '```nex\n{"action":"to_checklist","id":"${txt.id}"}\n```',
          ),
          3 => _reply(
            '```nex\n{"action":"merge","ids":["${textA.id}","${checkA.id}"]}\n```',
          ),
          4 => _reply(
            '```nex\n{"action":"merge","ids":["${textA.id}","${textB.id}"]}\n```',
          ),
          5 => _reply(
            '```nex\n{"action":"merge","ids":["${checkA.id}","${checkB.id}"]}\n```',
          ),
          _ => _reply(
            '```nex\n{"action":"merge","ids":["${textA.id}","${textB.id}"]}\n```',
          ),
        };
      }),
    );

    // Non-text to_checklist refused.
    await ask(tester, 'link to checklist');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only plain text notes'), findsOneWidget);
    expect(await harness.services.getById(link.id), isNotNull);

    // Text to_checklist preserves metadata + attachment transcript/OCR/caption.
    await ask(tester, 'txt to checklist');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final converted = (await harness.services.timeline(limit: 20))
        .where((n) => n.type == NoteType.checklist && n.title == 'Main')
        .single;
    expect(converted.emoji, '🎯');
    expect(converted.cardCover, cover);
    expect(converted.dueClears, isTrue);
    expect(converted.pinnedAt, isNotNull);
    final copied = (await harness.services.attachmentsFor(converted.id)).single;
    expect(copied.caption, 'memo cap');
    expect(copied.ocrText, 'ocr words');
    expect(copied.transcriptText, 'transcript words');

    // Undo restores original note.
    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();
    expect((await harness.services.getById(txt.id))?.title, 'Main');

    // Mixed text + checklist merge refused.
    await ask(tester, 'mix merge');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('without losing links or media'),
      findsOneWidget,
    );

    // Conflicting active reminders refused.
    await ask(tester, 'conflicting reminders merge');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('different active reminders'), findsOneWidget);

    // Merging two checklists keeps done states.
    await ask(tester, 'merge checklists');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final mergedCheck = (await harness.services.timeline(limit: 20))
        .where(
          (n) =>
              n.type == NoteType.checklist &&
              (n.content ?? '').contains('done one') &&
              (n.content ?? '').contains('open two'),
        )
        .single;
    final items = parseChecklist(mergedCheck.content);
    expect(items.first.done, isTrue);
    expect(items.last.done, isFalse);

    // Align reminder and merge text notes: preserves attachment & sole reminder.
    await harness.services.setDueAt(textB.id, null);
    await ask(tester, 'merge text notes');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    final mergedText = (await harness.services.timeline(limit: 20))
        .where(
          (n) =>
              n.type == NoteType.text &&
              (n.content ?? '').contains('part A') &&
              (n.content ?? '').contains('part B'),
        )
        .single;
    expect(mergedText.dueAt, isNotNull);
    final mergedAtts = await harness.services.attachmentsFor(mergedText.id);
    expect(mergedAtts.single.caption, 'doc cap');
  });

  testWidgets('Issue 3: sensitive confirmation gates until counts load and '
      'revalidates before execution', (tester) async {
    final n1 = (await harness.services.captureText('tagged 1'))!;
    final n2 = (await harness.services.captureText('tagged 2'))!;
    await harness.services.addTag(noteId: n1.id, name: 'ephemeral');
    await harness.services.worker.changeFolder(
      FolderChange(
        FolderAction.create,
        HomeFolder(newUuidV7(), 'TempFolder'),
        selection: {n1.id: null},
      ),
    );
    var step = 0;
    await openSheet(
      tester,
      client: MockClient((_) async {
        step++;
        return switch (step) {
          1 => _reply('```nex\n{"action":"delete_tag","tag":"ephemeral"}\n```'),
          2 => _reply(
            '```nex\n{"action":"delete_folder","folder":"TempFolder","delete_notes":true}\n```',
          ),
          3 => _reply(
            '```nex\n{"action":"tag","id":"${n2.id}","add":["drift"]}\n```'
            '\n```nex\n{"action":"delete_tag","tag":"drift"}\n```',
          ),
          _ => _reply(
            '```nex\n{"action":"delete_tag","tag":"nonexistent"}\n```',
          ),
        };
      }),
    );

    // Show delete_tag card and mutate tag count before tapping Do it.
    await ask(tester, 'delete ephemeral tag');
    expect(find.textContaining('from 1 note?'), findsOneWidget);
    await harness.services.addTag(noteId: n2.id, name: 'ephemeral');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Affected items changed'), findsOneWidget);
    expect(
      (await harness.services.listTags()).map((t) => t.name),
      contains('ephemeral'),
    );

    // Show delete_folder card and mutate folder membership before tapping Do it.
    await ask(tester, 'delete temp folder');
    expect(find.textContaining('TempFolder'), findsOneWidget);
    final idx = await harness.services.worker.folderIndex();
    await harness.services.worker.changeFolder(
      FolderChange(
        FolderAction.assign,
        idx.folders.single,
        selection: {n2.id: null},
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Affected items changed'), findsOneWidget);
    expect((await harness.services.worker.folderIndex()).folders, hasLength(1));

    // Mid-batch drift: step 1 changes tag count before step 2 deletes it.
    final n3 = (await harness.services.captureText('tagged 3'))!;
    await harness.services.addTag(noteId: n3.id, name: 'drift');
    await ask(tester, 'tag then delete drift');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 2 changes were made'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Undo'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();
    expect(
      (await harness.services.getById(n2.id))!.tags.map((t) => t.name),
      isNot(contains('drift')),
    );

    // Missing target keeps confirmation disabled (never falls back to 0 notes).
    await ask(tester, 'delete nonexistent tag');
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Do it'))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('no longer available'), findsOneWidget);
  });

  testWidgets('Issue 4: partial batch failure reports accurate count and keeps '
      'Undo for succeeded steps', (tester) async {
    for (var i = 0; i < 5; i++) {
      final p = (await harness.services.captureText('pin $i'))!;
      await harness.services.pinNote(p.id);
    }
    final target = (await harness.services.captureText('target note'))!;
    await openSheet(
      tester,
      client: MockClient(
        (_) async => _reply(
          '```nex\n{"action":"edit","id":"${target.id}","text":"changed body"}\n```'
          '\n```nex\n{"action":"pin","id":"${target.id}","pinned":true}\n```',
        ),
      ),
    );
    await ask(tester, 'edit and pin');
    await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 2 changes were made'), findsOneWidget);
    expect(find.textContaining('up to 5 notes'), findsOneWidget);
    expect(
      (await harness.services.getById(target.id))!.content,
      'changed body',
    );
    expect(find.widgetWithText(TextButton, 'Undo'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Undo'));
    await tester.pumpAndSettle();
    expect((await harness.services.getById(target.id))!.content, 'target note');
  });
}
