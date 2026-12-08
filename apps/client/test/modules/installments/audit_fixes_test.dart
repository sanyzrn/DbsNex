import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/detail.dart';
import 'package:nex_client/modules/installments/editor.dart';
import 'package:nex_client/modules/installments/editor_widgets.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/installments/widgets.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';
import 'fixtures.dart';

/// Regression tests for the 2.9.14 audit of My Installments: every label the
/// module shows must come from the word tables, impossible dates must be
/// refused instead of rolled over, and a cancelled row must not present
/// itself as an upcoming payment.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'inst_audit_');
    store = NexModuleStore(h.services, 'installments');
  });
  tearDown(() => h.dispose());

  Widget app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the provider segments say their names, not their keys', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const Scaffold(
          body: InstallmentChoices(
            values: ['snappay', 'digipay', 'torobpay', 'other'],
            value: 'snappay',
            prefix: 'provider',
            onChanged: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SnappPay'), findsOneWidget);
    expect(find.text('DigiPay'), findsOneWidget);
    expect(find.text('TorobPay'), findsOneWidget);
    expect(find.text('Other provider'), findsOneWidget);
    expect(find.text('providersnappay'), findsNothing);
  });

  testWidgets('the statement mode segments say their meaning, not keys', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const Scaffold(
          body: InstallmentChoices(
            values: ['debt', 'reconcile'],
            value: 'debt',
            prefix: 'mode',
            onChanged: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('modedebt'), findsNothing);
    expect(find.text('modereconcile'), findsNothing);
    // The words the tables hold for the two modes really are shown.
    expect(find.text('The statement is the debt'), findsOneWidget);
    expect(
      find.text('Instalments are the debt; statement is for matching'),
      findsOneWidget,
    );
  });

  testWidgets('the status chip of an upcoming row says Upcoming', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 600000, due: '2026-01-18')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('installments-line-r1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('status_future'), findsNothing);
    expect(find.text('Upcoming'), findsOneWidget);
  });

  testWidgets('the clear-deadline button is translated', (tester) async {
    final row = InstallmentRowDraft('r1', '1000', '2026-12-01', '2026-12-05');
    addTearDown(row.dispose);
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ListView(
            children: [
              InstallmentRowCard(
                index: 0,
                row: row,
                unit: 'toman',
                onChanged: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('clearRange'), findsNothing);
    expect(find.text('Remove deadline'), findsOneWidget);
  });

  testWidgets('a cancelled row sits under Cancelled, not Later', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Cancelled buy',
        total: 2000000,
        rows: [
          rowBody('r1', 1000000, due: '2026-12-10'),
          rowBody('r2', 1000000, due: '2027-01-20'),
        ],
        events: [eventBody('e1', 'r2', 'cancel', '2026-12-01')],
      ),
    );
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 12, 7))),
    );
    await settle(tester);
    for (var i = 0; i < 30; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const ValueKey('installments-line-r2')), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Cancelled'), findsWidgets);
  });

  testWidgets('Cancel the instalment cancels the row from the sheet', (
    tester,
  ) async {
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'Cancelled buy',
        rows: [rowBody('r1', 600000, due: '2026-02-20')],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: DateTime(2026, 1, 15),
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('installments-detail-adjust')));
    await tester.pumpAndSettle();
    // The sheet labels the choice with its word-table key; the event it
    // sends must be the model's own cancellation, not the label.
    await tester.tap(find.text('Cancel the instalment'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('adjust-save')));
    await settle(tester);

    final saved = await store.get('purchase', 'p1');
    final standing = InstalmentRecord(
      'p1',
      'purchase',
      saved!,
    ).standing('r1', DateTime(2026, 1, 15));
    expect(standing.cancelled, isTrue);
    expect(standing.status, 'cancelled');
    expect(standing.remaining, BigInt.zero);
    expect(find.text('Could not record the adjustment.'), findsNothing);
  });

  testWidgets('a partial payment with a fee fits a small Persian phone', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    await store.put(
      'purchase',
      'p1',
      purchaseBody(
        title: 'پالتوی زمستانی',
        rows: [rowBody('r1', 600000, due: '2026-01-10')],
        events: [
          eventBody('e1', 'r1', 'payment', '2026-01-05', amount: 200000),
          eventBody('e2', 'r1', 'fee', '2026-01-12', amount: 50000),
        ],
      ),
    );
    await tester.pumpWidget(
      app(
        InstallmentDetailPage(
          store: store,
          kind: 'purchase',
          id: 'p1',
          now: DateTime(2026, 1, 15),
        ),
        locale: const Locale('fa'),
      ),
    );
    await settle(tester);
    // What is left, what was paid and the fee are all money: on a narrow
    // screen they wrap, and nothing is clipped away. The fixture is in
    // tomans, so 450,000 rial reads as ۴۵٬۰۰۰ تومان.
    expect(tester.takeException(), isNull);
    expect(find.textContaining('۴۵٬۰۰۰'), findsWidgets);
    expect(find.textContaining('۲۰٬۰۰۰'), findsWidgets);
    expect(find.textContaining('۵٬۰۰۰'), findsWidgets);
  });

  test('an impossible date is refused, never rolled over', () {
    expect(instalmentTypedDay('2026-02-30'), isNull);
    expect(instalmentTypedDay('2026-13-01'), isNull);
    expect(instalmentTypedDay('2026-00-10'), isNull);
    expect(instalmentDay('2026-03-02'), isNotNull);
    // What a person really types still parses: one-digit month and day,
    // slashes, Persian digits.
    expect(instalmentTypedDay('2026-12-7'), DateTime(2026, 12, 7));
    expect(instalmentTypedDay('2026/12/07'), DateTime(2026, 12, 7));
    expect(instalmentTypedDay('۲۰۲۶-۱۲-۰۷'), DateTime(2026, 12, 7));
    expect(instalmentTypedDay('1899-12-31'), isNull);
    expect(instalmentTypedDay('2101-01-01'), isNull);
  });

  testWidgets('the editor refuses an impossible due date', (tester) async {
    await tester.pumpWidget(app(InstallmentEditor(store: store)));
    await settle(tester);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('installments-title')),
      'Winter coat',
    );
    await enterNexText(
      tester,
      find.byKey(const ValueKey('installments-total')),
      '1200000',
    );
    // 30 February is not a day; it must not quietly become 2 March. The
    // schedule cannot be built on it, so nothing is saved.
    final due = find.byKey(const ValueKey('installments-first-due'));
    await tester.ensureVisible(due);
    await enterNexText(tester, due, '2026-02-30');
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('installments-save'));
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // scrollUntilVisible leaves the button at the viewport's edge, where a
    // tap can fall outside the test surface; one more nudge makes certain.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await settle(tester);
    final records = await tester.runAsync(() => store.list('purchase'));
    expect(records, isEmpty);
    expect(
      find.text('Every instalment needs a valid due date.'),
      findsOneWidget,
    );
  });

  testWidgets('the stepper sets the count without a keyboard', (tester) async {
    await tester.pumpWidget(
      app(InstallmentEditor(store: store, now: DateTime(2026, 12, 7))),
    );
    await settle(tester);
    await enterNexText(
      tester,
      find.byKey(const ValueKey('installments-title')),
      'Winter coat',
    );
    await enterNexText(
      tester,
      find.byKey(const ValueKey('installments-total')),
      '1200000',
    );
    // No text field to type a count into: the stepper is the only way in,
    // so a Persian keyboard can no longer produce a count that does not
    // rebuild the schedule.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('installments-count')),
        matching: find.byType(EditableText),
      ),
      findsNothing,
    );
    final count = find.byKey(const ValueKey('installments-count-minus'));
    await tester.ensureVisible(count);
    await tester.tap(count);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('installments-save'));
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await settle(tester);
    final records = await tester.runAsync(() => store.list('purchase'));
    expect(records, hasLength(1));
    expect(records!.single.body['rows'], hasLength(3));
  });

  for (final (title, entered, stored) in [
    ('canonicalizes a Persian-digit purchase date', '۲۰۲۶/۰۱/۰۹', '2026-01-09'),
    ('preserves an empty optional purchase date', '', ''),
  ]) {
    testWidgets(title, (tester) async {
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-title')),
        'Coat',
      );
      await tester.enterText(
        find.byKey(const ValueKey('installments-total')),
        '4000',
      );
      final due = find.byKey(const ValueKey('installments-first-due'));
      await tester.ensureVisible(due);
      await tester.enterText(due, '2026-02-12');
      final calendar = find.ancestor(
        of: due,
        matching: find.byType(NexModuleDateEntry),
      );
      final calendarButton = find.descendant(
        of: calendar,
        matching: find.widgetWithIcon(
          IconButton,
          Icons.calendar_month_outlined,
        ),
      );
      // Let the focused field finish scrolling before centering its button.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(calendarButton),
        alignment: 0.4,
      );
      await tester.pumpAndSettle();
      expect(calendarButton.hitTestable(), findsOneWidget);
      await tester.tap(calendarButton.hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('14').hitTestable());
      await tester.tap(find.text('OK').hitTestable());
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(due).controller!.text, '2026-02-14');

      final scrollable = find.byType(Scrollable).first;
      final firstPaid = find.byKey(const ValueKey('installments-first-paid'));
      await tester.scrollUntilVisible(firstPaid, 220, scrollable: scrollable);
      await tester.tap(firstPaid.hitTestable());
      final details = find.byKey(
        const ValueKey('installments-purchase-details'),
      );
      await tester.scrollUntilVisible(details, 220, scrollable: scrollable);
      await tester.tap(details.hitTestable());
      await tester.pumpAndSettle();
      final date = find.byKey(const ValueKey('installments-purchase-date'));
      final save = find.byKey(const ValueKey('installments-save'));

      Future<void> saveWith(String value, double delta) async {
        await tester.scrollUntilVisible(date, delta, scrollable: scrollable);
        await tester.enterText(date, value);
        // Wait for focus and the previous validation message to settle before
        // scrolling; a built button can still be outside the tap viewport.
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(save, 220, scrollable: scrollable);
        await Scrollable.ensureVisible(tester.element(save), alignment: 0.5);
        await tester.pumpAndSettle();
        expect(save.hitTestable(), findsOneWidget);
        await tester.tap(save.hitTestable());
        await settle(tester);
      }

      await saveWith('۲۰۲۶/۰۲/۳۰', 220);
      expect(await store.list('purchase'), isEmpty);
      expect(
        find.text('Enter a valid purchase date or leave it blank.'),
        findsOneWidget,
      );
      await saveWith(entered, -220);

      final record = (await store.list('purchase')).single.body;
      expect(record['purchaseDate'], stored);
      expect(notebookRows(record['rows']).first['due'], '2026-02-14');
      expect(
        notebookRows(record['events']).single['day'],
        stored.isEmpty ? '2026-01-15' : stored,
      );
    });
  }
}
