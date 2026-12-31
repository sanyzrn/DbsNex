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
}
