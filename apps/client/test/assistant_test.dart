import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/super_editor.dart';
import 'package:path/path.dart' as p;

import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/l10n/app_localizations.dart';

import 'support/in_process_db.dart';

import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/chat_history.dart';
import 'package:nex_core/nex_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/text_input.dart';

part 'assistant_actions_cases.dart';
part 'assistant_context_cases.dart';
part 'assistant_composer_cases.dart';

// The provider receives optional context before the original question.
// A standalone lookup findings turn must never be mistaken for a question.
String _wireQuestion(String content) =>
    content.replaceFirst(RegExp(r'^<<<NOTES\n[\s\S]*?\nNOTES>>>\n\n'), '');

void main() {
  _assistantActions();
  _assistantContext();
  group('an action the model asks for is never applied on arrival', () {
    late Directory tmp;
    late NexServices services;
    late NexPreferences preferences;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('nex_assistant_');
      final dbPath = p.join(tmp.path, 'nex.sqlite');
      final mediaDir = p.join(tmp.path, 'media');
      final backupDir = p.join(tmp.path, 'backups');
      Directory(mediaDir).createSync(recursive: true);
      Directory(backupDir).createSync(recursive: true);
      services = NexServices.forTest(
        worker: InProcessDb(dbPath: dbPath, deviceId: 'test'),
        deviceId: 'test',
        preferences: await NexPreferences.load(),
        backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
        dbPath: dbPath,
        mediaDir: mediaDir,
        backupDir: backupDir,
      );
      preferences = await NexPreferences.load();
      await preferences.setAiEnabled(true);
      await preferences.setAiProvider(
        const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
      );
    });

    tearDown(() async {
      await services.dispose();
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    });

    /// A provider that answers every question with the same reply.
    http.Client replying(String content) => MockClient(
      (_) async => http.Response.bytes(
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
      ),
    );

    Future<void> openSheet(
      WidgetTester tester, {
      required http.Client client,
      Note? focus,
      Locale locale = const Locale('en'),
      bool reduceMotion = false,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => AiChatSheet.show(
                    context,
                    preferences: preferences,
                    services: services,
                    history: preferences.chatHistory,
                    client: client,
                    focus: focus,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    List<TextDirection?> composerDirections(WidgetTester tester) => tester
        .widgetList<TextComponent>(
          find.descendant(
            of: find.byType(AiChatSheet),
            matching: find.bySubtype<TextComponent>(),
          ),
        )
        .map((paragraph) => paragraph.textDirection)
        .toList();

    _assistantComposer(openSheet, replying);
    testWidgets('on the phone, a period question has Cycle read for it first', (
      tester,
    ) async {
      // The on-device model was asked this and answered "209 days" without
      // ever asking for the summary. Now the app reads it before asking, and
      // the model is asked once, with the summary in front of it.
      await preferences.setAiProvider(const AiProviderConfig());
      final model = _RecordingModel('حدود ۱۱ روز دیگه.');
      ChatAdapterBinding.bind(model);
      addTearDown(ChatAdapterBinding.reset);
      await openSheet(tester, client: replying('unused'));

      final field = find.descendant(
        of: find.byType(AiChatSheet),
        matching: nexInputs(),
      );
      await enterNexText(tester, field, 'چند روز به پریودی من مونده؟');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      expect(model.asked, hasLength(1));
      final last = model.asked.single.last;
      expect(last.role, ChatRole.user);
      expect(last.content, startsWith('<<<NOTES\nCycle'));
      expect(last.content, endsWith('\nNOTES>>>'));
      expect(find.text('Read your Cycle summary'), findsOneWidget);
      expect(find.text('حدود ۱۱ روز دیگه.'), findsOneWidget);
    });

    test(
      'a summary the phone read is not sent to a cloud provider (AI-09)',
      () {
        final turns = [
          const ChatMessage(role: ChatRole.user, content: 'when is my period?'),
          const ChatMessage(
            role: ChatRole.user,
            content:
                '<<<NOTES\nCycle (normal): day 12$nexReadOnPhoneMark\nNOTES>>>',
          ),
          const ChatMessage(role: ChatRole.assistant, content: 'In 16 days.'),
          // One a provider asked for itself, under the same permission.
          const ChatMessage(
            role: ChatRole.user,
            content: '<<<NOTES\nCycle (normal): day 12\nNOTES>>>',
          ),
        ];
        final sent = withoutPhoneReads(turns);
        expect(sent, hasLength(3));
        expect(
          sent.any((t) => t.content.contains(nexReadOnPhoneMark)),
          isFalse,
        );
        expect(sent.last.content, startsWith('<<<NOTES\nCycle'));
      },
    );

    testWidgets('with a provider, Cycle is read only when the model asks', (
      tester,
    ) async {
      final bodies = <String>[];
      await openSheet(
        tester,
        client: MockClient((request) async {
          bodies.add(request.body);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'I cannot tell from your notes.'},
                  },
                ],
              }),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }),
      );
      final field = find.descendant(
        of: find.byType(AiChatSheet),
        matching: nexInputs(),
      );
      await enterNexText(tester, field, 'when is my period?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      expect(bodies, hasLength(1));
      expect(bodies.single, isNot(contains('<<<NOTES\\nCycle')));
      expect(find.text('Read your Cycle summary'), findsNothing);
    });

    testWidgets('the composer lays out each paragraph in its own direction', (
      tester,
    ) async {
      await openSheet(
        tester,
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      final field = find.descendant(
        of: find.byType(AiChatSheet),
        matching: nexInputs(),
      );
      await enterNexText(
        tester,
        field,
        'به نظرت واسه ویندوز lmstudio بهتره؟\nis lmstudio better than ollama?',
      );
      await tester.pump();
      expect(composerDirections(tester), [
        TextDirection.rtl,
        TextDirection.ltr,
      ]);
    });

    testWidgets('the assistant\'s answer is rendered, the question is not', (
      tester,
    ) async {
      await openSheet(
        tester,
        client: replying('Here you go:\n\n- **first** thing\n- second thing'),
      );
      // The user's own turn is Markdown-shaped on purpose: they typed those
      // asterisks and the app has no business eating them.
      await enterNexText(tester, nexInputs().last, 'give me a **list**');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      // The reply is rendered — the bold marks are gone and the word is not.
      expect(find.byType(NexMarkdown), findsOneWidget);
      expect(find.textContaining('**first**'), findsNothing);
      expect(find.textContaining('first'), findsWidgets);
      // The question is still exactly what was typed.
      expect(find.text('give me a **list**'), findsOneWidget);
    });

    testWidgets('a plain answer stays plain', (tester) async {
      await openSheet(tester, client: replying('No, ollama is simpler.'));
      await enterNexText(tester, nexInputs().last, 'lmstudio?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      // Nothing to gain by parsing prose, and something to lose: a stray
      // asterisk or underscore in an ordinary sentence would be eaten.
      expect(find.byType(NexMarkdown), findsNothing);
      expect(find.text('No, ollama is simpler.'), findsOneWidget);
    });

    testWidgets('a chat about one note says which note', (tester) async {
      final now = DateTime.now().toUtc();
      await openSheet(
        tester,
        client: MockClient((_) async => http.Response('{}', 200)),
        focus: Note(
          id: 'n-focus',
          type: NoteType.text,
          content: 'the whiteboard photo from the standup',
          createdAt: now,
          updatedAt: now,
          deviceId: 'test',
          rev: 1,
          syncState: SyncState.pending,
        ),
      );

      // Opened from a note, the sheet answers only from that note and can act
      // on it. Without this line the same blank chat appeared whether it came
      // from the capture button or from one note's own action row.
      expect(find.textContaining('the whiteboard photo'), findsOneWidget);
    });

    testWidgets('an answer names the notes it used, as chips that open them', (
      tester,
    ) async {
      final note = (await services.captureText('the boiler code is 4471'))!;
      await openSheet(
        tester,
        client: replying('The code is 4471.\nSources: [${note.id}]'),
      );
      await enterNexText(tester, nexInputs().last, 'boiler code?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      // The marker line is for the app: the reader sees the answer and the
      // note, never the id.
      expect(find.text('The code is 4471.'), findsOneWidget);
      expect(find.textContaining(note.id), findsNothing);
      final chip = find.widgetWithText(ActionChip, 'the boiler code is 4471');
      expect(chip, findsOneWidget);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
      final assistantDepth = find.ancestor(
        of: find.byType(AiChatSheet),
        matching: find.byKey(const ValueKey('note-depth-source')),
      );
      expect(tester.widget<Transform>(assistantDepth).transform.entry(0, 0), 1);
    });

    testWidgets('the notes matching a question reach the model (W2.4)', (
      tester,
    ) async {
      // Nothing volunteered: the only way the model can know about this note
      // is the search the question itself runs.
      await preferences.setAiNotesContextCount(0);
      final note = (await services.captureText('the boiler code is 4471'))!;
      await services.captureText('buy milk');
      final bodies = <String>[];
      await openSheet(
        tester,
        client: MockClient((request) async {
          bodies.add(request.body);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'It is 4471.'},
                  },
                ],
              }),
            ),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }),
      );
      await enterNexText(tester, nexInputs().last, 'boiler code');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      expect(bodies, isNotEmpty);
      expect(bodies.last, contains(note.id));
      expect(bodies.last, isNot(contains('buy milk')));
    });

    testWidgets('an invented id makes no chip', (tester) async {
      await openSheet(
        tester,
        client: replying(
          'Nothing about that.\nSources: [01890000-0000-7000-8000-000000000000]',
        ),
      );
      await enterNexText(tester, nexInputs().last, 'anything?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
      expect(find.text('Nothing about that.'), findsOneWidget);
      expect(find.byType(ActionChip), findsNothing);
    });

    testWidgets('an answer from general knowledge says so', (tester) async {
      await preferences.setAiNotesOnly(false);
      await openSheet(
        tester,
        client: replying('[general] Paris is the capital of France.'),
      );
      await enterNexText(tester, nexInputs().last, 'capital?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
      expect(find.text('Paris is the capital of France.'), findsOneWidget);
      expect(
        find.text('From general knowledge, not your notes'),
        findsOneWidget,
      );
    });

    testWidgets('a chat about nothing says nothing', (tester) async {
      await openSheet(
        tester,
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      expect(find.textContaining('About:'), findsNothing);
    });

    testWidgets('a delete waits for the button, then does it', (tester) async {
      final note = (await services.captureText('the cooler is broken'))!;
      await tester.pumpAndSettle();

      await openSheet(
        tester,
        client: replying('```nex\n{"action":"delete","id":"${note.id}"}\n```'),
      );
      await enterNexText(tester, nexInputs().last, 'delete the cooler note');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      // The reply asked for a delete. Nothing has happened yet.
      expect(await services.getById(note.id), isNotNull);
      // And the raw JSON is not what the user is looking at.
      expect(find.textContaining('"action"'), findsNothing);

      final confirm = find.widgetWithText(FilledButton, 'Do it');
      expect(confirm, findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(await services.getById(note.id), isNull);
    });

    Future<void> ask(WidgetTester tester, String text) async {
      await enterNexText(tester, nexInputs().last, text);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
    }

    testWidgets('a delete names the note it deletes (SEC-02)', (tester) async {
      final note = (await services.captureText('the cooler is broken'))!;
      await tester.pumpAndSettle();
      await openSheet(
        tester,
        client: replying('```nex\n{"action":"delete","id":"${note.id}"}\n```'),
      );
      await ask(tester, 'delete the cooler note');

      expect(find.textContaining('“the cooler is broken”'), findsOneWidget);
    });

    testWidgets('"untick" unticks, under a card that says so (AI-02)', (
      tester,
    ) async {
      final list = (await services.captureChecklist(const [
        ChecklistItem(text: 'milk', done: true),
        ChecklistItem(text: 'eggs', done: false),
      ]))!;
      await tester.pumpAndSettle();
      await openSheet(
        tester,
        client: replying(
          '```nex\n{"action":"check","id":"${list.id}","index":0,'
          '"done":false}\n```',
        ),
      );
      await ask(tester, 'untick the milk');
      expect(find.text('Untick this item?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(
        parseChecklist((await services.getById(list.id))!.content).first.done,
        isFalse,
      );

      // Asked again, it stays unticked rather than flipping back.
      await ask(tester, 'untick the milk');
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(
        parseChecklist((await services.getById(list.id))!.content).first.done,
        isFalse,
      );
    });

    testWidgets('a reminder already in the past is not set, and says so '
        '(AI-03)', (tester) async {
      final note = (await services.captureText('take the pills'))!;
      await tester.pumpAndSettle();
      final gone = DateTime.now().subtract(const Duration(days: 1));
      final at =
          '${gone.year}-${gone.month.toString().padLeft(2, '0')}-'
          '${gone.day.toString().padLeft(2, '0')}T09:00';
      await openSheet(
        tester,
        client: replying(
          '```nex\n{"action":"remind","id":"${note.id}","at":"$at"}\n```',
        ),
      );
      await ask(tester, 'remind me about the pills');
      expect(find.textContaining('this time has passed'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();

      expect((await services.getById(note.id))!.dueAt, isNull);
      expect(
        find.textContaining('That time has already passed'),
        findsOneWidget,
      );
    });

    testWidgets('a search the question did not ask for waits for the button '
        '(AI-05)', (tester) async {
      await services.captureText('bank pin is in the drawer');
      await tester.pumpAndSettle();
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final content = calls == 1
            ? '```nex\n{"action":"search","query":"bank"}\n```'
            : 'Done looking.';
        return http.Response.bytes(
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
      });
      await openSheet(tester, client: client);
      await ask(tester, 'what did I write about the cooler?');

      // Nothing was searched or sent on the model's say-so.
      expect(calls, 1);
      expect(find.text('Search your notes for this?'), findsOneWidget);
      expect(find.textContaining('“bank”'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();
      expect(calls, 2);
    });

    testWidgets('a tag the question did not name waits for the button too '
        '(AI-08)', (tester) async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final content = calls == 1
            ? '```nex\n{"action":"search","tag":"bank"}\n```'
            : 'Done looking.';
        return http.Response.bytes(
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
      });
      await openSheet(tester, client: client);
      await ask(tester, 'what did I write about the cooler?');

      // A tag sends every note in it; a note cannot point the model at one.
      expect(calls, 1);
      expect(find.text('Search your notes for this?'), findsOneWidget);
    });

    for (final kind in ['deleted', 'commitments']) {
      for (final explicit in [false, true]) {
        testWidgets('$kind lookup waits for consent, explicit=$explicit', (
          tester,
        ) async {
          const secret = 'PRIVATE_LOOKUP_SENTINEL';
          if (kind == 'deleted') {
            final note = (await services.captureText(secret))!;
            await services.deleteNote(note.id);
          } else {
            final now = DateTime.now().toUtc();
            await services.worker.saveCommitment(
              NexCommitment(
                id: 'private-recurring',
                title: secret,
                cadence: NexCadence.days,
                every: 1,
                dueAt: now.add(const Duration(days: 1)),
                createdAt: now,
                updatedAt: now,
              ),
            );
          }
          await tester.pumpAndSettle();
          final requests = <String>[];
          final client = MockClient((request) async {
            requests.add(request.body);
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'choices': [
                    {
                      'message': {
                        'content': requests.length == 1
                            ? '```nex\n{"action":"$kind"}\n```'
                            : 'Finished the approved lookup.',
                      },
                    },
                  ],
                }),
              ),
              200,
              headers: const {'content-type': 'application/json'},
            );
          });
          addTearDown(client.close);
          await openSheet(tester, client: client);
          await ask(
            tester,
            explicit ? 'Show my $kind' : 'What did I write about the cooler?',
          );
          expect(requests, hasLength(1));
          expect(requests.single, isNot(contains(secret)));
          expect(
            find.text(
              kind == 'deleted'
                  ? 'Read up to 30 recently deleted notes for this answer?'
                  : 'Read your recurring items for this answer?',
            ),
            findsOneWidget,
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
          await tester.pumpAndSettle();
          expect(requests, hasLength(2));
          expect(requests.last, contains(secret));
        });
      }
    }

    testWidgets('a note and its reminder, in one request', (tester) async {
      final when = DateTime.now().add(const Duration(days: 2));
      final at =
          '${when.year}-${when.month.toString().padLeft(2, '0')}-'
          '${when.day.toString().padLeft(2, '0')}T09:00';
      await openSheet(
        tester,
        client: replying(
          '```nex\n{"action":"create","text":"See the doctor","at":"$at"}\n```',
        ),
      );
      await enterNexText(
        tester,
        nexInputs().last,
        'remind me to see the doctor at nine',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();

      final notes = await services.timeline(limit: 10);
      final made = notes.singleWhere((n) => n.content == 'See the doctor');
      expect(
        made.dueAt?.toLocal(),
        DateTime(when.year, when.month, when.day, 9),
      );
    });

    testWidgets('a note that is not there is not reported as deleted', (
      tester,
    ) async {
      // The reported failure: the model names an id that no longer exists —
      // stale context, or one it invented — and the delete runs as an UPDATE
      // that matches no rows. Matching nothing is a successful statement, so
      // nothing threw and the assistant said "Done." over a library that had
      // not moved.
      final note = (await services.captureText('still here'))!;
      await tester.pumpAndSettle();

      await openSheet(
        tester,
        client: replying(
          '```nex\n{"action":"delete","id":"a-note-that-never-existed"}\n```',
        ),
      );
      await enterNexText(tester, nexInputs().last, 'delete that one');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Do it'));
      await tester.pumpAndSettle();

      expect(find.text("That didn't work."), findsOneWidget);
      expect(find.text('Done.'), findsNothing);
      // And the real note is untouched — the check happens before anything
      // runs, so a bad id in the set cannot take a good one down with it.
      expect(await services.getById(note.id), isNotNull);
    });

    testWidgets('cancelling leaves the note alone', (tester) async {
      final note = (await services.captureText('keep me'))!;
      await tester.pumpAndSettle();

      await openSheet(
        tester,
        client: replying('```nex\n{"action":"delete","id":"${note.id}"}\n```'),
      );
      await enterNexText(tester, nexInputs().last, 'delete it');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Do it'), findsNothing);
      expect(await services.getById(note.id), isNotNull);
    });

    testWidgets('an ordinary answer offers no button at all', (tester) async {
      await services.captureText('a note');
      await tester.pumpAndSettle();

      await openSheet(tester, client: replying('You wrote about the cooler.'));
      await enterNexText(tester, nexInputs().last, 'what did I write?');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      await tester.pumpAndSettle();

      expect(find.text('You wrote about the cooler.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Do it'), findsNothing);
    });
  });

  _assistantLookups();
}
