import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/text_sync_pairing.dart';
import 'package:nex_client/screens/backup_screen.dart';
import 'package:nex_client/screens/text_sync_screen.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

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
