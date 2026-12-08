import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/installments/model.dart'
    show instalmentTypedDay;

import '../support/nex_harness.dart';
import '../support/notebook_test_flows.dart' show settleNotebook;

/// The shared date field on the calendar the app is set to (2.9.14 fixes):
/// in Jalali mode the field itself shows and accepts a Jalali day, with the
/// readable day under it; in civil mode the same field shows the civil day
/// with its readable day. The calendar setting decides, never the interface
/// language, and the canonical civil day a record keeps never moves.
void main() {
  group('a typed day, on either calendar', () {
    test('civil days parse in every separator and digit set', () {
      expect(nexModuleTypedDay('2026-12-05'), DateTime(2026, 12, 5));
      expect(nexModuleTypedDay('2026/12/5'), DateTime(2026, 12, 5));
      expect(nexModuleTypedDay('2026.12.05'), DateTime(2026, 12, 5));
      expect(nexModuleTypedDay('۲۰۲۶/۱۲/۰۵'), DateTime(2026, 12, 5));
      expect(nexModuleTypedDay(' 1405/09/14 '), DateTime(2026, 12, 5));
    });

    test('a Jalali year is the Jalali day it is', () {
      expect(nexModuleTypedDay('1405/09/14'), DateTime(2026, 12, 5));
      expect(nexModuleTypedDay('۱۴۰۵/۰۹/۱۴'), DateTime(2026, 12, 5));
      // The same day, written either way, is the same day.
      expect(nexModuleTypedDay('1405/09/14'), nexModuleTypedDay('2026-12-05'));
    });

    test('leap days read exactly, on both calendars', () {
      // 1403 is a Jalali leap year; 1404 is not.
      expect(nexModuleTypedDay('1403/12/30'), DateTime(2025, 3, 20));
      expect(nexModuleTypedDay('1404/12/30'), isNull);
      // 2024 is a civil leap year; 2023 is not.
      expect(nexModuleTypedDay('2024/02/29'), DateTime(2024, 2, 29));
      expect(nexModuleTypedDay('2023/02/29'), isNull);
      // Azar has 30 days.
      expect(nexModuleTypedDay('1405/09/30'), isNotNull);
      expect(nexModuleTypedDay('1405/09/31'), isNull);
    });

    test('impossible and out-of-window days are refused, not rolled', () {
      expect(nexModuleTypedDay('2026/02/30'), isNull);
      expect(nexModuleTypedDay('2026/13/01'), isNull);
      expect(nexModuleTypedDay('2026/00/10'), isNull);
      // Years neither calendar window holds.
      expect(nexModuleTypedDay('0999/07/14'), isNull);
      expect(nexModuleTypedDay('1899/12/31'), isNull);
      expect(nexModuleTypedDay('2101/01/01'), isNull);
      expect(nexModuleTypedDay(''), isNull);
      expect(nexModuleTypedDay('next tuesday'), isNull);
      expect(nexModuleTypedDay(null), isNull);
      expect(nexModuleTypedDay(20261205), isNull);
    });
  });

  group('the notebooks read a typed day on either calendar', () {
    test('a Jalali visit date is the civil day a record keeps', () {
      expect(notebookDay('۱۴۰۵/۰۹/۱۴'), DateTime(2026, 12, 5));
      expect(notebookDay('1405/09/14'), DateTime(2026, 12, 5));
      // Stored values keep reading exactly as they always did.
      expect(notebookDay('2026-12-05'), DateTime(2026, 12, 5));
      expect(notebookDay('2026-12-05T00:00:00.000'), DateTime(2026, 12, 5));
      expect(notebookDateText(DateTime(2026, 12, 5)), '2026-12-05');
    });

    test('My Installments converts a Jalali day the same way', () {
      expect(instalmentTypedDay('1405/09/14'), DateTime(2026, 12, 5));
      expect(instalmentTypedDay('۱۴۰۵.۰۹.۱۴'), DateTime(2026, 12, 5));
      expect(instalmentTypedDay('۱۴۰۵.۰۹.۳۱'), isNull);
      expect(instalmentTypedDay('۲۰۲۶/۱۲/۰۵'), DateTime(2026, 12, 5));
      expect(instalmentTypedDay('2026/02/30'), isNull);
      expect(instalmentTypedDay('0999/07/14'), isNull);
    });
  });

  group('the entry field itself', () {
    Widget host(Widget child, {String language = 'en', bool solar = false}) =>
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NexModuleCalendar(
            solar: solar,
            child: Scaffold(body: child),
          ),
        );

    testWidgets(
      'Jalali mode: the field is a Jalali day with the words under it',
      (tester) async {
        final controller = TextEditingController(text: '2026-12-05');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            NexModuleDateEntry(
              controller: controller,
              hyphenated: true,
              child: TextField(controller: controller),
            ),
            language: 'fa',
            solar: true,
          ),
        );
        await settleNotebook(tester);
        expect(controller.text, '۱۴۰۵/۰۹/۱۴');
        expect(find.byKey(const ValueKey('module-date-solar')), findsOneWidget);
        expect(find.text('۱۴ آذر ۱۴۰۵'), findsOneWidget);
      },
    );

    testWidgets('civil mode: the field is the civil day, words under it too', (
      tester,
    ) async {
      final controller = TextEditingController(text: '2026-12-05');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          NexModuleDateEntry(
            controller: controller,
            hyphenated: true,
            child: TextField(controller: controller),
          ),
        ),
      );
      await settleNotebook(tester);
      expect(controller.text, '2026-12-05');
      expect(find.byKey(const ValueKey('module-date-civil')), findsOneWidget);
      expect(find.text('5 December 2026'), findsOneWidget);
    });

    testWidgets('the calendar setting, not the interface language, decides', (
      tester,
    ) async {
      final controller = TextEditingController(text: '2026-12-05');
      addTearDown(controller.dispose);
      // An English interface on the Jalali calendar reads a Jalali day.
      await tester.pumpWidget(
        host(
          NexModuleDateEntry(
            controller: controller,
            child: TextField(controller: controller),
          ),
          solar: true,
        ),
      );
      await settleNotebook(tester);
      expect(controller.text, '1405/09/14');
      expect(find.text('14 Azar 1405'), findsOneWidget);
    });

    testWidgets('typing keeps the text as typed until the field is left', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          NexModuleDateEntry(
            controller: controller,
            child: TextField(controller: controller),
          ),
          language: 'fa',
          solar: true,
        ),
      );
      await settleNotebook(tester);
      // Typed Latin, left Latin: no rewrite fights the cursor mid-word.
      await tester.enterText(find.byType(TextField), '2026-12-05');
      await tester.pump();
      expect(controller.text, '2026-12-05');
      // Left alone: the same day in the calendar's own spelling.
      await tester.tap(find.byType(TextField));
      await tester.pump();
      FocusManager.instance.primaryFocus!.unfocus();
      await settleNotebook(tester);
      expect(controller.text, '۱۴۰۵/۰۹/۱۴');
    });

    testWidgets(
      'a Jalali day pasted where the field reads civil still agrees',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            NexModuleDateEntry(
              controller: controller,
              child: TextField(controller: controller),
            ),
          ),
        );
        await settleNotebook(tester);
        await tester.enterText(find.byType(TextField), '1405/09/14');
        FocusManager.instance.primaryFocus!.unfocus();
        await settleNotebook(tester);
        // The civil spelling of the same day.
        expect(controller.text, '2026/12/05');
      },
    );

    testWidgets('switching the calendar re-reads the same day', (tester) async {
      final controller = TextEditingController(text: '2026-12-05');
      addTearDown(controller.dispose);
      Widget entry() => NexModuleDateEntry(
        controller: controller,
        hyphenated: true,
        child: TextField(controller: controller),
      );
      await tester.pumpWidget(host(entry()));
      await settleNotebook(tester);
      expect(controller.text, '2026-12-05');
      await tester.pumpWidget(host(entry(), language: 'fa', solar: true));
      await settleNotebook(tester);
      expect(controller.text, '۱۴۰۵/۰۹/۱۴');
    });

    testWidgets('the picker writes the day in the calendar of the field', (
      tester,
    ) async {
      final controller = TextEditingController(text: '2026-02-01');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          NexModuleDateEntry(
            controller: controller,
            child: TextField(controller: controller),
          ),
        ),
      );
      await settleNotebook(tester);
      await tester.tap(find.byIcon(Icons.calendar_month_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('14').hitTestable());
      await tester.tap(find.text('OK').hitTestable());
      await tester.pumpAndSettle();
      expect(controller.text, '2026/02/14');
    });
  });

  group('a notebook page keeps its civil day in both modes', () {
    late NexTestHarness harness;
    late NexModuleStore store;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'date_modes_');
      await harness.preferences.setModuleOn('beauty_services', true);
      store = NexModuleStore(harness.services, 'beauty_services');
    });
    tearDown(() => harness.dispose());

    Widget screen(String language, bool solar) => MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: NexModuleCalendar(
        solar: solar,
        child: const BeautyServicesModule().screen(store),
      ),
    );

    testWidgets('Jalali entry, civil record, and the same day back again', (
      tester,
    ) async {
      await harness.preferences.setSolarCalendar(true);
      await tester.pumpWidget(screen('fa', true));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-nails')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      final field = find.byKey(const ValueKey('notebook-field-visitDate'));
      await settleNotebook(tester);
      // The seeded day reads in the calendar in force, in Persian digits.
      final entered = (tester.widget(
        find.descendant(of: field, matching: find.byType(TextField)),
      ) as TextField).controller!.text;
      expect(
        entered,
        matches(RegExp(r'^[۰-۹]{4}/[۰-۹]{2}/[۰-۹]{2}$')),
        reason: entered,
      );

      await tester.tap(find.byKey(const ValueKey('notebook-save')));
      await settleNotebook(tester);
      final records = await tester.runAsync(() => store.list('page'));
      final saved = DateTime.now();
      final stored = notebookDay(records!.single.body['visitDate'])!;
      expect(stored, DateTime(saved.year, saved.month, saved.day));
      expect(records.single.body['visitDate'], stored.toIso8601String());

      // Reopened on the civil calendar: the same day, read civil.
      await harness.preferences.setSolarCalendar(false);
      // Back to the landing first: a re-pumped home does not undo a pushed
      // route, and the pages route carries its own calendar with it.
      Navigator.of(tester.element(find.byKey(const ValueKey('notebook-new'))))
          .pop();
      await settleNotebook(tester);
      await tester.pumpWidget(screen('en', false));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-nails')));
      await settleNotebook(tester);
      await tester.tap(
        find.byKey(ValueKey('notebook-page-${records.single.id}')),
      );
      await settleNotebook(tester);
      final reopened = (tester.widget(
        find.descendant(of: field, matching: find.byType(TextField)),
      ) as TextField).controller!.text;
      expect(
        nexModuleTypedDay(reopened),
        DateTime(stored.year, stored.month, stored.day),
        reason: reopened,
      );
    });
  });
}
