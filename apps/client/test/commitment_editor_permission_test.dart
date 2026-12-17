import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';

import 'support/nex_harness.dart';

/// The recurring editor asks for notification permission while saving. The
/// system prompt can stay open for seconds: a second tap on Save during that
/// wait must not create the item twice, and refusing permission must still
/// save the item (with a banner saying why it will be quiet).
class _FakePlugin implements FlutterLocalNotificationsPlugin {
  _FakePlugin(this.permissions);

  final _PermissionGate permissions;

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
            ? permissions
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
      name: 'nex_commit_perm_',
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
    'a second save during the permission ask makes one item, and a refusal still saves it',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () =>
                    CommitmentEditor.show(context, services: harness.services),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(CommitmentEditor)),
      );
      await tester.enterText(find.byType(TextField).first, 'Water');
      await tester.pumpAndSettle();

      final save = find.widgetWithText(FilledButton, l10n.save).first;
      await tester.tap(save);
      for (var i = 0; i < 20 && gate.asks == 0; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(gate.asks, 1);
      expect(find.byType(CommitmentEditor), findsOneWidget);
      // The system prompt is still open. The Save button is disabled, and a
      // tap on it must not start a second save.
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      await tester.tap(save, warnIfMissed: false);
      await tester.pump();
      expect(gate.asks, 1);

      gate.answer(false);
      await tester.runAsync(() async {
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          if ((await harness.services.commitments()).isNotEmpty) break;
        }
      });
      await tester.pumpAndSettle();
      final saved = await tester.runAsync(harness.services.commitments);
      expect(saved, hasLength(1));
      expect(saved!.single.title, 'Water');
      expect(find.byType(CommitmentEditor), findsNothing);
      expect(find.text(l10n.remindDenied), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    },
  );
}
