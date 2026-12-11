import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/lent_borrowed/loans_screen.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/occasions/occasion_detail.dart';
import 'package:nex_client/modules/parking/parking_screen.dart';

import 'support/nex_harness.dart';

/// Every menu in the app is the card's hold menu: the same width, corners,
/// surface and padding, an icon on every action line, red for what destroys.
/// One place makes that so (`NexPopupMenuButton` and `nexMenuItem` in
/// packages/ui), and this keeps the next menu from being drawn some other way
/// — which is how the thread and tag menus came to be smaller, plainer and
/// without icons than the card's own.
void main() {
  test('no bare PopupMenuItem, PopupMenuButton or showMenu in the app', () {
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            RegExp(
              r'(?<![A-Za-z_.])(PopupMenuItem|PopupMenuButton|CheckedPopupMenuItem|showMenu)\s*[<(]',
            ).hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(
      offenders,
      isEmpty,
      reason:
          'Use NexPopupMenuButton with nexMenuItem (or nexShowContextMenu); '
          'see docs/16-design-language.md, Menus.',
    );
  });

  test('every dropdown uses nexDropdownRadius and nexDropdownColor', () {
    final dropdownCall = RegExp(r'\bDropdownButton(?:FormField)?\s*<');
    final offenders = <String>[];
    for (final root in [
      Directory('lib/modules'),
      Directory('lib/widgets'),
      Directory('lib/screens'),
    ]) {
      for (final file in root.listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart')) continue;
        final text = file.readAsStringSync();
        for (final match in dropdownCall.allMatches(text)) {
          final end = (match.start + 600).clamp(0, text.length);
          final window = text.substring(match.start, end);
          if (!window.contains('nexDropdownRadius') ||
              !window.contains('nexDropdownColor')) {
            offenders.add(file.path);
            break;
          }
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Set borderRadius: nexDropdownRadius and dropdownColor: '
          'nexDropdownColor(context) on every DropdownButton / '
          'DropdownButtonFormField (docs/16-design-language.md, Menus).',
    );
  });

  testWidgets('a page menu looks like the card menu: icon, width, corners', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          appBar: AppBar(
            actions: [
              NexPopupMenuButton<String>(
                key: const ValueKey('menu'),
                itemBuilder: (_) => [
                  nexMenuItem(
                    value: 'edit',
                    icon: Icons.edit_outlined,
                    label: 'Rename',
                  ),
                  nexMenuItem(
                    value: 'delete',
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    destructive: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('menu')));
    await tester.pumpAndSettle();

    // An icon on every action line.
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    // At least the shared width, however short the words.
    final rename = tester.getSize(
      find.ancestor(of: find.text('Rename'), matching: find.byType(InkWell)),
    );
    expect(rename.width, greaterThanOrEqualTo(180));
    expect(rename.height, greaterThanOrEqualTo(48));
    // The card menu's corners and raised surface: the menu's own Material.
    final surface = tester
        .widgetList<Material>(find.byType(Material))
        .firstWhere(
          (m) =>
              m.shape is RoundedRectangleBorder &&
              m.elevation == nexMenuElevation,
        );
    expect(
      (surface.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(NexRadius.lg),
    );
  });

  testWidgets(
    'module menus match More Actions reference: icons, destructive ink, tooltips, and toggled state icons',
    (tester) async {
      final h = await NexTestHarness.create(name: 'menu_parity_');
      addTearDown(h.dispose);

      Widget app(Widget home) => MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      );

      // 1. Lent & Borrowed: every item has an icon + active radio indicator.
      await tester.pumpWidget(
        app(LoansScreen(store: NexModuleStore(h.services, 'lent_borrowed'))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('loans-units')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(find.byIcon(Icons.call_split_outlined), findsOneWidget);
      expect(find.byIcon(Icons.credit_card_outlined), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 2. Parking: Clear past parking uses destructive error ink and More actions tooltip.
      final parkingStore = NexModuleStore(h.services, 'parking');
      await tester.runAsync(() async {
        await parkingStore.put('session', 'p1', {
          'place': 'North',
          'startedAt': DateTime(2026, 1, 1, 9).toUtc().toIso8601String(),
          'foundAt': DateTime(2026, 1, 1, 10).toUtc().toIso8601String(),
        });
      });
      await tester.pumpWidget(app(ParkingScreen(store: parkingStore)));
      await tester.pumpAndSettle();
      final parkingMenu = tester.widget<NexPopupMenuButton<String>>(
        find.byKey(const ValueKey('parking-menu')),
      );
      expect(parkingMenu.tooltip, 'More actions');
      await tester.tap(find.byKey(const ValueKey('parking-menu')));
      await tester.pumpAndSettle();
      final clearLabel = tester.widget<Text>(find.text('Clear past parking'));
      expect(
        clearLabel.style?.color,
        nexMenuErrorColor(tester.element(find.text('Clear past parking'))),
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 3. Occasions: active toggle states flip their icons.
      final occStore = NexModuleStore(h.services, 'occasions');
      await tester.runAsync(() async {
        await occStore.put('occasion', 'o1', {
          'title': 'Birthday',
          'kind': 'birthday',
          'calendar': 'gregorian',
          'month': 5,
          'day': 10,
          'favorite': true,
          'muted': true,
          'archived': true,
        });
      });
      await tester.pumpWidget(
        app(OccasionDetailScreen(store: occStore, occasionId: 'o1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('occasion-menu')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star), findsOneWidget);
      expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
      expect(find.byIcon(Icons.unarchive_outlined), findsOneWidget);
    },
  );
}
