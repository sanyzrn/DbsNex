import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_ai/cloud.dart';

void main() {
  Future<({CloudAIAdapter adapter, String system})> send(
    http.Response response, {
    NexBriefStyle style = NexBriefStyle.assistant,
    NexBriefLength length = NexBriefLength.medium,
  }) async {
    late String system;
    final adapter = CloudAIAdapter(
      config: const AiProviderConfig(
        provider: AiProvider.openai,
        apiKey: 'test',
      ),
      client: MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        system = ((body['messages'] as List).first as Map)['content'] as String;
        return response;
      }),
    );
    addTearDown(adapter.close);
    await adapter.digest(
      'today | text | a quiet note',
      style: style,
      length: length,
      lines: length.lines,
      words: length.words,
    );
    return (adapter: adapter, system: system);
  }

  test('saidNothing is true only on clean empty stop responses', () async {
    final clean = await send(
      http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': ''},
              'finish_reason': 'stop',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
      style: NexBriefStyle.blended,
    );
    expect(clean.adapter.saidNothing, isTrue);

    final httpError = await send(
      http.Response('{"error":"no"}', 500),
      style: NexBriefStyle.blended,
    );
    expect(httpError.adapter.saidNothing, isFalse);

    final truncated = await send(
      http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': ''},
              'finish_reason': 'length',
            },
          ],
        }),
        200,
      ),
      style: NexBriefStyle.blended,
    );
    expect(truncated.adapter.saidNothing, isFalse);

    final filtered = await send(
      http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': ''},
              'finish_reason': 'content_filter',
            },
          ],
        }),
        200,
      ),
      style: NexBriefStyle.blended,
    );
    expect(filtered.adapter.saidNothing, isFalse);
  });

  test(
    'short, medium, and long prompts differ in depth and token footprint',
    () async {
      final ok = http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': '📝 Done'},
              'finish_reason': 'stop',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
      final shortRes = await send(ok, length: NexBriefLength.short);
      final medRes = await send(ok, length: NexBriefLength.medium);
      final longRes = await send(ok, length: NexBriefLength.long);

      expect(shortRes.system, contains('Short triage mode'));
      expect(medRes.system, contains('Balanced overview mode'));
      expect(longRes.system, contains('Comprehensive briefing mode'));
      expect(shortRes.system.length, lessThan(medRes.system.length));
      expect(medRes.system.length, lessThan(longRes.system.length));
      expect(shortRes.system, contains('repeats daily'));
      expect(shortRes.system, contains('reminder answered today'));
      expect(shortRes.system, contains('+N files'));
      expect(shortRes.system, contains('repeats, answered, files'));
    },
  );

  test('saidNothing is false for malformed 200, provider errors, blocked, incomplete, and unclosed reasoning', () async {
    Future<({CloudAIAdapter adapter, String? reply})> ask(
      AiProvider provider,
      http.Response response,
    ) async {
      final adapter = CloudAIAdapter(
        config: AiProviderConfig(provider: provider, apiKey: 'test'),
        client: MockClient((_) async => response),
      );
      addTearDown(adapter.close);
      final reply = await adapter.digest(
        'today | text | a quiet note',
        style: NexBriefStyle.blended,
        length: NexBriefLength.medium,
        lines: 4,
        words: 16,
      );
      return (adapter: adapter, reply: reply);
    }

    final malformedCases = <(AiProvider, String)>[
      (AiProvider.openai, 'not json at all'),
      (AiProvider.openai, '<html>502 Bad Gateway</html>'),
      (
        AiProvider.openai,
        jsonEncode({
          'error': {'message': 'overloaded'},
        }),
      ),
      (AiProvider.openai, jsonEncode({'choices': <Object>[]})),
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {'content': null},
              'finish_reason': 'stop',
            },
          ],
        }),
      ),
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {'content': '', 'refusal': 'cannot comply'},
              'finish_reason': 'stop',
            },
          ],
        }),
      ),
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {
                'content': '',
                'tool_calls': [
                  {'id': 'call_1'},
                ],
              },
              'finish_reason': 'tool_calls',
            },
          ],
        }),
      ),
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'partial line'},
              'finish_reason': 'length',
            },
          ],
        }),
      ),
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {'content': '<think>unfinished reasoning'},
              'finish_reason': 'stop',
            },
          ],
        }),
      ),
      (
        AiProvider.anthropic,
        jsonEncode({
          'stop_reason': 'pause_turn',
          'content': [
            {'type': 'text', 'text': ''},
          ],
        }),
      ),
      (
        AiProvider.anthropic,
        jsonEncode({
          'stop_reason': 'tool_use',
          'content': [
            {'type': 'tool_use', 'name': 'lookup'},
          ],
        }),
      ),
      (
        AiProvider.anthropic,
        jsonEncode({
          'stop_reason': 'max_tokens',
          'content': [
            {'type': 'text', 'text': 'cut off'},
          ],
        }),
      ),
      (
        AiProvider.gemini,
        jsonEncode({
          'promptFeedback': {'blockReason': 'SAFETY'},
        }),
      ),
      (
        AiProvider.gemini,
        jsonEncode({
          'candidates': [
            {
              'finishReason': 'OTHER',
              'content': {
                'parts': [
                  {'text': ''},
                ],
              },
            },
          ],
        }),
      ),
      (
        AiProvider.gemini,
        jsonEncode({
          'candidates': [
            {
              'finishReason': 'SAFETY',
              'content': {
                'parts': [
                  {'text': ''},
                ],
              },
            },
          ],
        }),
      ),
      (
        AiProvider.gemini,
        jsonEncode({
          'candidates': [
            {
              'finishReason': 'MAX_TOKENS',
              'content': {
                'parts': [
                  {'text': 'cut'},
                ],
              },
            },
          ],
        }),
      ),
    ];

    for (final (provider, body) in malformedCases) {
      final res = await ask(provider, http.Response(body, 200));
      expect(res.reply, isNull, reason: '$provider body=$body');
      expect(res.adapter.saidNothing, isFalse, reason: '$provider body=$body');
    }

    // Clean empty completions across all 3 wire formats still count as silence.
    final validSilences = <(AiProvider, String)>[
      (
        AiProvider.openai,
        jsonEncode({
          'choices': [
            {
              'message': {'content': '<think>nothing to add</think>'},
              'finish_reason': 'stop',
            },
          ],
        }),
      ),
      (
        AiProvider.anthropic,
        jsonEncode({
          'stop_reason': 'end_turn',
          'content': [
            {'type': 'text', 'text': ''},
          ],
        }),
      ),
      (
        AiProvider.gemini,
        jsonEncode({
          'candidates': [
            {
              'finishReason': 'STOP',
              'content': {
                'parts': [
                  {'text': ''},
                ],
              },
            },
          ],
        }),
      ),
    ];
    for (final (provider, body) in validSilences) {
      final res = await ask(provider, http.Response(body, 200));
      expect(res.reply, isNull, reason: '$provider body=$body');
      expect(res.adapter.saidNothing, isTrue, reason: '$provider body=$body');
    }
  });
}
