import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/nex_widget.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_process_db.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('expiry re-renders the widget and keeps the last recap', () async {
    final tmp = Directory.systemTemp.createTempSync('nex_widget_expiry_');
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(tmp.path);
    SharedPreferences.setMockInitialValues({'ai.enabled': true});
    final prefs = await NexPreferences.load();
    final db = InProcessDb(dbPath: '${tmp.path}/nex.sqlite', deviceId: 'test');
    final services = NexServices.forTest(
      worker: db,
      deviceId: 'test',
      preferences: prefs,
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: db.dbPath,
      mediaDir: '${tmp.path}/media',
      backupDir: '${tmp.path}/backups',
    );
    final bridge = NexWidgetBridge(services: services, preferences: prefs);
    final file = File('${tmp.path}/${NexWidgetSnapshotCache.fileName}');
    const channel = MethodChannel('nex/os_capture');
    var pushes = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'pushWidgets') pushes++;
          return null;
        });
    try {
      await services.timeline(limit: 1);
      final now = DateTime.now();
      final until = now.add(const Duration(milliseconds: 600));
      final midnight = DateTime(now.year, now.month, now.day + 1);
      final expiry = until.isBefore(midnight) ? until : midnight;
      await prefs.setAiDaySummary(
        text: 'nothing is overdue',
        dateKey: NexPreferences.daySummaryDateKey(now),
        source: 'fixture',
        validUntil: until,
      );
      await bridge.start();
      Map<String, Object?> snapshot() =>
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
      expect(snapshot()['recap'], 'nothing is overdue');
      expect(snapshot()['recapValidUntil'], expiry.millisecondsSinceEpoch);
      // The widget gets a push to update the label at the boundary, without
      // losing its rows or waiting for a capture to trigger a new snapshot.
      for (var i = 0; i < 60 && pushes < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(pushes, 2);
      expect(snapshot()['recap'], 'nothing is overdue');

      final yesterday = DateTime(now.year, now.month, now.day - 1);
      await prefs.setAiDaySummary(
        text: 'prior day recap',
        dateKey: NexPreferences.daySummaryDateKey(yesterday),
        at: yesterday,
      );
      await bridge.refresh();
      expect(snapshot()['recap'], 'prior day recap');
      expect(
        snapshot()['recapValidUntil'],
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch,
      );

      await prefs.setAppLockEnabled(true);
      await prefs.setAppLockClosed(true);
      await bridge.refresh();
      expect(snapshot()['appLock'], isTrue);
      expect(snapshot()['recap'], isEmpty);
      expect(snapshot().containsKey('recapValidUntil'), isFalse);
    } finally {
      bridge.dispose();
      await services.dispose();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      PathProviderPlatform.instance = oldPaths;
      tmp.deleteSync(recursive: true);
    }
  });
}
