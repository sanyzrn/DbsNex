import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/text_sync_pairing.dart';
import 'package:nex_client/screens/backup_screen.dart';
import 'package:nex_client/screens/text_sync_screen.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

void main() {
  late NexTestHarness h;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    debugTextSyncBetaAvailable = true;
    h = await NexTestHarness.create(name: 'nex_text_sync_screen_');
  });

  tearDown(() async {
    debugTextSyncBetaAvailable = null;
    await h.dispose();
  });

  Widget wrap(Widget child, {String lang = 'en', bool dark = false}) =>
      MaterialApp(
        theme: dark ? nexDarkTheme() : nexLightTheme(),
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      );

  testWidgets('shipping build pauses sync without losing the pairing', (
    tester,
  ) async {
    debugTextSyncBetaAvailable = null;
    expect(nexTextSyncBetaAvailable, isFalse);
    await h.preferences.saveTextSyncPairing(
      TextSyncPairing(
        server: Uri.parse('https://sync.example.com'),
        libraryId: 'lib-1',
        deviceId: 'dev-1',
        token: 't' * 43,
      ),
    );
    final reloaded = await NexPreferences.load();
    expect(reloaded.textSyncPairing?.connected, isTrue);
    reloaded.dispose();
    expect(h.services.textSyncConnected, isFalse);

    var requests = 0;
    final transport = MockClient((request) async {
      if (request.url.host == 'sync.example.com') requests++;
      return http.Response('', 503);
    });
    try {
      await http.runWithClient(() async {
        h.services.setTextSyncForeground(true);
        await h.services.syncTextNow();
        await h.services.refreshTextSyncStatus();
        expect(h.services.textSyncStatus.value.phase, TextSyncPhase.idle);
        await expectLater(
          h.services.pairTextSync('https://sync.example.com', 'A' * 43),
          throwsStateError,
        );
        expect(h.services.inviteTextSyncDevice, throwsStateError);
        await expectLater(h.services.unlinkTextSyncServer(), throwsStateError);
        expect(await h.services.disconnectTextSync(), isFalse);
        final note = (await h.services.captureText('Still local'))!;
        await tester.pump(NexAutoSyncServices.autoSyncInterval);
        expect(await h.services.getById(note.id), isNotNull);
        expect(h.preferences.textSyncPairing?.connected, isTrue);
        expect(requests, 0);
      }, () => transport);
    } finally {
      h.services.setTextSyncForeground(false);
    }
  });

  for (final (lang, dark) in [('en', false), ('fa', true)]) {
    testWidgets(
      'renders clearly in $lang (${dark ? 'dark' : 'light'}) without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          wrap(
            TextSyncScreen(services: h.services, preferences: h.preferences),
            lang: lang,
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        if (lang == 'en') {
          expect(find.text('Offline only · not syncing'), findsOneWidget);
          expect(find.text('What syncs between paired phones'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('What stays on this phone only'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('What stays on this phone only'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('Backup & restore'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Backup & restore'), findsOneWidget);
        } else {
          expect(find.text('فقط آفلاین · بدون همگام‌سازی'), findsOneWidget);
          expect(
            find.text('چه چیزهایی بین گوشی‌های جفت‌شده همگام می‌شوند'),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.text('چه چیزهایی فقط روی همین گوشی می‌مانند'),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.text('چه چیزهایی فقط روی همین گوشی می‌مانند'),
            findsOneWidget,
          );
        }
      },
    );
  }

  testWidgets(
    'Test-enabled Settings pairs, shows a partial pull, and retries sync',
    (tester) async {
      expect(nexTextSyncBetaAvailable, isTrue);
      expect(h.services.textSyncConnected, isFalse);
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final draft = (await h.services.captureText('My offline note'))!;
      final token = 't' * 43;
      var pushes = 0;
      var pairs = 0;
      var pulls = 0;
      final remoteNote = {
        'id': 'peer-note',
        'type': 'text',
        'content': 'A note sent by the other phone',
        'created_at': '2026-12-10T00:00:00.000Z',
        'updated_at': '2026-12-10T00:00:00.000Z',
        'device_id': 'peer',
        'rev': 1,
        'tag_ids': <String>[],
      };
      final transport = MockClient((request) async {
        if (request.url.host != 'sync.example.com') {
          return http.Response('', 404);
        }
        switch (request.url.path) {
          case '/auth/pair':
            pairs++;
            expect(jsonDecode(request.body), containsPair('scope', 'text-v1'));
            return http.Response(
              jsonEncode({
                'device_id': 'device-fixture',
                'library_id': 'library-fixture',
                'token': token,
                'scope': 'text-v1',
              }),
              201,
            );
          case '/sync/push':
            expect(request.headers['authorization'], 'Bearer $token');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['scope'], 'text-v1');
            expect((body['notes'] as List).single['id'], draft.id);
            if (++pushes == 1) return http.Response('', 503);
            return http.Response(
              jsonEncode({
                'merged': [
                  {'id': draft.id, 'rev': 1},
                ],
              }),
              200,
            );
          case '/sync/pull':
            expect(request.headers['authorization'], 'Bearer $token');
            final page = ++pulls;
            return http.Response(
              jsonEncode({
                'notes': [
                  if (page == 1) remoteNote,
                  if (page == 3)
                    {
                      ...remoteNote,
                      'id': 'peer-later',
                      'content': 'Foreground catch-up',
                    },
                ],
                'tags': <Object>[],
                'cursor': page < 3 ? '1' : '2',
                'has_more': false,
              }),
              200,
            );
        }
        return http.Response('', 404);
      });
      try {
        await http.runWithClient(() async {
          await tester.pumpWidget(h.app());
          await tester.pumpAndSettle();

          Future<void> openSync() async {
            await openHomeSettings(tester);
            final data = find.byKey(const ValueKey('settings-category-data'));
            await tester.ensureVisible(data);
            await tester.tap(data);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Device sync beta'));
            await tester.pumpAndSettle();
          }

          await openSync();
          final fields = find.descendant(
            of: find.byType(TextSyncScreen),
            matching: find.byType(TextField),
          );
          await tester.enterText(fields.at(0), 'https://sync.example.com');
          await tester.enterText(fields.at(1), 'A' * 43);
          await tester.pump();
          await tester.tap(
            find.widgetWithText(FilledButton, 'Pair and enable sync'),
          );
          await tester.pumpAndSettle();

          expect(pairs, 1);
          expect(pushes, 1);
          expect(pulls, 1);
          expect(find.text('Sync needs attention'), findsOneWidget);
          expect(h.services.textSyncStatus.value.pending, isTrue);
          Navigator.of(tester.element(find.byType(TextSyncScreen)))
              .popUntil((route) => route.isFirst);
          await tester.pumpAndSettle();
          expect(find.text('A note sent by the other phone'), findsOneWidget);

          await openSync();
          await tester.tap(find.widgetWithText(FilledButton, 'Sync now'));
          await tester.pumpAndSettle();
          expect(find.text('All eligible text notes synced'), findsOneWidget);
          expect(pushes, 2);
          expect(pulls, 2);
          expect(
            (await h.services.timeline()).map((note) => note.id),
            unorderedEquals([draft.id, 'peer-note']),
          );

          await tester.pump(NexAutoSyncServices.autoSyncInterval);
          await tester.pumpAndSettle();
          expect(pulls, 3);
          Navigator.of(tester.element(find.byType(TextSyncScreen)))
              .popUntil((route) => route.isFirst);
          await tester.pumpAndSettle();
          expect(find.text('Foreground catch-up'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
        }, () => transport);
      } finally {
        h.services.setTextSyncForeground(false);
      }
    },
  );

  testWidgets('rejects non-HTTPS server addresses with clear guidance', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrap(TextSyncScreen(services: h.services, preferences: h.preferences)),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'http://insecure.example.com');
    await tester.enterText(fields.at(1), 'A' * 43);
    await tester.pump();

    await tester.tap(find.widgetWithText(FilledButton, 'Pair and enable sync'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Enter a valid HTTPS server address'),
      findsOneWidget,
    );
    expect(h.services.textSyncConnected, isFalse);
  });

  testWidgets(
    'connected state shows status, pending edits, conflict notice, disconnect, and unlink',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await h.services.captureText('Waiting offline note');
      await h.preferences.saveTextSyncPairing(
        TextSyncPairing(
          server: Uri.parse('https://sync.example.com'),
          libraryId: 'lib-1',
          deviceId: 'dev-1',
          token: 't' * 43,
        ),
      );
      h.services.textSyncStatus.value = (
        phase: TextSyncPhase.idle,
        pending: true,
        conflictCopies: 1,
      );

      await tester.pumpWidget(
        wrap(TextSyncScreen(services: h.services, preferences: h.preferences)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('https://sync.example.com'), findsOneWidget);
      expect(find.text('Changes waiting to sync'), findsOneWidget);
      expect(
        find.textContaining('Saved a copy for a conflicting offline edit'),
        findsOneWidget,
      );

      // Dismiss conflict banner.
      await tester.tap(find.widgetWithText(TextButton, 'OK'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Saved a copy for a conflicting offline edit'),
        findsNothing,
      );

      // Disconnect locally (network revoke fails cleanly against unreachable host).
      await tester.scrollUntilVisible(
        find.text('Disconnect'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Disconnect'));
      await tester.pumpAndSettle();
      expect(find.text('Disconnect this phone?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Disconnect').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(h.services.textSyncConnected, isFalse);
      expect(h.preferences.textSyncPairing, isNotNull);
      expect(find.text('Use a different server'), findsOneWidget);

      // Unlink previously linked server.
      await tester.tap(find.text('Use a different server'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Switch server'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(h.preferences.textSyncPairing, isNull);
    },
  );

  testWidgets(
    'BackupScreen blocks restore while synced and clears stale binding after restore',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await h.services.captureText('Initial note');
      await h.services.backupNow();
      final backup = (await h.services.listBackups()).single;

      await h.preferences.saveTextSyncPairing(
        TextSyncPairing(
          server: Uri.parse('https://sync.example.com'),
          libraryId: 'lib-1',
          deviceId: 'dev-1',
          token: 't' * 43,
        ),
      );

      await tester.pumpWidget(
        wrap(BackupScreen(services: h.services, preferences: h.preferences)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_horiz).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Disconnect device sync first'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Open device sync'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Open device sync'));
      await tester.pumpAndSettle();
      expect(find.byType(TextSyncScreen), findsOneWidget);

      // Disconnect pairing (leaving stale library/server link), then restore succeeds and clears it.
      await h.preferences.saveTextSyncPairing(
        h.preferences.textSyncPairing!.disconnect(),
      );
      final result = (await tester.runAsync(
        () => h.services.restoreBackup(File(backup.path)),
      ))!;
      expect(result.error, isNull);
      expect(h.preferences.textSyncPairing, isNull);
    },
  );
}
