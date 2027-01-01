import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/brief_refresh.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NexPreferences prefs;
  late NexBriefRefresh refresh;
  late DateTime now;
  var calls = 0;
  Future<String?> answer() async {
    calls++;
    return 'new brief';
  }

  Future<NexBriefRefreshResult> ask({
    String source = 'new',
    bool force = false,
    Future<String?> Function()? request,
  }) => refresh.refresh(
    fingerprint: source,
    dateKey: NexPreferences.daySummaryDateKey(now),
    force: force,
    request: request ?? answer,
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await NexPreferences.load();
    now = DateTime(2026, 10, 18, 12);
    calls = 0;
    refresh = NexBriefRefresh(prefs, clock: () => now);
  });
  tearDown(() => prefs.dispose());

  test('launcher publication survives reload and suppresses a duplicate model call', () async {
    final store = await SharedPreferences.getInstance();
    await store.setBool('ai.enabled', true);
    await store.setInt('ai.daySummary.revision', 2);
    await store.setInt('ai.daySummary.at', now.millisecondsSinceEpoch);
    await store.setString(
      'ai.daySummary.date',
      NexPreferences.daySummaryDateKey(now),
    );
    await store.setString('ai.daySummary.text', 'launcher result');
    await store.setString('ai.daySummary.source', 'new');
    await prefs.reloadRecap();
    expect(prefs.widgetRecap.text, 'launcher result');
    expect((await ask()).text, 'launcher result');
    expect(calls, 0);
    await prefs.setBriefStyle(NexBriefStyle.report);
    expect(prefs.widgetRecap.text, isEmpty);
    await prefs.storeLocalReport(
      'local result',
      now.add(const Duration(hours: 1)),
      false,
    );
    expect(prefs.widgetRecap.text, 'local result');
    expect(prefs.lastRecap, 'launcher result');
    await store.setBool('home.day_summary', false);
    expect(prefs.widgetRecap.text, isEmpty);
  });

  test('legacy Recap tone and cached prose cannot override Custom', () async {
    final raw = await SharedPreferences.getInstance();
    await raw.setString('brief.tone', 'formal');
    await raw.setString('brief.style', NexBriefStyle.custom.wireName);
    await raw.setString('brief.instruction', 'Use a playful voice.');
    await raw.setInt('ai.daySummary.revision', 1);
    await raw.setString('ai.daySummary.text', 'Old formal recap');
    await raw.setString('ai.daySummary.notesOnly', 'Old formal fallback');
    await raw.setInt('ai.daySummary.at', now.millisecondsSinceEpoch);
    final upgraded = await NexPreferences.load();
    addTearDown(upgraded.dispose);
    expect(raw.containsKey('brief.tone'), isFalse);
    expect(upgraded.briefStyle, NexBriefStyle.custom);
    expect(upgraded.briefInstruction, 'Use a playful voice.');
    expect(upgraded.lastRecap, isNull);
    expect(refresh.needs('new'), isTrue);
    await raw.setBool('module.habits.on', true);
    await upgraded.setBriefUseHabits(true);
    await upgraded.setAiDaySummary(
      text: 'New recap',
      dateKey: NexPreferences.daySummaryDateKey(now),
      includesHabits: true,
      notesOnlyFallback: 'New fallback',
    );
    expect(upgraded.lastRecap, 'New recap');
    await upgraded.setBriefUseHabits(false);
    expect(upgraded.lastRecap, 'New fallback');
  });

  test(
    'old-format summaries refresh once without waiting for the old hour',
    () async {
      await ask();
      final raw = await SharedPreferences.getInstance();
      await raw.remove('ai.daySummary.revision');
      expect(refresh.needs('new'), isTrue);
      await ask();
      expect(calls, 2);
      expect(prefs.aiDaySummaryCurrent, isTrue);
      await ask();
      expect(calls, 2);
    },
  );

  test(
    'a failed old-format refresh still backs off for fifteen minutes',
    () async {
      await ask();
      final raw = await SharedPreferences.getInstance();
      await raw.remove('ai.daySummary.revision');
      await ask(request: () async => null);
      expect(refresh.needs('new'), isFalse);
      expect(refresh.nextAllowedAt(), now.add(const Duration(minutes: 15)));
      now = now.add(const Duration(minutes: 15));
      expect(refresh.needs('new'), isTrue);
    },
  );

  test(
    'automatic needs changed information AND a full hour since success',
    () async {
      await ask();
      expect(calls, 1);
      now = now.add(const Duration(minutes: 59, seconds: 59));
      await ask(source: 'changed');
      expect(calls, 1);
      now = now.add(const Duration(seconds: 1));
      await ask(source: 'changed');
      expect(calls, 2);
      now = now.add(const Duration(hours: 2));
      await ask(source: 'changed');
      expect(calls, 2);
    },
  );

  test('a failure preserves success and retries only after fifteen minutes, across reload', () async {
    await ask();
    final success = prefs.aiDaySummaryAt;
    now = now.add(const Duration(hours: 1));
    final failed = await ask(
      source: 'changed',
      request: () async {
        calls++;
        throw StateError('offline');
      },
    );
    expect(failed.failed, isTrue);
    expect(failed.text, 'new brief');
    expect(prefs.aiDaySummaryAt, success);
    expect(prefs.aiDaySummarySource, 'new');
    final reloaded = await NexPreferences.load();
    addTearDown(reloaded.dispose);
    refresh = NexBriefRefresh(reloaded, clock: () => now);
    now = now.add(const Duration(minutes: 14, seconds: 59));
    await ask(source: 'changed again');
    expect(calls, 2);
    now = now.add(const Duration(seconds: 1));
    await ask(source: 'changed again');
    expect(calls, 3);
    expect(reloaded.aiDaySummaryFailedAt, isNull);
  });

  test('empty answers do not stamp a successful generation', () async {
    await ask(request: () async => '   ');
    expect(prefs.aiDaySummaryAt, isNull);
    expect(prefs.aiDaySummaryText, isNull);
    expect(prefs.aiDaySummaryFailedAt!.isAtSameMomentAs(now), isTrue);
    await ask();
    expect(calls, 0);
    now = now.add(const Duration(minutes: 15));
    await ask();
    expect(calls, 1);
  });

  test('manual refresh bypasses both cooldowns and unchanged source', () async {
    await ask();
    await ask(force: true);
    await ask(force: true, request: () async => null);
    expect(prefs.aiDaySummaryFailedAt!.isAtSameMomentAs(now), isTrue);
    await ask(force: true);
    expect(calls, 3);
    expect(prefs.aiDaySummaryFailedAt, isNull);
  });

  test('concurrent automatic/manual calls share one flight through cache persistence', () async {
    final reply = Completer<String?>();
    final first = ask(
      request: () {
        calls++;
        return reply.future;
      },
    );
    final second = ask(force: true);
    expect(identical(first, second), isTrue);
    expect(calls, 1);
    reply.complete('saved before flight completes');
    await Future.wait([first, second]);
    expect(prefs.aiDaySummaryText, 'saved before flight completes');
    await ask();
    expect(calls, 1);
  });

  test(
    'changing output language preserves readable cache and success time',
    () async {
      await ask();
      final before = prefs.aiDaySummaryAt;
      await prefs.setAiOutputLanguage(AiOutputLanguage.persian);
      expect(prefs.aiDaySummaryText, 'new brief');
      expect(prefs.aiDaySummaryAt, before);
      await ask(source: 'different language');
      expect(calls, 1);
      await ask(source: 'different language', force: true);
      expect(calls, 2);
    },
  );

  test('clock rollback respects both cooldowns', () async {
    await ask();
    now = now.subtract(const Duration(hours: 2));
    await ask(source: 'changed');
    expect(calls, 1);
    await ask(force: true, request: () async => null);
    now = now.subtract(const Duration(hours: 1));
    await ask(source: 'changed');
    expect(calls, 1);
  });

  test(
    'a cached English greeting cannot appear in a Persian interface',
    () async {
      await prefs.setAiHeadline(
        text: 'Ready when you are',
        dateKey: 'today',
        lang: 'fa',
      );
      final result = await refresh.headline(
        dateKey: 'today',
        language: 'fa',
        request: () async {
          calls++;
          return null;
        },
      );
      expect(result, isNull);
      expect(calls, 1);
      expect(prefs.aiHeadlineFailedAt!.isAtSameMomentAs(now), isTrue);
      await refresh.headline(dateKey: 'today', language: 'fa', request: answer);
      expect(calls, 1, reason: 'a rejected cache must not cause a retry loop');
    },
  );

  test(
    'failure after a language change does not reuse the old language',
    () async {
      await prefs.setAiHeadline(
        text: 'Ready when you are',
        dateKey: 'today',
        lang: 'en',
      );
      expect(
        await refresh.headline(
          dateKey: 'today',
          language: 'fa',
          request: () async => throw StateError('offline'),
        ),
        isNull,
      );
    },
  );

  test('a failed refresh keeps a compatible Persian greeting', () async {
    await prefs.setAiHeadline(text: 'صبحت بخیر', dateKey: 'today', lang: 'fa');
    expect(
      await refresh.headline(
        dateKey: 'today',
        language: 'fa',
        force: true,
        request: () async => 'Ready when you are',
      ),
      'صبحت بخیر',
    );
    expect(prefs.aiHeadlineText, 'صبحت بخیر');
  });

  test(
    'an English flight is not displayed after switching to Persian',
    () async {
      final reply = Completer<String?>();
      final english = refresh.headline(
        dateKey: 'today',
        language: 'en',
        request: () => reply.future,
      );
      final persian = refresh.headline(
        dateKey: 'today',
        language: 'fa',
        request: () async => 'صبحت بخیر',
      );
      reply.complete('Good morning');
      expect(await english, 'Good morning');
      expect(await persian, isNull);
    },
  );

  test('headline requests coalesce and failures survive reopening', () async {
    final reply = Completer<String?>();
    Future<String?> headline({bool force = false}) => refresh.headline(
      dateKey: 'today',
      language: 'fa',
      force: force,
      request: () {
        calls++;
        return reply.future;
      },
    );
    final first = headline();
    final second = headline(force: true);
    expect(identical(first, second), isTrue);
    reply.complete(null);
    await first;
    refresh = NexBriefRefresh(prefs, clock: () => now);
    await headline();
    expect(calls, 1);
    now = now.add(const Duration(minutes: 15));
    await headline();
    expect(calls, 2);
    await headline(force: true);
    expect(calls, 3);
  });
}
