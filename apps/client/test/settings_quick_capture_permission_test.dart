import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// Turning on the quick-capture row asks for notification permission. A
/// refusal must leave the switch off and say why, not store an "on" that the
/// phone will silently ignore.
class _FakePlugin implements FlutterLocalNotificationsPlugin {
  _FakePlugin(this.permission);

  final _PermissionGate permission;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #initialize:
        return Future<bool?>.value(true);
      case #getNotificationAppLaunchDetails:
        return Future<NotificationAppLaunchDetails?>.value();
      case #zonedSchedule:
      case #cancel:
        return Future<void>.value();
      case #pendingNotificationRequests:
        return Future<List<PendingNotificationRequest>>.value([]);
      case #resolvePlatformSpecificImplementation:
        return invocation.typeArguments.single ==
                IOSFlutterLocalNotificationsPlugin
            ? permission
            : null;
    }
    return super.noSuchMethod(invocation);
  }
}

class _PermissionGate implements IOSFlutterLocalNotificationsPlugin {
  final _answer = Completer<bool?>();
  int asks = 0;

  void answer(bool allowed) => _answer.complete(allowed);

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #requestPermissions) {
      asks++;
      return _answer.future;
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late NexTestHarness harness;
  late _PermissionGate gate;

  setUp(() async {
    NexReminders.debugSupported = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          (_) async => 'UTC',
        );
    gate = _PermissionGate();
    harness = await NexTestHarness.create(
      name: 'nex_quick_capture_perm_',
      reminders: NexReminders(plugin: _FakePlugin(gate)),
    );
  });

  tearDown(() async {
    NexReminders.debugSupported = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
    await harness.dispose();
  });

  testWidgets(
    'a refused notification permission leaves quick capture off and explains it',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final preferences = harness.preferences;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SettingsSheet(
              services: harness.services,
              preferences: preferences,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings-category-capture')));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(Scaffold).last),
      );
      final row = find.ancestor(
        of: find.text('Capture from notifications'),
        matching: find.byType(NexSwitchTile),
      );
      await tester.scrollUntilVisible(
        row,
        120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(row);
      for (var i = 0; i < 20 && gate.asks == 0; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(gate.asks, 1);
      gate.answer(false);
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      expect(preferences.quickCaptureNotification, isFalse);
      expect(find.text(l10n.remindDenied), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    },
  );
}
