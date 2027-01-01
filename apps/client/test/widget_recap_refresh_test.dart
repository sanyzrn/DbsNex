import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/habits/habit_brief.dart';
import 'package:nex_client/platform/widget_recap_refresh.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.root);
  final String root;
  int reads = 0;
  @override
  Future<String?> getApplicationSupportPath() async {
    reads++;
    return root;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nex/widget_recap_job');
  final bridge =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory root;
  late _Paths paths;
  late PathProviderPlatform previousPaths;
  late List<MethodCall> calls;
  late bool allowed;

  setUp(() {
    root = Directory.systemTemp.createTempSync('recap-job-');
    paths = _Paths(root.path);
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = paths;
    calls = [];
    allowed = true;
    SharedPreferences.setMockInitialValues({'brief.style': 'report'});
    bridge.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'display' => allowed ? {'language': 'fa', 'clock24': true} : null,
        'allowed' => allowed,
        _ => null,
      };
    });
  });
  tearDown(() {
    bridge.setMockMethodCallHandler(channel, null);
    PathProviderPlatform.instance = previousPaths;
    root.deleteSync(recursive: true);
  });

  Note note(String id, String body, DateTime now, {DateTime? due}) => Note(
    id: id,
    content: body,
    type: NoteType.text,
    createdAt: now,
    updatedAt: now,
    dueAt: due,
    emoji: '🔥',
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.pending,
  );

  test(
    'launcher worker publishes a fresh local report with no app session',
    () async {
      final path = '${root.path}/nex.sqlite';
      final db = NexDatabase.open(path);
      SqliteNoteRepository(db)
          .insert(note('report', 'خرید دفتر', DateTime.now()));
      db.close();
      final bytes = File(path).readAsBytesSync();

      await runWidgetRecapJob(
        bindLocalModel: () async {
          fail('A plain report must not start a model');
        },
      );

      final update = calls.singleWhere((c) => c.method == 'publish');
      expect(update.arguments['text'], contains('خرید دفتر'));
      expect(update.arguments['text'], isNot(contains('🔥')));
      expect(update.arguments['validUntil'], greaterThan(0));
      expect(update.arguments['local'], isTrue);
      expect(update.arguments['habits'], isFalse);
      expect(update.arguments['date'], isNotEmpty);
      expect(calls.last.method, 'finished');
      expect(File(path).readAsBytesSync(), bytes);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'brief.style'});
    },
  );

  test('closed Android lock ends the job before library access', () async {
    allowed = false;
    await runWidgetRecapJob();
    expect(paths.reads, 0);
    expect(calls.map((c) => c.method), ['display', 'finished']);
  });

  test('disabled summary never opens the library', () async {
    SharedPreferences.setMockInitialValues({
      'brief.style': 'report',
      'home.day_summary': false,
    });
    await runWidgetRecapJob();
    expect(paths.reads, 0);
    expect(calls.where((c) => c.method == 'publish'), isEmpty);
  });

  test('missing library does not create it or replace the old recap', () async {
    await runWidgetRecapJob();
    expect(File('${root.path}/nex.sqlite').existsSync(), false);
    expect(calls.where((c) => c.method == 'publish'), isEmpty);
    expect(calls.last.method, 'finished');
  });

  test(
    'provider failure and contradictory status do not replace a recap',
    () async {
      final now = DateTime(2026, 9, 3, 10);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      for (final reply in [null, 'Nothing is overdue.']) {
        final result = await nexBuildWidgetRecap(
          notes: [
            note(
              'overdue',
              'Pay the invoice',
              now,
              due: now.subtract(const Duration(days: 1)),
            ),
          ],
          commitments: const [],
          habits: HabitsBrief.empty,
          semanticPairs: const [],
          now: now,
          l10n: l10n,
          style: NexBriefStyle.assistant,
          length: NexBriefLength.medium,
          request: (draft) async {
            expect(draft.source, contains('Pay the invoice'));
            return reply;
          },
        );
        expect(result, isNull);
      }
    },
  );

  test(
    'Android launcher dispatch is explicit, immutable and never opens Activity',
    () {
      final path = 'android/app/src/main';
      final actions = File('$path/kotlin/com/sanyzrn/nex/NexWidgetActions.kt')
          .readAsStringSync();
      final refresh = RegExp(
        r'fun refreshRecap\(.*?(?=fun redrawRecap)',
        dotAll: true,
      ).firstMatch(actions)!.group(0)!;
      expect(refresh, contains('PendingIntent.getBroadcast'));
      expect(refresh, contains('FLAG_IMMUTABLE'));
      expect(refresh, contains('NexRecapRefreshReceiver::class.java'));
      expect(refresh, isNot(contains('MainActivity')));

      final manifest = File('$path/AndroidManifest.xml').readAsStringSync();
      final receiver = RegExp(
        r'<receiver android:name="\.NexRecapRefreshReceiver".*?</receiver>',
        dotAll: true,
      ).firstMatch(manifest)!.group(0)!;
      expect(receiver, contains('android:exported="false"'));
      expect(receiver, contains('android.intent.action.MY_PACKAGE_REPLACED'));
      final job = RegExp(
        r'<service\s+android:name="\.NexRecapRefreshJob".*?/>',
        dotAll: true,
      ).firstMatch(manifest)!.group(0)!;
      expect(job, contains('android.permission.BIND_JOB_SERVICE'));
      expect(job, contains('android:exported="false"'));
      for (final entry in ['lib/main.dart', 'lib/main_ai.dart']) {
        expect(
          File(entry).readAsStringSync(),
          contains(
            "@pragma('vm:entry-point')\nFuture<void> nexWidgetRecapMain()",
          ),
        );
      }
    },
  );
}
