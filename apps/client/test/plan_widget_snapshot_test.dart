import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/nex_widget.dart';
import 'package:nex_client/platform/plan_widget_snapshot.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'support/nex_harness.dart';

class _SupportPath extends PathProviderPlatform {
  _SupportPath(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'projection carries the same Plan times and rolls into the next day',
    () {
      final now = DateTime(2026, 12, 31, 23, 55);
      final next = DateTime(2027, 1, 1, 8);
      final scheduled = ScheduledNote(
        id: 'scheduled',
        content: 'A letter',
        releaseAt: next.toUtc(),
        writtenAt: now.toUtc(),
      );
      final data = PlanCalendarData(
        scheduledNotes: [scheduled],
        dailyNudgeEnabled: true,
        dailyNudgeMinutes: 540,
      );
      final snapshot = PlanWidgetSnapshot.build(
        data,
        now: now,
        showTitles: false,
        solar: false,
      );
      final days = snapshot['days']! as Map<String, Map<String, Object?>>;
      final today = days['2026-12-31']!;
      final tomorrow = days['2027-01-01']!;
      expect(today['end'], tomorrow['start']);
      expect(tomorrow['en'], '1 January 2027');
      expect(tomorrow['fa'], '۱ ژانویه ۲۰۲۷');
      final entries = buildPlanCalendarEntries(
        data,
        from: next,
        to: next,
        now: next,
      ).values.single;
      final rows = tomorrow['rows']! as List<Map<String, Object?>>;
      expect(rows.map((row) => row['id']), entries.map((entry) => entry.id));
      expect(
        rows.map((row) => row['at']),
        entries.map((entry) => entry.at.millisecondsSinceEpoch),
      );
      expect(rows.map((row) => row['type']), ['scheduledNote', 'dailyNudge']);
      expect(jsonEncode(snapshot), isNot(contains(scheduled.content)));
    },
  );

  test(
    'commits, rescheduling, preference edits and locking refresh Plan',
    () async {
      final harness = await NexTestHarness.create(name: 'plan_widget_');
      final paths = PathProviderPlatform.instance;
      final directory = Directory.systemTemp.createTempSync('plan_widget_');
      PathProviderPlatform.instance = _SupportPath(directory.path);
      final services = harness.services;
      final prefs = harness.preferences;
      final bridge = NexWidgetBridge(services: services, preferences: prefs);
      final pushes = StreamController<String>.broadcast();
      const channel = MethodChannel('nex/os_capture');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final file = File('${directory.path}/${PlanWidgetSnapshot.fileName}');
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'pushWidgets') pushes.add(file.readAsStringSync());
        return null;
      });

      Future<String> after(
        Future<void> Function() change,
        bool Function(String) matches,
      ) async {
        final update = pushes.stream
            .firstWhere(matches)
            .timeout(const Duration(seconds: 5));
        await change();
        return update;
      }

      try {
        await bridge.start(androidPlan: true);
        final now = DateTime.now();
        final next = PlanWidgetSnapshot.day(
          now,
          1,
        ).add(const Duration(hours: 9));
        final commitment = NexCommitment(
          id: 'c-1',
          title: 'Agenda item',
          cadence: NexCadence.days,
          every: 1,
          dueAt: next,
          createdAt: now,
          updatedAt: now,
        );
        final committed = await after(() async {
          await services.saveCommitment(commitment);
        }, (snapshot) => snapshot.contains('recurring:c-1:'));
        expect(committed, isNot(contains(commitment.title)));
        final text = (await services.captureText('Waiting note'))!;
        final scheduled = (await services.scheduleNote(text.id, next))!;
        final moved = next.add(const Duration(hours: 3));
        final showedTitles = await after(
          () => prefs.setPlanWidgetShowTitles(true),
          (snapshot) => snapshot.contains('Waiting note'),
        );
        expect(showedTitles, contains(commitment.title));
        final rescheduled = await after(
          () async {
            await services.rescheduleNote(scheduled.id, moved);
          },
          (snapshot) => snapshot.contains(
            '"at":${moved.millisecondsSinceEpoch},"type":"scheduledNote"',
          ),
        );
        expect(rescheduled, contains('scheduled:${scheduled.id}'));
        await prefs.setPlanWidgetShowTitles(false);
        expect(file.readAsStringSync(), isNot(contains('Waiting note')));
        await prefs.setAppLockEnabled(true);
        await prefs.setAppLockClosed(true);
        await bridge.refresh();
        final locked =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        expect(locked, {'version': PlanWidgetSnapshot.version, 'locked': true});
      } finally {
        bridge.dispose();
        messenger.setMockMethodCallHandler(channel, null);
        await pushes.close();
        PathProviderPlatform.instance = paths;
        await harness.dispose();
        directory.deleteSync(recursive: true);
      }
    },
  );
}
