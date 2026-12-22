import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/habits/habit_model.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/modules/parking/parking_detail.dart';
import 'package:nex_client/modules/parking/parking_models.dart';
import 'package:nex_client/modules/parking/parking_screen.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/pause/pause_screen.dart';
import 'package:nex_client/platform/vault_session.dart';
import 'package:nex_client/platform/vault_store.dart';
import 'package:nex_client/screens/tools/pinned_tools.dart';
import 'package:nex_client/screens/tools_screen.dart';
import 'package:nex_client/screens/vault_screen.dart';
import 'package:nex_client/widgets/module_peek.dart';
import 'package:nex_client/widgets/nex_shelf.dart';
import 'package:nex_ui/nex_ui.dart' show NexSpacing, nexMinTapTarget;

import 'support/home_menu_flows.dart';

import 'support/nex_harness.dart';

/// A tool held on the Tools page goes to the top of the timeline, in its own
/// colour and icon, and a hold there takes it off again.
void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_pinned_tools_');
    await harness.preferences.setShowDamavand(true);
  });
  tearDown(() => harness.dispose());

  Widget host(Widget child, {String locale = 'en'}) => MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  Future<void> tall(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder pinned(String id) => find.byKey(ValueKey('pinned-tool-$id'));

  for (final (locale, grid) in [('en', false), ('fa', true)]) {
    testWidgets(
      'Home and Vault keep independent pin groups ($locale, grid=$grid)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final p = harness.preferences;
        final l = await AppLocalizations.delegate.load(Locale(locale));
        await p.setLocale(locale);
        await p.setThemeMode(grid ? ThemeMode.dark : ThemeMode.light);
        await p.setTimelineGrid(grid);
        await p.setShowToolDates(false);
        await p.setModuleOn('pause', true);
        await p.setModuleOn('parking', true);
        const mixed = [
          'module.pause',
          'vault.card',
          'module.gone',
          'module.parking',
          'vault.message',
        ];
        await p.setPinnedTools(mixed);
        FlutterSecureStorage.setMockInitialValues({});
        await VaultStore().save(
          VaultEntry(
            id: 'private-test-card',
            kind: VaultKind.card,
            fields: {
              'title': 'Private test card',
              'number': '1234567890123456',
            },
            updatedAt: DateTime.now(),
          ),
        );
        VaultSession.instance.open();
        addTearDown(VaultSession.instance.close);

        await harness.services.captureText('A note on Home');
        await tester.pumpWidget(harness.app());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('home-tools')));
        await tester.pumpAndSettle();
        final rail = find.byKey(const ValueKey('glance-rail'));
        void expectOrder(List<String> ids) {
          for (var i = 1; i < ids.length; i++) {
            final before = tester.getCenter(pinned(ids[i - 1])).dx;
            final after = tester.getCenter(pinned(ids[i])).dx;
            expect(
              after,
              locale == 'fa' ? lessThan(before) : greaterThan(before),
            );
          }
        }

        expectOrder([
          'vault.card',
          'vault.message',
          'module.pause',
          'module.parking',
        ]);
        expect(p.pinnedTools, mixed);
        expect(find.byIcon(Icons.lock_open_rounded), findsWidgets);
        expect(find.text('Private test card'), findsNothing);
        expect(find.textContaining('3456'), findsNothing);
        expect(find.text('A note on Home'), findsOneWidget);
        expect(pinned('module.gone'), findsNothing);

        // The same horizontal gesture reaches the last shortcut in either
        // direction and does not open the tile while dragging it.
        await tester.drag(rail, Offset(locale == 'fa' ? 500 : -500, 0));
        await tester.pumpAndSettle();
        expect(pinned('module.parking').hitTestable(), findsOneWidget);
        expect(find.byType(ModulePeek), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(homeProfileMenu(tester));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.toolsTitle));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(l.toolsPinSettings));
        await tester.pumpAndSettle();
        expect(find.text('Private test card'), findsNothing);
        expect(find.textContaining('3456'), findsNothing);
        final message = find.byKey(
          const ValueKey('arrange-private-vault.message'),
        );
        final grip = find.descendant(
          of: message,
          matching: find.byIcon(Icons.drag_indicator),
        );
        final drag = await tester.startGesture(tester.getCenter(grip));
        await tester.pump();
        await drag.moveBy(const Offset(0, -120));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();

        expect(p.pinnedTools, [
          'module.pause',
          'vault.message',
          'module.gone',
          'module.parking',
          'vault.card',
        ]);
        await tester.tap(
          find.descendant(
            of: message,
            matching: find.byTooltip(l.unpinFromHome),
          ),
        );
        await tester.pumpAndSettle();
        expect(p.isToolPinned('vault.message'), isFalse);
        // Let the unpin banner leave so the pin banner is the one on show.
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        final password = find.byKey(
          const ValueKey('pin-private-vault.password'),
        );
        final pin = find.descendant(
          of: password,
          matching: find.byTooltip(l.pinToHome),
        );
        await tester.ensureVisible(pin);
        await tester.tap(pin);
        await tester.pumpAndSettle();
        expect(p.pinnedTools, [
          'module.pause',
          'module.gone',
          'module.parking',
          'vault.card',
          'vault.password',
        ]);
        // The pin says it worked and offers Undo, like every other pin.
        expect(find.text(l.toolPinned), findsOneWidget);
        // Let the banner leave before using the app bar above it.
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton).hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.byType(BackButton).hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('home-tools')));
        await tester.pumpAndSettle();
        expectOrder([
          'vault.card',
          'vault.password',
          'module.pause',
          'module.parking',
        ]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Home opens a due record from Peek and still opens full modules',
    (tester) async {
      tester.view.physicalSize = const Size(360, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final p = harness.preferences;
      await p.setShowToolDates(false);
      await p.setModuleOn('parking', true);
      await p.setModuleOn('pause', true);
      await p.setPinnedTools(['module.parking', 'module.pause']);
      final now = DateTime.now();
      await NexModuleStore(harness.services, 'parking').put(
        ParkingModels.session,
        'parking-session',
        ParkingModels.sessionBody(
          vehicle: 'Car',
          place: 'Office garage',
          floor: '',
          spot: '',
          landmark: '',
          startedAt: now.subtract(const Duration(minutes: 5)),
          expiresAt: now.add(const Duration(hours: 2)),
        ),
      );
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('home-tools')));
      await tester.pumpAndSettle();
      final parking = pinned('module.parking');
      await tester.ensureVisible(parking);
      expect(
        find.descendant(of: parking, matching: find.text('Office garage')),
        findsOneWidget,
      );
      await tester.tap(parking);
      await tester.pumpAndSettle();
      final peek = find.byType(ModulePeek);
      expect(peek, findsOneWidget);
      final nextDate = find.descendant(
        of: peek,
        matching: find.widgetWithText(InkWell, 'Office garage'),
      );
      await tester.ensureVisible(nextDate);
      await tester.tap(nextDate);
      await tester.pumpAndSettle();
      expect(find.byType(ParkingDetailPage), findsOneWidget);
      expect(peek, findsNothing);
      Navigator.of(tester.element(find.byType(ParkingDetailPage))).pop();
      await tester.pumpAndSettle();

      await tester.tap(parking);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('peek-open')));
      await tester.pumpAndSettle();
      expect(find.byType(ParkingScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(ParkingScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(pinned('module.pause'));
      await tester.pumpAndSettle();
      expect(find.byType(PauseScreen), findsOneWidget);
      expect(peek, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (locale, hint) in [
    ('en', 'Touch and hold a card to add a shortcut to the Nex home screen.'),
    (
      'fa',
      'برای افزودن میان‌بر به صفحهٔ اصلی نکس، یکی از کارت‌ها را لمس کنید و نگه دارید.',
    ),
  ]) {
    testWidgets('the vault explains shortcuts in $locale only when pinnable', (
      tester,
    ) async {
      await tall(tester);
      await tester.pumpWidget(
        host(ToolsScreen(preferences: harness.preferences), locale: locale),
      );
      await tester.pumpAndSettle();
      final message = find.text(hint);
      expect(message, findsOneWidget);
      final lastCard = find.byKey(const ValueKey('tool-vault.message'));
      expect(
        tester.getTopLeft(message).dy,
        greaterThan(tester.getBottomLeft(lastCard).dy),
      );

      await tester.pumpWidget(host(const ToolsScreen(), locale: locale));
      await tester.pumpAndSettle();
      expect(message, findsNothing);
    });
  }

  testWidgets('a hold on the Tools page pins and unpins, with a way back', (
    tester,
  ) async {
    await tall(tester);
    await tester.pumpWidget(
      host(ToolsScreen(preferences: harness.preferences)),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(const ValueKey('tool-vault.password')));
    await tester.pumpAndSettle();
    expect(harness.preferences.pinnedTools, ['vault.password']);
    expect(find.text('Pinned to the home screen'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('tool-vault.card')));
    await tester.pumpAndSettle();
    expect(harness.preferences.pinnedTools, ['vault.password', 'vault.card']);

    await tester.longPress(find.byKey(const ValueKey('tool-vault.password')));
    await tester.pumpAndSettle();
    expect(harness.preferences.pinnedTools, ['vault.card']);
  });

  for (final locale in ['en', 'fa']) {
    testWidgets('pinned tools show as cards, and a hold takes one off '
        '($locale)', (tester) async {
      await harness.preferences.togglePinnedTool('vault.password');
      await harness.preferences.togglePinnedTool('vault.card');
      // A pin whose tool is gone is not drawn — a module removed, Scheduled,
      // which moved to the Library in 2.3.4, or the password generator, the
      // Security toolbox's since 2.8.1.
      await harness.preferences.togglePinnedTool('generator');
      await harness.preferences.togglePinnedTool('module.gone');
      await harness.preferences.togglePinnedTool('scheduled');
      await tester.pumpWidget(
        host(
          PinnedTools(
            services: harness.services,
            preferences: harness.preferences,
          ),
          locale: locale,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pinned-tool-vault.password')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pinned-tool-vault.card')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('pinned-tool-generator')), findsNothing);
      expect(
        find.byKey(const ValueKey('pinned-tool-module.gone')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('pinned-tool-scheduled')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.longPress(
        find.byKey(const ValueKey('pinned-tool-vault.card')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pinned-tool-vault.card')),
        findsNothing,
      );
      expect(harness.preferences.pinnedTools, isNot(contains('vault.card')));
    });
  }

  for (final (locale, brightness) in [
    ('en', Brightness.light),
    ('fa', Brightness.dark),
  ]) {
    testWidgets(
      'vault capsule fits zero to three shortcuts and has one live lock ($locale)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final session = VaultSession.instance;
        session.close();
        addTearDown(session.close);
        const tiles = [
          ('vault.message', Icons.chat_bubble_outline),
          ('vault.password', Icons.key_rounded),
          ('vault.card', Icons.credit_card_rounded),
        ];
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            theme: ThemeData(brightness: brightness),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: PinnedTools(
                services: harness.services,
                preferences: harness.preferences,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final appL10n = lookupAppLocalizations(Locale(locale));
        final names = [
          appL10n.toolsMessages,
          appL10n.vaultPasswords,
          appL10n.vaultCards,
        ];
        final capsule = find.byKey(const ValueKey('vault-shortcut-capsule'));
        final lockBadge = find.byIcon(Icons.lock_rounded);
        for (final count in [0, 1, 2, 3]) {
          await harness.preferences.setPinnedTools([
            for (final (id, _) in tiles.take(count)) id,
          ]);
          await tester.pumpAndSettle();
          expect(capsule, count == 0 ? findsNothing : findsOneWidget);
          expect(lockBadge, count == 0 ? findsNothing : findsOneWidget);
          if (count == 0) continue;
          expect(
            tester.getSize(capsule).width,
            2 * NexSpacing.xs + count * nexMinTapTarget + count - 1,
          );
          for (var n = 1; n <= 2; n++) {
            expect(
              find.byKey(ValueKey('vault-shortcut-divider-$n')),
              n < count ? findsOneWidget : findsNothing,
            );
          }
          final face = tester.widget<Material>(
            find.descendant(of: capsule, matching: find.byType(Material)),
          );
          final scheme = Theme.of(tester.element(capsule)).colorScheme;
          expect(face.color, scheme.surfaceContainerLow);
          final lockCenter = tester.getCenter(lockBadge);
          expect(
            lockCenter.dx,
            locale == 'fa'
                ? lessThan(tester.getCenter(capsule).dx)
                : greaterThan(tester.getCenter(capsule).dx),
          );
        }
        for (final (i, (id, icon)) in tiles.indexed) {
          final tile = pinned(id);
          expect(tester.getSize(tile), const Size(nexMinTapTarget, 56));
          expect(tile.hitTestable(), findsOneWidget);
          expect(
            find.descendant(of: tile, matching: find.byIcon(icon)),
            findsOneWidget,
          );
          expect(find.byTooltip(names[i]), findsOneWidget);
          expect(find.text(names[i]), findsNothing);
          if (i > 0) {
            final previous = tester.getCenter(pinned(tiles[i - 1].$1)).dx;
            expect(
              tester.getCenter(tile).dx,
              locale == 'fa' ? lessThan(previous) : greaterThan(previous),
            );
          }
        }
        expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
        expect(find.byIcon(Icons.lock_open_rounded), findsNothing);
        session.open();
        await tester.pump();
        expect(find.byIcon(Icons.lock_open_rounded), findsOneWidget);
        expect(lockBadge, findsNothing);
        session.close();
        await tester.pump();
        expect(lockBadge, findsOneWidget);
        await tester.tap(pinned('vault.message'));
        await tester.pumpAndSettle();
        expect(find.byType(VaultScreen), findsOneWidget);
        expect(find.text(appL10n.vaultUnlock), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a module that counts toward something draws it as a ring', (
    tester,
  ) async {
    await harness.preferences.setModuleOn('habits', true);
    final now = DateTime.now();
    final store = NexModuleStore(harness.services, 'habits');
    for (final id in ['water', 'walk']) {
      await store.put('habit', id, {
        'name': id,
        'schedule': 'daily',
        'goal': 1,
        'archived': false,
        'createdAt': now.subtract(const Duration(days: 10)).toIso8601String(),
      });
    }
    await store.put('check', HabitCheck.idFor('water', dateKeyOf(now)), {
      'habit': 'water',
      'date': dateKeyOf(now),
      'amount': 1,
      'at': now.toIso8601String(),
    });
    await harness.preferences.togglePinnedTool('module.habits');
    await harness.preferences.togglePinnedTool('vault.message');
    await tester.pumpWidget(
      host(
        PinnedTools(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    NexProgressRing ring(String id) => tester.widget<NexProgressRing>(
      find.descendant(
        of: find.byKey(ValueKey('pinned-tool-$id')),
        matching: find.byType(NexProgressRing),
      ),
    );
    // One habit of two done today: half the ring, a real count.
    expect(ring('module.habits').progress, 0.5);
    // The compact private shortcut shows no data or progress ring.
    expect(
      find.descendant(
        of: pinned('vault.message'),
        matching: find.byType(NexProgressRing),
      ),
      findsNothing,
    );
  });

  testWidgets('nothing at all while hidden', (tester) async {
    await harness.preferences.togglePinnedTool('vault.message');
    await tester.pumpWidget(
      host(
        PinnedTools(
          services: harness.services,
          preferences: harness.preferences,
          hidden: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('pinned-tool-vault.message')),
      findsNothing,
    );
  });

  // The lock opens with the private tools and closes again with them —
  // when they are locked by hand and when the unlock runs out.
  testWidgets("a private tool's lock opens while the vault is unlocked", (
    tester,
  ) async {
    final session = VaultSession.instance;
    var now = DateTime(2026, 10, 13, 9);
    session.clock = () => now;
    addTearDown(() {
      session.close();
      session.clock = DateTime.now;
    });
    await harness.preferences.togglePinnedTool('vault.card');
    await tester.pumpWidget(
      host(
        PinnedTools(
          services: harness.services,
          preferences: harness.preferences,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

    session.open();
    await tester.pump();
    expect(find.byIcon(Icons.lock_open_rounded), findsOneWidget);

    session.close();
    await tester.pump();
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

    session.open();
    await tester.pump();
    expect(find.byIcon(Icons.lock_open_rounded), findsOneWidget);
    now = now.add(VaultSession.grace + const Duration(seconds: 1));
    await tester.pump(VaultSession.grace + const Duration(seconds: 1));
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
  });
}
