part of 'assistant_test.dart';

void _assistantComposer(
  Future<void> Function(
    WidgetTester, {
    required http.Client client,
    Locale locale,
    bool reduceMotion,
  })
  openSheet,
  http.Client Function(String) replying,
) {
  testWidgets('Enter makes a new line; only the button sends', (tester) async {
    await openSheet(tester, client: replying('sure'));
    final field = tester.widget<NexParagraphEditor>(
      find.descendant(of: find.byType(AiChatSheet), matching: nexInputs()),
    );
    // A prompt is prose: the on-screen action key breaks the line, and
    // the send button beside the field is the only thing that sends.
    expect(field.textInputAction, TextInputAction.newline);
    expect(field.onSubmitted, isNull);
  });

  for (final language in ['en', 'fa']) {
    for (final reduceMotion in [false, true]) {
      testWidgets(
        'thinking status follows a pending reply, $language reduced=$reduceMotion',
        (tester) async {
          final response = Completer<http.Response>();
          await openSheet(
            tester,
            client: MockClient((_) => response.future),
            locale: Locale(language),
            reduceMotion: reduceMotion,
          );
          await enterNexText(tester, nexInputs(), 'hello');
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('send')));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final pending = find.byKey(const ValueKey('assistant-thinking'));
          expect(pending, findsOneWidget);
          final label = lookupAppLocalizations(Locale(language)).chatThinking;
          expect(find.text(label), findsOneWidget);
          expect(
            tester.widget<Semantics>(pending).properties.liveRegion,
            isTrue,
          );
          final dots = find.descendant(
            of: pending,
            matching: find.byType(Opacity),
          );
          final before = tester
              .widgetList<Opacity>(dots)
              .map((dot) => dot.opacity)
              .toList();
          await tester.pump(const Duration(milliseconds: 250));
          final after = tester
              .widgetList<Opacity>(dots)
              .map((dot) => dot.opacity)
              .toList();
          expect(after, reduceMotion ? equals(before) : isNot(equals(before)));
          response.complete(
            http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': 'Here is your answer'},
                  },
                ],
              }),
              200,
            ),
          );
          await tester.pumpAndSettle();
          expect(pending, findsNothing);
          expect(find.text('Here is your answer'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'pending question is saved; Stop ignores a late answer and permits Retry',
    (tester) async {
      final pending = Completer<http.Response>();
      var calls = 0;
      await openSheet(
        tester,
        client: MockClient((_) async {
          if (++calls == 1) return pending.future;
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'Retried answer'},
                },
              ],
            }),
            200,
          );
        }),
      );
      final field = find.descendant(
        of: find.byType(AiChatSheet),
        matching: nexInputs(),
      );
      await enterNexText(tester, field, 'Keep this pending question');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('send')));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(calls, 1);
      expect(
        ChatHistory(await SharedPreferences.getInstance())
            .threads
            .single
            .messages
            .single
            .content,
        'Keep this pending question',
      );
      await tester.tap(find.byKey(const ValueKey('stop-chat')));
      await tester.pumpAndSettle();
      pending.complete(
        http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Late answer'},
              },
            ],
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Late answer'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Retried answer'), findsOneWidget);
      expect(calls, 2);
    },
  );
  testWidgets(
    'lookup retry sends the original question, not the injected notes block',
    (tester) async {
      final sent = <Map<String, dynamic>>[];
      await openSheet(
        tester,
        client: MockClient((request) async {
          sent.add(jsonDecode(request.body) as Map<String, dynamic>);
          if (sent.length == 2) return http.Response('{}', 503);
          final content = sent.length == 1
              ? '```nex\n{"action":"cycle"}\n```'
              : 'Recovered lookup answer';
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': content},
                },
              ],
            }),
            200,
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
      expect(sent.length, 2);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(sent.length, 3);
      expect(
        _wireQuestion(
          (sent.last['messages'] as List).last['content'] as String,
        ),
        'when is my period?',
      );
      expect(find.text('Recovered lookup answer'), findsOneWidget);
    },
  );
  testWidgets('retry keeps the question once and preserves a new draft', (
    tester,
  ) async {
    final sent = <String>[];
    await openSheet(
      tester,
      client: MockClient((request) async {
        sent.add(request.body);
        return sent.length == 1
            ? http.Response('{}', 503)
            : http.Response(
                jsonEncode({
                  'choices': [
                    {
                      'message': {'content': 'Recovered answer'},
                    },
                  ],
                }),
                200,
              );
      }),
    );
    final field = find.descendant(
      of: find.byType(AiChatSheet),
      matching: nexInputs(),
    );
    await enterNexText(tester, field, 'original question');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send')));
    await tester.pumpAndSettle();
    expect(find.text('Recovered answer'), findsNothing);
    await enterNexText(tester, field, 'new draft');
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    final messages = (jsonDecode(sent.last) as Map)['messages'] as List;
    expect(
      messages.where(
        (m) =>
            m['role'] == 'user' &&
            _wireQuestion(m['content'] as String) == 'original question',
      ),
      hasLength(1),
    );
    expect(nexInputController(tester, field).text, 'new draft');
    expect(find.text('Recovered answer'), findsOneWidget);
  });

  testWidgets('what the app looked up shows as a quiet line, not a message', (
    tester,
  ) async {
    var asked = 0;
    await openSheet(
      tester,
      client: MockClient((request) async {
        asked++;
        final content = asked == 1
            ? '```nex\n{"action": "cycle"}\n```'
            : 'Your period is likely in a week.';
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
    expect(asked, 2);
    expect(find.text('Your period is likely in a week.'), findsOneWidget);
    expect(find.text('Read your Cycle summary'), findsOneWidget);
    // The data the model was handed is not shown as if the person sent it.
    expect(find.textContaining('Cycle: not shared'), findsNothing);
  });
}
