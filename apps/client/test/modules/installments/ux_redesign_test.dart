import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/editor.dart';
import 'package:nex_client/modules/installments/editor_widgets.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/irr_unit.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/privacy.dart';
import 'package:nex_client/modules/installments/settings.dart';
import 'package:nex_client/modules/installments/statement_editor.dart';
import 'package:nex_client/modules/installments/widgets.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/platform/nex_services.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';
import 'fixtures.dart';

/// Regression tests for the My Installments UX redesign: the draft offer,
/// the provider picker, module settings, the one-hero dashboard with its
/// filter sheet, the count stepper and rule row, the payment wording, and
/// the accordion schedule preview.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;

  setUp(() async {
    h = await NexTestHarness.create(name: 'inst_ux_');
    store = NexModuleStore(h.services, 'installments');
  });
  tearDown(() => h.dispose());

  Widget app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: nexLightTheme(),
    home: home,
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openNewPurchase(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('installments-add')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('installments-add-purchase')));
    await settle(tester);
  }

  testWidgets('new forms wait for the currency preference before input', (
    tester,
  ) async {
    await saveInstalmentSettings(
      store,
      const InstalmentSettings(irrUnit: IrrUnit.rial),
    );
    for (final purchase in [true, false]) {
      final ready = Completer<void>();
      final delayed = _DelayedSettingsStore(h.services, ready.future);
      final total = find.byKey(
        ValueKey(purchase ? 'installments-total' : 'statement-total'),
      );
      await tester.pumpWidget(
        app(
          purchase
              ? InstallmentEditor(store: delayed)
              : StatementEditor(store: delayed),
        ),
      );
      await tester.pump();
      expect(total, findsNothing);
      ready.complete();
      await settle(tester);
      expect(tester.widget<TextField>(total).decoration?.suffixText, 'Rial');
      await tester.enterText(total, '1250');
      expect(tester.widget<TextField>(total).controller!.text, '1,250');
    }
  });

  testWidgets('a named provider filters its own records', (tester) async {
    await saveInstalmentSettings(
      store,
      const InstalmentSettings(
        providers: [InstalmentCustomProvider(id: 'market', name: 'Market New')],
      ),
    );
    for (final (id, provider, name) in [
      ('r1', 'market', 'Market Old'),
      ('r2', '', 'Local shop'),
    ]) {
      await store.put('purchase', id, {
        ...purchaseBody(
          title: id,
          provider: 'other',
          rows: [rowBody(id, 100000, due: '2026-01-16')],
        ),
        'providerName': name,
        if (provider.isNotEmpty) 'providerId': provider,
      });
    }
    await tester.pumpWidget(
      app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
    );
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('installments-filters')));
    await settle(tester);
    final managed = find.byKey(
      const ValueKey('installments-filter-provider-custom:market'),
    );
    expect(find.text('Market New'), findsOneWidget);
    expect(
      find.byKey(
        const ValueKey('installments-filter-provider-name:local shop'),
      ),
      findsOneWidget,
    );
    await tester.tap(managed.hitTestable());
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.byKey(const ValueKey('installments-line-r1')), findsOneWidget);
    expect(find.byKey(const ValueKey('installments-line-r2')), findsNothing);
  });

  group('drafts', () {
    for (final kind in ['purchase', 'statement']) {
      testWidgets('$kind calendar display does not create a draft', (
        tester,
      ) async {
        final solar = ValueNotifier(true);
        addTearDown(solar.dispose);
        final today = DateTime(2026, 12, 5);
        final purchase = kind == 'purchase';
        final date = find.byKey(
          ValueKey(purchase ? 'installments-first-due' : 'statement-date'),
        );
        final dateKey = purchase ? 'firstDue' : 'date';

        Future<void> open() async {
          await tester.pumpWidget(
            app(
              ValueListenableBuilder(
                valueListenable: solar,
                child: purchase
                    ? InstallmentEditor(store: store, now: today)
                    : StatementEditor(store: store, now: today),
                builder: (_, value, child) =>
                    NexModuleCalendar(solar: value, child: child!),
              ),
            ),
          );
          await settle(tester);
          await tester.scrollUntilVisible(
            date,
            160,
            scrollable: find.byType(Scrollable).first,
          );
        }

        Future<void> close() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await settle(tester);
        }

        String text() => tester.widget<TextField>(date).controller!.text;

        await open();
        expect(text(), '1405/09/14');
        solar.value = false;
        await settle(tester);
        expect(text(), '2026-12-05');
        solar.value = true;
        await settle(tester);
        expect(text(), '1405/09/14');
        await close();
        expect(await store.get('draft', '$kind:new'), isNull);

        await open();
        await tester.enterText(date, '۱۴۰۵.۰۹.۱۵');
        await tester.pump();
        expect(text(), '۱۴۰۵.۰۹.۱۵');
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(tester);
        expect(text(), '1405/09/15');
        solar.value = false;
        await settle(tester);
        expect(text(), '2026-12-06');
        await close();
        final draft = (await store.get('draft', '$kind:new'))!;
        expect(draft['fields'], containsPair(dateKey, '2026-12-06'));
      });
    }

    testWidgets('with no draft the editor opens directly', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await openNewPurchase(tester);
      expect(
        find.byKey(const ValueKey('installments-draft-continue')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('installments-title')), findsOneWidget);
    });

    testWidgets('an unsaved draft is offered, and continuing restores it', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      // Leave a draft behind: type a title, then back out of the editor.
      await openNewPurchase(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-title')),
        'Winter coat',
      );
      await settle(tester);
      await tester.pageBack();
      await settle(tester);
      // Opening "New credit purchase" again offers the draft, never applies
      // it silently.
      await openNewPurchase(tester);
      expect(find.text('You started a credit purchase'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('installments-draft-continue')),
      );
      await settle(tester);
      expect(
        nexInputController(
          tester,
          find.byKey(const ValueKey('installments-title')),
        ).text,
        'Winter coat',
      );
    });

    testWidgets('an unfinished statement offers continue or a fresh form', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      Future<void> addStatement() async {
        await tester.tap(find.byKey(const ValueKey('installments-add')));
        await settle(tester);
        await tester.tap(
          find.byKey(const ValueKey('installments-add-statement')),
        );
        await settle(tester);
      }

      final title = find.byKey(const ValueKey('statement-title'));
      await addStatement();
      await enterNexText(tester, title, 'December bill');
      await tester.pageBack();
      await settle(tester);
      expect(await store.get('draft', 'statement:new'), isNotNull);

      await addStatement();
      expect(title, findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('installments-draft-continue')),
      );
      await settle(tester);
      expect(nexInputController(tester, title).text, 'December bill');
      await tester.pageBack();
      await settle(tester);

      await addStatement();
      await tester.tap(find.byKey(const ValueKey('installments-draft-fresh')));
      await settle(tester);
      expect(find.text('Discard the draft?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('installments-draft-discard')),
      );
      await settle(tester);
      expect(nexInputController(tester, title).text, isEmpty);
      expect(await store.get('draft', 'statement:new'), isNull);
    });

    testWidgets('discarding confirms, clears, and never comes back', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await openNewPurchase(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-title')),
        'Winter coat',
      );
      await settle(tester);
      await tester.pageBack();
      await settle(tester);

      await openNewPurchase(tester);
      await tester.tap(find.byKey(const ValueKey('installments-draft-fresh')));
      await settle(tester);
      // Discarding is confirmed before it happens; the confirmation says
      // what is kept.
      expect(find.text('Discard the draft?'), findsOneWidget);
      expect(find.textContaining('payments and reminders'), findsOneWidget);
      await tester.tap(find.text('Close').hitTestable());
      await settle(tester);
      // Cancelling the confirmation keeps the editor closed and the draft
      // intact: the chooser can be answered again.
      expect(find.byKey(const ValueKey('installments-title')), findsNothing);
      // Dismiss the chooser; the draft is still there to offer.
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-add')));
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-add-purchase')));
      await settle(tester);
      expect(
        find.byKey(const ValueKey('installments-draft-fresh')),
        findsOneWidget,
      );

      // Now really discard it.
      await tester.tap(find.byKey(const ValueKey('installments-draft-fresh')));
      await settle(tester);
      await tester.tap(
        find.byKey(const ValueKey('installments-draft-discard')),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('installments-title')), findsOneWidget);
      // A fresh form must not restore the discarded values later.
      await tester.pageBack();
      await settle(tester);
      await openNewPurchase(tester);
      expect(
        find.byKey(const ValueKey('installments-draft-continue')),
        findsNothing,
      );
      expect(
        nexInputController(
          tester,
          find.byKey(const ValueKey('installments-title')),
        ).text,
        '',
      );
    });

    testWidgets(
      'restored draft offers in-form Start fresh without silently discarding',
      (tester) async {
        await store.put(
          'purchase',
          'p1',
          purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
        );
        await tester.pumpWidget(
          app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
        );
        await settle(tester);

        // Create and save a draft, then reopen via "Continue draft".
        await openNewPurchase(tester);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('installments-title')),
          'Winter coat',
        );
        await settle(tester);
        await tester.pageBack();
        await settle(tester);

        await openNewPurchase(tester);
        await tester.tap(
          find.byKey(const ValueKey('installments-draft-continue')),
        );
        await settle(tester);

        expect(
          find.byKey(const ValueKey('installments-draft-banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('installments-start-fresh')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('installments-editor-menu')),
          findsOneWidget,
        );

        // Tapping Start fresh asks for confirmation; cancelling keeps both
        // the form values and the saved draft intact.
        await tester.tap(
          find.byKey(const ValueKey('installments-start-fresh')),
        );
        await settle(tester);
        expect(find.text('Discard the draft?'), findsOneWidget);
        await tester.tap(find.text('Close').hitTestable());
        await settle(tester);
        expect(
          nexInputController(
            tester,
            find.byKey(const ValueKey('installments-title')),
          ).text,
          'Winter coat',
        );
        expect(await store.get('draft', 'purchase:new'), isNotNull);

        // Confirming Start fresh clears the draft and resets the form cleanly.
        await tester.tap(
          find.byKey(const ValueKey('installments-start-fresh')),
        );
        await settle(tester);
        await tester.tap(
          find.byKey(const ValueKey('installments-editor-draft-discard')),
        );
        await settle(tester);

        expect(
          find.byKey(const ValueKey('installments-draft-banner')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('installments-editor-menu')),
          findsNothing,
        );
        expect(
          nexInputController(
            tester,
            find.byKey(const ValueKey('installments-title')),
          ).text,
          '',
        );

        // Leaving immediately writes no empty draft behind.
        await tester.pageBack();
        await settle(tester);
        await openNewPurchase(tester);
        expect(
          find.byKey(const ValueKey('installments-draft-continue')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'typing in a blank purchase form enables AppBar Start fresh menu action',
      (tester) async {
        await tester.pumpWidget(
          app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
        );
        await settle(tester);
        expect(
          find.byKey(const ValueKey('installments-editor-menu')),
          findsNothing,
        );
        await enterNexText(
          tester,
          find.byKey(const ValueKey('installments-title')),
          'New laptop',
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey('installments-editor-menu')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey('installments-editor-menu')),
        );
        await settle(tester);
        await tester.tap(find.text('Start fresh'));
        await settle(tester);
        expect(find.text('Discard the draft?'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('installments-editor-draft-discard')),
        );
        await settle(tester);
        expect(
          nexInputController(
            tester,
            find.byKey(const ValueKey('installments-title')),
          ).text,
          '',
        );
      },
    );
  });

  group('the provider picker', () {
    testWidgets('a compact row replaces the full-width segmented bar', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      expect(
        find.byKey(const ValueKey('installments-provider')),
        findsOneWidget,
      );
      // Only the chosen provider's name shows; the bar of all four is gone.
      expect(find.text('DigiPay'), findsOneWidget);
      expect(find.text('SnappPay'), findsNothing);
      expect(find.text('TorobPay'), findsNothing);
      expect(find.text('Other provider'), findsNothing);
    });

    testWidgets('the sheet offers built-ins and managed providers, and saves '
        'a managed choice with its name', (tester) async {
      await saveInstalmentSettings(
        store,
        const InstalmentSettings(
          providers: [InstalmentCustomProvider(id: 'c1', name: 'Aland')],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-provider')));
      await settle(tester);
      expect(find.text('SnappPay'), findsWidgets);
      expect(find.text('DigiPay'), findsWidgets);
      expect(find.text('TorobPay'), findsWidgets);
      expect(find.text('Aland'), findsWidgets);
      expect(find.text('Other provider'), findsWidgets);
      await tester.tap(find.text('Aland').last);
      await settle(tester);
      expect(find.text('Aland'), findsOneWidget);

      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-title')),
        'Coat',
      );
      await tester.enterText(
        find.byKey(const ValueKey('installments-total')),
        '400,000',
      );
      final save = find.byKey(const ValueKey('installments-save'));
      await tester.scrollUntilVisible(
        save,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save.hitTestable());
      await settle(tester);
      final record = InstalmentRecord.fromRecord(
        (await store.list('purchase')).single,
      );
      // The record keeps the built-in provider ids and carries its own copy
      // of the name, so the entry can be renamed or removed without
      // rewriting history.
      expect(record.provider, 'other');
      expect(record.providerName, 'Aland');
      expect(record.providerId, 'c1');
    });

    testWidgets("'Other provider' reveals a name field and saves it", (
      tester,
    ) async {
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-provider')));
      await settle(tester);
      await tester.tap(find.text('Other provider'));
      await settle(tester);
      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-provider-name')),
        'MyShop',
      );
      await tester.tap(find.byKey(const ValueKey('installments-provider-ok')));
      await settle(tester);
      expect(find.text('MyShop'), findsOneWidget);

      await enterNexText(
        tester,
        find.byKey(const ValueKey('installments-title')),
        'Coat',
      );
      await tester.enterText(
        find.byKey(const ValueKey('installments-total')),
        '400,000',
      );
      final save = find.byKey(const ValueKey('installments-save'));
      await tester.scrollUntilVisible(
        save,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save.hitTestable());
      await settle(tester);
      final record = InstalmentRecord.fromRecord(
        (await store.list('purchase')).single,
      );
      expect(record.provider, 'other');
      expect(record.providerName, 'MyShop');
      expect(record.providerId, isEmpty);
    });

    testWidgets('the name is preserved in drafts and restored on edit', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          rows: [rowBody('r1', 100000, due: '2026-02-01')],
          provider: 'other',
        ),
      );
      final body = await store.get('purchase', 'p1');
      body!['providerName'] = 'Aland';
      body['providerId'] = 'c1';
      await store.put('purchase', 'p1', body);
      // Edit: the row shows the saved name.
      await tester.pumpWidget(
        app(
          InstallmentEditor(
            store: store,
            existing: InstalmentRecord.fromRecord(
              (await store.list('purchase')).single,
            ),
            now: DateTime(2026, 1, 15),
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Aland'), findsOneWidget);
    });

    testWidgets('statements reuse the same picker', (tester) async {
      await tester.pumpWidget(app(StatementEditor(store: store)));
      await settle(tester);
      expect(find.byKey(const ValueKey('statement-provider')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('statement-provider')));
      await settle(tester);
      expect(find.text('SnappPay'), findsOneWidget);
      expect(find.text('TorobPay'), findsOneWidget);
      expect(find.text('Other provider'), findsOneWidget);
    });

    testWidgets('the custom name shows on the dashboard and the detail page', (
      tester,
    ) async {
      final body = purchaseBody(
        title: 'Coat',
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        provider: 'other',
      );
      body['providerName'] = 'Aland';
      await store.put('purchase', 'p1', body);
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      expect(find.text('Aland'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-line-r1')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('installments-line-r1')));
      await settle(tester);
      expect(find.text('Aland'), findsWidgets);
    });
  });

  group('module settings', () {
    testWidgets('the unit choice sets what a new form says, without '
        'converting any saved amount', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-settings')));
      await settle(tester);
      expect(find.text('Settings'), findsOneWidget);
      await tester.tap(find.text('Rial').hitTestable());
      await settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);

      // A new form says its money in rials.
      await openNewPurchase(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('installments-total')))
            .decoration!
            .suffixText,
        'Rial',
      );

      // The saved record is untouched: still the same whole rials, still
      // its own unit.
      final record = InstalmentRecord.fromRecord(
        (await store.list('purchase')).single,
      );
      expect(record.total, BigInt.from(100000));
      expect(record.unit, 'toman');
    });

    testWidgets('the summary follows the unit preference', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 100000, due: '2026-02-01')]),
      );
      await saveInstalmentSettings(
        store,
        const InstalmentSettings().withUnit(IrrUnit.rial),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      // The summary follows the preference and says rials; the next
      // payment itself stays in its record's own unit. 100,000 rial is
      // 10,000 toman — the two lines prove nothing was multiplied or
      // divided.
      expect(find.textContaining('100,000'), findsWidgets);
      expect(find.text('10,000 tomans'), findsWidgets);
    });

    testWidgets('an existing draft keeps its unit', (tester) async {
      await saveInstalmentSettings(
        store,
        const InstalmentSettings().withUnit(IrrUnit.rial),
      );
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('installments-total')))
            .decoration!
            .suffixText,
        'Rial',
      );
    });

    testWidgets('an unused provider can be removed; one with history cannot', (
      tester,
    ) async {
      await saveInstalmentSettings(
        store,
        const InstalmentSettings(
          providers: [
            InstalmentCustomProvider(id: 'c1', name: 'Aland'),
            InstalmentCustomProvider(id: 'c2', name: 'Divar'),
          ],
        ),
      );
      final body = purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        provider: 'other',
      );
      body['providerName'] = 'Aland';
      body['providerId'] = 'c1';
      await store.put('purchase', 'p1', body);
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-settings')));
      await settle(tester);
      expect(find.text('Aland'), findsWidgets);
      expect(find.text('Divar'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('installments-managed-remove-c1')),
        findsOneWidget,
      );
      // A provider with history stays: its delete button is disabled.
      expect(
        tester
            .widget<IconButton>(
              find.byKey(const ValueKey('installments-managed-remove-c1')),
            )
            .onPressed,
        isNull,
      );
      expect(find.textContaining('it stays in their history'), findsOneWidget);
      // An unused one is removed.
      await tester.tap(
        find.byKey(const ValueKey('installments-managed-remove-c2')),
      );
      await settle(tester);
      expect(find.text('Divar'), findsNothing);
      // The record keeps its own name either way.
      final record = InstalmentRecord.fromRecord(
        (await store.list('purchase')).single,
      );
      expect(record.providerName, 'Aland');
      expect(record.providerId, 'c1');
    });

    test(
      'settings read back the same, and a broken record means defaults',
      () async {
        expect(await readInstalmentSettings(store), const InstalmentSettings());
        await saveInstalmentSettings(
          store,
          const InstalmentSettings(
            providers: [InstalmentCustomProvider(id: 'c1', name: 'Aland')],
          ),
        );
        final read = await readInstalmentSettings(store);
        expect(read.providers.single.name, 'Aland');
        await store.put('settings', 'settings', {'v': 1, 'irrUnit': 42});
        expect(await readInstalmentSettings(store), const InstalmentSettings());
      },
    );

    test('a provider id is in use only when a record points at it', () async {
      expect(await instalmentProviderInUse(store, 'c1'), isFalse);
      final body = purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-01')],
        provider: 'other',
      );
      body['providerId'] = 'c1';
      await store.put('purchase', 'p1', body);
      expect(await instalmentProviderInUse(store, 'c1'), isTrue);
      expect(await instalmentProviderInUse(store, 'c2'), isFalse);
    });
  });

  group('the dashboard', () {
    testWidgets('leads with the next payment and one summary', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          provider: 'digipay',
          title: 'Coat',
          rows: [rowBody('r1', 600000, due: '2026-01-17')],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      // The hero is the next payment: what it is, when, and how much.
      expect(find.text('Next payment'), findsOneWidget);
      expect(find.textContaining('Coat · 1/1'), findsWidgets);
      expect(find.textContaining('60,000'), findsWidgets);
      // One summary, not a second card of repeated totals.
      expect(find.text('Total remaining'), findsOneWidget);
      expect(find.text('At a glance'), findsNothing);
      expect(find.text('This month'), findsNothing);
      // The permanent filter bars are gone; one entry point remains.
      expect(find.text('Provider'), findsNothing);
      expect(find.text('Status'), findsNothing);
      expect(
        find.byKey(const ValueKey('installments-filters')),
        findsOneWidget,
      );
    });

    testWidgets('aggregate amounts follow the dashboard currency setting', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1400);
      addTearDown(tester.view.reset);
      for (final (id, unit, amount) in [
        ('a', 'toman', 100000),
        ('b', 'rial', 200000),
      ]) {
        await store.put('purchase', id, {
          ...purchaseBody(
            title: id,
            rows: [rowBody(id, amount, due: '2026-01-10')],
          ),
          'unit': unit,
        });
      }
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      for (final (unit, expected) in [
        (IrrUnit.toman, '30,000 tomans'),
        (IrrUnit.rial, '300,000 rials'),
      ]) {
        await saveInstalmentSettings(store, InstalmentSettings(irrUnit: unit));
        await settle(tester);
        final hero = tester.widget<NexModuleHero>(find.byType(NexModuleHero));
        expect(hero.chips, contains('Overdue: $expected'));
        expect(
          tester
              .widget<InstalmentDayHeading>(find.byType(InstalmentDayHeading))
              .amount,
          expected,
        );
      }
    });

    testWidgets('large totals keep their exact value in the selected unit', (
      tester,
    ) async {
      final total = BigInt.parse('10000000000000000001');
      await tester.pumpWidget(
        app(
          Builder(
            builder: (context) => Column(
              children: [
                Text(instalmentMoney(context, total, 'rial')),
                Text(instalmentMoney(context, total, 'toman')),
              ],
            ),
          ),
        ),
      );
      expect(find.text('10,000,000,000,000,000,001 rials'), findsOneWidget);
      expect(find.text('1,000,000,000,000,000,000.1 tomans'), findsOneWidget);
    });

    testWidgets('filters live in one sheet, as removable chips', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          provider: 'digipay',
          title: 'Coat',
          rows: [rowBody('r1', 600000, due: '2026-01-17')],
        ),
      );
      await store.put(
        'purchase',
        'p2',
        purchaseBody(
          id: 'p2',
          title: 'Phone',
          provider: 'torobpay',
          rows: [rowBody('r2', 500000, due: '2026-02-20')],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('installments-filters')));
      await settle(tester);
      expect(find.text('Filters'), findsWidgets);
      expect(find.text('Reset'), findsOneWidget);
      // Choose DigiPay inside the sheet.
      await tester.tap(
        find.descendant(
          of: find.byType(NexAdaptiveSegments<String>),
          matching: find.text('DigiPay'),
        ),
      );
      await settle(tester);
      await tester.tapAt(const Offset(20, 20));
      await settle(tester);
      // A removable chip shows the active filter; the TorobPay row is gone.
      expect(
        find.byKey(const ValueKey('installments-filter-chip-provider')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('installments-line-r2')), findsNothing);
      expect(
        find.byKey(const ValueKey('installments-line-r1')),
        findsOneWidget,
      );
      // Removing the chip means its delete mark, not the chip's own body.
      await tester.tap(
        find
            .descendant(
              of: find.byKey(
                const ValueKey('installments-filter-chip-provider'),
              ),
              matching: find.byType(Icon),
            )
            .first,
      );
      await settle(tester);
      expect(
        find.byKey(const ValueKey('installments-filter-chip-provider')),
        findsNothing,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-line-r2')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey('installments-line-r2')),
        findsOneWidget,
      );
    });

    testWidgets('a paid row shows what was actually paid, labelled', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Coat',
          rows: [rowBody('r1', 600000, due: '2026-01-17')],
          events: [
            eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 600000),
          ],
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
      // The amount actually recorded, clearly labelled — never the face
      // value, never a bare zero.
      expect(find.textContaining('Paid: 60,000'), findsOneWidget);
    });

    testWidgets('a row closed by a reduction says so, without inventing '
        'a payment', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Coat',
          rows: [rowBody('r1', 600000, due: '2026-01-17')],
          events: [
            eventBody('e1', 'r1', 'reduction', '2026-01-10', amount: 600000),
          ],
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
      expect(find.textContaining('Reduced: 60,000'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NexShelfHeading),
          matching: find.text('Reduced'),
        ),
        findsOneWidget,
      );
      expect(find.text('Paid'), findsNothing);
      expect(find.textContaining('Paid: 60,000'), findsNothing);
    });

    testWidgets('overdue, paid and cancelled stay distinguishable', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Old coat',
          total: 1800000,
          rows: [
            rowBody('r1', 600000, due: '2026-01-05'),
            rowBody('r2', 600000, due: '2026-01-06'),
            rowBody('r3', 600000, due: '2026-01-07'),
          ],
          events: [
            eventBody('e1', 'r2', 'payment', '2026-01-10', amount: 600000),
            eventBody('e2', 'r3', 'cancel', '2026-01-10'),
          ],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      expect(find.text('Overdue'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-line-r2')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Paid'), findsWidgets);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-line-r3')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Cancelled'), findsWidgets);
      // A cancelled row has no amount to show: the status chip says what
      // happened, and a bare zero would read like a mistake.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('installments-line-r3')),
          matching: find.textContaining('0 tomans'),
        ),
        findsNothing,
      );
    });

    testWidgets('a day of paid rows says what was paid', (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Two paid',
          rows: [
            rowBody('r1', 600000, due: '2026-01-10'),
            rowBody('r2', 600000, due: '2026-01-10'),
          ],
          events: [
            eventBody('e1', 'r1', 'payment', '2026-01-10', amount: 600000),
            eventBody('e2', 'r2', 'payment', '2026-01-10', amount: 600000),
          ],
        ),
      );
      await tester.pumpWidget(
        app(InstallmentsHome(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      final heading = find.byType(InstalmentDayHeading);
      await tester.scrollUntilVisible(
        heading,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      final widget = tester.widget<InstalmentDayHeading>(heading);
      expect(widget.count, 2);
      expect(widget.amount, contains('120,000'));
      expect(widget.amount, isNot('0 tomans'));
    });

    testWidgets('Persian dashboard and editor fit a narrow phone', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'پالتوی زمستانی',
          rows: [
            rowBody('r1', 600000, due: '2026-01-17', deadline: '2026-01-20'),
          ],
        ),
      );
      await tester.pumpWidget(
        app(
          InstallmentsHome(store: store, now: DateTime(2026, 1, 15)),
          locale: const Locale('fa'),
        ),
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('اقساط من'), findsOneWidget);
      expect(find.text('قسط بعدی'), findsOneWidget);
      // The deadline stays its own line, distinct from the due date.
      expect(find.textContaining('مهلت'), findsWidgets);
    });

    testWidgets('hiding amounts covers the redesigned summary too', (
      tester,
    ) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(rows: [rowBody('r1', 600000, due: '2026-01-17')]),
      );
      await tester.pumpWidget(
        app(
          InstallmentPrivacy(
            child: InstallmentsHome(store: store, now: DateTime(2026, 1, 15)),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.byType(InstallmentPrivacyButton));
      await settle(tester);
      expect(find.text('••••'), findsWidgets);
      expect(find.textContaining('600,000'), findsNothing);
    });
  });

  group('count and schedule rule', () {
    testWidgets('the stepper steps, stops at the limits, and the rule says '
        'what it means', (tester) async {
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      final minus = find.byKey(const ValueKey('installments-count-minus'));
      final plus = find.byKey(const ValueKey('installments-count-plus'));
      await tester.tap(plus);
      await settle(tester);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('installments-count')))
            .data,
        '5',
      );
      await tester.tap(minus);
      await tester.pump();
      await tester.tap(minus);
      await tester.pump();
      await tester.tap(minus);
      await tester.pump();
      await tester.tap(minus);
      await settle(tester);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('installments-count')))
            .data,
        '1',
      );
      expect(tester.widget<IconButton>(minus).onPressed, isNull);
      // The two rules say what they do, and "Manual table" is not offered
      // as a third automatic rule.
      expect(find.text('Same day each month'), findsOneWidget);
      expect(find.text('End of each Jalali month'), findsOneWidget);
      expect(find.text('Manual table'), findsNothing);
      expect(
        find.textContaining('The first instalment is due on the date above'),
        findsOneWidget,
      );
    });

    testWidgets('an existing manual schedule is kept exactly as saved', (
      tester,
    ) async {
      final body = purchaseBody(
        title: 'Hand-made',
        total: 400000,
        rows: [
          rowBody('r1', 100000, due: '2026-02-02'),
          rowBody('r2', 300000, due: '2026-03-09'),
        ],
        scheduleMode: 'manual',
      );
      await store.put('purchase', 'p1', body);
      await tester.pumpWidget(
        app(
          InstallmentEditor(
            store: store,
            existing: InstalmentRecord('p1', 'purchase', body),
            now: DateTime(2026, 1, 15),
          ),
        ),
      );
      await settle(tester);
      expect(find.textContaining('entered by hand'), findsOneWidget);
      final save = find.byKey(const ValueKey('installments-save'));
      await tester.scrollUntilVisible(
        save,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(save.hitTestable());
      await settle(tester);
      final saved = InstalmentRecord.fromRecord(
        (await store.list('purchase')).single,
      );
      expect(saved.scheduleMode, 'manual');
      expect(saved.rows, hasLength(2));
      expect(saved.rows.first.due, DateTime(2026, 2, 2));
      expect(saved.rows.last.amountRial, BigInt.from(300000));
    });
  });

  group('payment wording', () {
    testWidgets('the upfront payment and first-paid switches say what they '
        'mean', (tester) async {
      await tester.pumpWidget(
        app(InstallmentEditor(store: store, now: DateTime(2026, 1, 15))),
      );
      await settle(tester);
      expect(find.text('Separate upfront payment'), findsOneWidget);
      expect(
        find.textContaining('only the remainder is split'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text("I've paid the first instalment"),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text("I've paid the first instalment"), findsOneWidget);
      expect(find.text('Outside the table'), findsNothing);
      expect(find.text('First instalment paid at purchase'), findsNothing);
    });

    testWidgets('the Persian words say the same', (tester) async {
      await tester.pumpWidget(
        app(
          InstallmentEditor(store: store, now: DateTime(2026, 1, 15)),
          locale: const Locale('fa'),
        ),
      );
      await settle(tester);
      expect(find.text('پیش‌پرداخت جداگانه'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('قسط اول را پرداخت کرده‌ام'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('قسط اول را پرداخت کرده‌ام'), findsOneWidget);
      expect(find.textContaining('دو بار حساب می‌شود'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the schedule preview', () {
    Future<void> buildSchedulePreview(WidgetTester tester) async {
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
        '600,000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('installments-first-due')),
        '2026-02-01',
      );
      await settle(tester);
    }

    testWidgets('rows collapse into summaries and open to edit', (
      tester,
    ) async {
      await buildSchedulePreview(tester);
      await tester.scrollUntilVisible(
        find.text('Instalment 1'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      // Collapsed: the number, the amount and the due date are on the row,
      // and the editing fields are not.
      expect(find.text('Instalment 1'), findsOneWidget);
      expect(find.text('Instalment 4'), findsOneWidget);
      expect(find.text('Instalment amount'), findsNothing);
      expect(find.text('Payment deadline'), findsNothing);
      await tester.tap(find.text('Instalment 1').hitTestable());
      await settle(tester);
      expect(find.text('Instalment amount'), findsOneWidget);
      expect(find.text('Due date'), findsOneWidget);
      expect(find.text('Payment deadline (optional)'), findsOneWidget);
    });

    testWidgets('schedule totals fit 320dp at 1.6x Persian text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final body = purchaseBody(
        total: 8876543210123450,
        rows: [rowBody('large', 8876543210123450, due: '2026-02-15')],
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.6)),
            child: child!,
          ),
          home: InstallmentEditor(
            store: store,
            existing: InstalmentRecord('p', 'purchase', body),
          ),
        ),
      );
      await settle(tester);
      final summary = find.byType(ScheduleSummary);
      await tester.scrollUntilVisible(
        summary,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      final context = tester.element(summary);
      expect(Directionality.of(context), TextDirection.rtl);
      expect(MediaQuery.textScalerOf(context).scale(10), 16);
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: summary,
          matching: find.textContaining('۸۸۷٬۶۵۴٬۳۲۱٬۰۱۲٬۳۴۵'),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('the collapsed rows fit a narrow Persian phone', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      final body = purchaseBody(
        title: 'پالتوی زمستانی',
        total: 12500000,
        rows: [
          rowBody('r1', 3125000, due: '2026-01-17', deadline: '2026-01-20'),
          rowBody('r2', 3125000, due: '2026-02-17'),
          rowBody('r3', 3125000, due: '2026-03-17'),
          rowBody('r4', 3125000, due: '2026-04-17'),
        ],
      );
      await store.put('purchase', 'p1', body);
      await tester.pumpWidget(
        app(
          InstallmentEditor(
            store: store,
            existing: InstalmentRecord('p1', 'purchase', body),
            now: DateTime(2026, 1, 15),
          ),
          locale: const Locale('fa'),
        ),
      );
      await settle(tester);
      // Every collapsed row carries its whole amount and its day: on a
      // narrow phone they flow onto their own line, and nothing clips.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('installments-add-row')),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('۳۱۲٬۵۰۰'), findsNWidgets(4));
      // Expanding a row keeps its editing fields whole on the same screen.
      final firstRow = find.text('قسط ۱');
      await tester.scrollUntilVisible(
        firstRow,
        -160,
        scrollable: find.byType(Scrollable).first,
      );
      await settle(tester);
      await tester.tap(firstRow.hitTestable());
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('مبلغ قسط'), findsOneWidget);
    });

    testWidgets(
      'the dashboard holds its sums at large text on a narrow phone',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(320, 568);
        addTearDown(tester.view.reset);
        await store.put(
          'purchase',
          'p1',
          purchaseBody(
            title: 'پالتوی زمستانی',
            total: 12500000,
            rows: [
              rowBody('r1', 6250000, due: '2026-01-17'),
              rowBody('r2', 6250000, due: '2026-02-17'),
            ],
          ),
        );
        await store.put(
          'purchase',
          'p2',
          purchaseBody(
            title: 'کفش ورزشی',
            total: 7500000,
            rows: [rowBody('r3', 7500000, due: '2026-01-17')],
          ),
        );
        await tester.pumpWidget(
          app(
            InstallmentsHome(store: store, now: DateTime(2026, 1, 15)),
            locale: const Locale('fa'),
          ),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        // The day that carries both payments says its whole sum once:
        // 6,250,000 + 7,500,000 rial reads as 1,375,000 tomans. It sits
        // below the fold of a small screen, so scroll down to it.
        final dayHeading = find.textContaining('۲ پرداخت');
        await tester.scrollUntilVisible(
          dayHeading,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(dayHeading, findsOneWidget);
        expect(find.textContaining('۱٬۳۷۵٬۰۰۰'), findsOneWidget);
      },
    );

    testWidgets('editing a row never regenerates the schedule', (tester) async {
      await buildSchedulePreview(tester);
      final scrollable = find.byType(Scrollable).first;
      final firstRow = find.text('Instalment 1');
      await tester.scrollUntilVisible(firstRow, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(firstRow.hitTestable());
      await settle(tester);
      // Change a row's due date by hand.
      final rowFields = find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Due date',
      );
      await tester.enterText(rowFields.first, '2026-02-11');
      await settle(tester);
      // A count change must not wipe the hand-edited rows: the schedule is
      // still the four rows that were there.
      final count = find.byKey(const ValueKey('installments-count-plus'));
      await tester.scrollUntilVisible(count, -200, scrollable: scrollable);
      await tester.tap(count);
      await settle(tester);
      await tester.scrollUntilVisible(firstRow, 200, scrollable: scrollable);
      expect(find.text('Instalment 5'), findsNothing);
      final saved = await store.list('purchase');
      expect(saved, isEmpty);
      // Regenerating is the one path that may replace hand edits, and it
      // says so first.
      final regenerate = find.byKey(const ValueKey('installments-rebuild'));
      await tester.ensureVisible(regenerate);
      await tester.tap(regenerate);
      await settle(tester);
      expect(find.text('Regenerate the schedule?'), findsOneWidget);
      await tester.tap(find.text('Close').hitTestable());
      await settle(tester);
      expect(find.text('Regenerate the schedule?'), findsNothing);
      await tester.scrollUntilVisible(firstRow, 200, scrollable: scrollable);
      expect(find.text('Instalment 5'), findsNothing);
      // Confirmed, it does rebuild — from the settings above.
      await tester.ensureVisible(regenerate);
      await tester.tap(regenerate);
      await settle(tester);
      await tester.tap(
        find.byKey(const ValueKey('installments-regenerate-ok')).hitTestable(),
      );
      await settle(tester);
      expect(find.text('Instalment 5'), findsOneWidget);
    });

    testWidgets('month-end shows the first month and previews its last day', (
      tester,
    ) async {
      await buildSchedulePreview(tester);
      final anchor = nexGregorianDate(1405, 3, 14);
      final due = find.byKey(const ValueKey('installments-first-due'));
      await tester.ensureVisible(due);
      await tester.enterText(due, instalmentDayKey(anchor));
      final rule = find.text('End of each Jalali month');
      await tester.ensureVisible(rule);
      await tester.tap(rule.hitTestable());
      await settle(tester);
      expect(find.text('Date in the first Jalali month'), findsOneWidget);
      expect(find.textContaining('moves to the last day'), findsOneWidget);
      final first = find.text('Instalment 1');
      await tester.ensureVisible(first);
      final context = tester.element(first);
      expect(
        find.text(nexModuleDateLabel(context, nexGregorianDate(1405, 3, 31))),
        findsOneWidget,
      );
    });

    for (final restored in [false, true]) {
      testWidgets('protects ${restored ? 'restored' : 'saved'} schedule rows', (
        tester,
      ) async {
        final body = purchaseBody(
          title: 'Coat',
          total: 600000,
          rows: [
            rowBody('r1', 100000, due: '2026-02-02', deadline: '2026-02-08'),
            rowBody('r2', 500000, due: '2026-03-09'),
          ],
        );
        if (restored) {
          final total = NexMoneyController(text: '60,000');
          final draft = NexModuleFormDraft(
            store,
            'purchase:new',
            instalmentNewPurchaseBase,
            {'total': total},
            () => {
              'title': 'Coat',
              'unit': 'toman',
              'count': '2',
              'firstDue': '2026-02-02',
              'rows': [
                {
                  'id': 'r1',
                  'amount': '10,000',
                  'due': '2026-02-02',
                  'deadline': '2026-02-08',
                },
                {
                  'id': 'r2',
                  'amount': '50,000',
                  'due': '2026-03-09',
                  'deadline': '',
                },
              ],
            },
          );
          draft.start();
          draft.changed();
          await draft.finish();
          total.dispose();
        } else {
          await store.put('purchase', 'p1', body);
        }
        await tester.pumpWidget(
          app(
            InstallmentEditor(
              store: store,
              existing: restored
                  ? null
                  : InstalmentRecord('p1', 'purchase', body),
              now: DateTime(2026, 1, 15),
            ),
          ),
        );
        await settle(tester);

        Future<void> reach(Finder finder, double delta) async {
          await tester.scrollUntilVisible(
            finder,
            delta,
            scrollable: find.byType(Scrollable).first,
          );
          await settle(tester);
        }

        Future<void> tap(Finder finder) async {
          await tester.tap(finder.hitTestable());
          await settle(tester);
        }

        final rebuild = find.byKey(const ValueKey('installments-rebuild'));
        final confirm = find.byKey(
          const ValueKey('installments-regenerate-ok'),
        );
        final total = find.byKey(const ValueKey('installments-total'));
        final first = find.text('Instalment 1');
        final firstCard = find.ancestor(
          of: first,
          matching: find.byType(InstallmentRowCard),
        );
        Finder fieldFinder(String label) => find.descendant(
          of: firstCard,
          matching: find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == label,
          ),
        );
        String field(String label) =>
            tester.widget<TextField>(fieldFinder(label)).controller!.text;

        Future<void> showFirstRow() async {
          await reach(first, 160);
          if (fieldFinder('Instalment amount').evaluate().isEmpty) {
            await tap(first);
          }
        }

        void kept() {
          expect(tester.widget<InstallmentRowCard>(firstCard).row.id, 'r1');
          expect(field('Instalment amount'), '10,000');
          expect(field('Due date'), '2026-02-02');
          expect(field('Payment deadline (optional)'), '2026-02-08');
        }

        await showFirstRow();
        kept();
        await reach(rebuild, -160);
        await tap(rebuild);
        expect(confirm, findsOneWidget);
        await tap(find.text('Close'));
        await showFirstRow();
        kept();

        // The requested split fails. Fixing the input must still leave the
        // original rows alone until the next successful confirmation.
        await reach(total, -200);
        await tester.enterText(total, '');
        await reach(rebuild, 160);
        await tap(rebuild);
        await tap(confirm);
        await reach(total, -200);
        await tester.enterText(total, '60,000');
        await settle(tester);
        await showFirstRow();
        kept();
        await reach(rebuild, -160);
        await tap(rebuild);
        await tap(confirm);
        await showFirstRow();
        expect(tester.widget<InstallmentRowCard>(firstCard).row.id, 'r1');
        expect(field('Instalment amount'), '30,000');
        expect(field('Payment deadline (optional)'), isEmpty);
        expect(
          await store.get('purchase', 'p1'),
          restored ? isNull : equals(body),
        );
      });
    }

    testWidgets('payment history keeps regeneration locked', (tester) async {
      final body = purchaseBody(
        rows: [rowBody('r1', 100000, due: '2026-02-02')],
        events: [
          eventBody('payment', 'r1', 'payment', '2026-01-12', amount: 10000),
        ],
      );
      await tester.pumpWidget(
        app(
          InstallmentEditor(
            store: store,
            existing: InstalmentRecord('p1', 'purchase', body),
          ),
        ),
      );
      await settle(tester);
      final row = find.text('Instalment 1');
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(row, 200, scrollable: scrollable);
      expect(find.byKey(const ValueKey('installments-rebuild')), findsNothing);
      final count = find.byKey(const ValueKey('installments-count-plus'));
      await tester.scrollUntilVisible(count, -200, scrollable: scrollable);
      expect(tester.widget<IconButton>(count).onPressed, isNull);
    });

    testWidgets('the total is always shown; the difference only when real', (
      tester,
    ) async {
      await buildSchedulePreview(tester);
      final scrollable = find.byType(Scrollable).first;
      final total = find.text('Schedule total');
      await tester.scrollUntilVisible(total, 200, scrollable: scrollable);
      expect(total, findsOneWidget);
      expect(find.text('Difference'), findsNothing);
      // Break the split by hand and the difference appears.
      final fourth = find.text('Instalment 4');
      await tester.ensureVisible(fourth);
      await tester.pumpAndSettle();
      await tester.tap(fourth.hitTestable());
      await settle(tester);
      final amountFields = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Instalment amount',
      );
      await tester.enterText(amountFields.last, '500,000');
      await settle(tester);
      expect(find.text('Difference'), findsOneWidget);
    });

    testWidgets('an invalid row is marked while collapsed, and Save opens it', (
      tester,
    ) async {
      await buildSchedulePreview(tester);
      final row = find.text('Instalment 2');
      final save = find.byKey(const ValueKey('installments-save'));
      final scrollable = find.byType(Scrollable).first;

      Future<void> revealSave() async {
        await tester.scrollUntilVisible(save, 300, scrollable: scrollable);
        await tester.pumpAndSettle();
      }

      // Empty a row's amount.
      await tester.scrollUntilVisible(row, 200, scrollable: scrollable);
      await tester.pumpAndSettle();
      await tester.tap(row.hitTestable());
      await settle(tester);
      final amountField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Instalment amount',
      );
      await tester.enterText(amountField, '');
      await settle(tester);
      // Collapsed again, the row still says it needs attention.
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row.hitTestable());
      await settle(tester);
      expect(amountField, findsNothing);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);

      await revealSave();
      await tester.tap(save.hitTestable());
      await settle(tester);
      // Save returns to the invalid row and opens it for editing.
      expect(row.hitTestable(), findsOneWidget);
      expect(tester.widget<TextField>(amountField).controller!.text, isEmpty);
      expect(await store.list('purchase'), isEmpty);

      // The validation message is shown near Save in the form footer.
      await revealSave();
      expect(save.hitTestable(), findsOneWidget);
      expect(
        find.text('Every instalment needs an amount greater than zero.'),
        findsOneWidget,
      );
    });
  });

  testWidgets(
    'masked Installments amounts announce Amount hidden instead of raw bullets or digits',
    (tester) async {
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          title: 'Phone',
          total: 200000,
          rows: [rowBody('r1', 200000, due: '2026-02-01')],
        ),
      );
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          app(
            InstallmentPrivacy(
              child: InstallmentsHome(store: store, now: DateTime(2026, 1, 15)),
            ),
          ),
        );
        await settle(tester);

        // Toggle privacy ON via AppBar button.
        await tester.tap(find.byIcon(Icons.visibility_outlined));
        await settle(tester);

        expect(find.bySemanticsLabel(RegExp('Amount hidden')), findsWidgets);

        // Also verify InstallmentPrivateInput in isolation.
        await tester.pumpWidget(
          app(
            const InstallmentPrivateInput(hidden: true, child: Text('200000')),
          ),
        );
        await tester.pump();
        expect(find.bySemanticsLabel('Amount hidden'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('200000')), findsNothing);
      } finally {
        semantics.dispose();
      }
    },
  );
}

class _DelayedSettingsStore extends NexModuleStore {
  _DelayedSettingsStore(NexServices services, this.ready)
    : super(services, 'installments');

  final Future<void> ready;

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async {
    if (kind == InstalmentSettings.kind) await ready;
    return super.get(kind, id);
  }
}
