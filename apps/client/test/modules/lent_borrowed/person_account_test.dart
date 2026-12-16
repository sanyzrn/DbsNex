import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/lent_borrowed/person_screen.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/platform/plan_widget_snapshot.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/plan_loan_dues.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';

import '../../support/nex_harness.dart';

Map<String, Object?> _money({
  String direction = 'lent',
  String? due = '2026-03-20',
  bool archived = false,
}) => {
  'person': 'Sara Secret',
  'type': 'money',
  'direction': direction,
  'amount': 100000,
  'issued': '2020-01-01',
  'currency': 'IRR',
  'due': due,
  if (archived) 'archived': true,
};

ModuleRecord _record(
  String id,
  Map<String, Object?> body, {
  String kind = 'loan',
}) => ModuleRecord(
  module: 'lent_borrowed',
  kind: kind,
  id: id,
  body: body,
  updatedAt: DateTime(2026, 3, 20),
);

Widget _app(Widget home, {String language = 'en'}) => MaterialApp(
  locale: Locale(language),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: language == 'fa' ? nexDarkTheme() : nexLightTheme(),
  home: home,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('Plan sees open dated money, not names, amounts, items or alarms', () {
    final dues = planLoanDues(
      [
        _record('lent', _money()),
        _record('borrowed', _money(direction: 'borrowed')),
        _record('settled', _money()),
        _record('without', _money(due: null)),
        _record('invalid', _money(due: '2026-02-31')),
        _record('archived', _money(archived: true)),
        _record('equipment', {..._money(), 'type': 'item'}),
      ],
      [
        _record('part', {
          'loan': 'lent',
          'amount': 40000,
          'date': '2026-01-01',
        }, kind: 'return'),
        _record('full', {
          'loan': 'settled',
          'amount': 100000,
          'date': '2026-01-01',
        }, kind: 'return'),
      ],
    );
    final day = DateTime(2026, 3, 20);
    expect(dues, [
      (id: 'lent', day: day, lent: true),
      (id: 'borrowed', day: day, lent: false),
    ]);
    final agenda = buildPlanCalendarEntries(
      PlanCalendarData(loanDues: dues),
      from: day,
      to: day,
      now: DateTime(2026, 3, 21),
    );
    expect(agenda[day], hasLength(2));
    expect(
      agenda[day]!.every(
        (entry) =>
            entry.title.isEmpty &&
            entry.kind == PlanEntryKind.loanDue &&
            entry.isOverdue,
      ),
      isTrue,
    );
    expect(
      buildPlanCalendarEntries(
        PlanCalendarData(loanDues: dues),
        from: DateTime(2026, 3, 21),
        to: DateTime(2026, 3, 22),
        now: day,
      ),
      isEmpty,
    );
  });

  test(
    'the launcher widget excludes private loan dues even with titles on',
    () {
      final day = DateTime(2026, 3, 20);
      final snapshot = PlanWidgetSnapshot.build(
        PlanCalendarData(
          loanDues: [(id: 'private-loan', day: day, lent: true)],
        ),
        now: day,
        showTitles: true,
        solar: false,
      );
      expect(jsonEncode(snapshot), isNot(contains('private-loan')));
    },
  );

  testWidgets(
    'a Persian solar agenda shows a date-only private loan and opens its record',
    (tester) async {
      final day = DateTime(2026, 3, 20);
      PlanLoanDue? opened;
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: RecurringCalendar(
                commitments: const [],
                solar: true,
                today: day,
                onActions: (_) {},
                loanDues: [(id: 'lent', day: day, lent: true)],
                onOpenLoanDue: (due) => opened = due,
              ),
            ),
          ),
          language: 'fa',
        ),
      );
      final tile = find.byKey(const ValueKey('plan-entry-loan-due:lent'));
      await tester.ensureVisible(tile);
      expect(find.text('موعد دریافت طلب'), findsOneWidget);
      expect(find.text('بدون ساعت'), findsOneWidget);
      expect(find.textContaining('Sara'), findsNothing);
      await tester.tap(tile);
      expect(opened?.id, 'lent');
    },
  );

  testWidgets(
    'Plan loads only enabled loans, opens the detail, and drops a settled due',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_loan_plan_');
      addTearDown(h.dispose);
      final store = NexModuleStore(h.services, 'lent_borrowed');
      await store.put('loan', 'active', _money());
      final day = DateTime(2026, 3, 20);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SingleChildScrollView(
              child: PlanLoanDues(
                services: h.services,
                builder: (context, dues, open) => RecurringCalendar(
                  commitments: const [],
                  solar: false,
                  today: day,
                  onActions: (_) {},
                  loanDues: dues,
                  onOpenLoanDue: open,
                ),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      final tile = find.byKey(const ValueKey('plan-entry-loan-due:active'));
      expect(tile, findsNothing);
      await tester.runAsync(
        () => h.preferences.setModuleOn('lent_borrowed', true),
      );
      await _settle(tester);
      await tester.ensureVisible(tile);
      expect(tile, findsOneWidget);
      expect(find.textContaining('Sara Secret'), findsNothing);
      await tester.tap(tile);
      await _settle(tester);
      expect(find.text('Sara Secret'), findsWidgets);
      await tester.pageBack();
      await _settle(tester);
      await tester.runAsync(
        () => store.put('return', 'full', {
          'loan': 'active',
          'amount': 100000,
          'date': '2026-03-20',
        }),
      );
      await _settle(tester);
      expect(tile, findsNothing);
    },
  );

  testWidgets(
    'a partial receipt saves from the person’s account and updates its remaining amount',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_person_account_');
      addTearDown(h.dispose);
      final store = NexModuleStore(h.services, 'lent_borrowed');
      await store.put('loan', 'active', _money());
      await tester.pumpWidget(
        _app(PersonScreen(store: store, personKey: 'sara secret')),
      );
      await _settle(tester);
      final quick = find.byKey(const ValueKey('person-return-active'));
      expect(quick, findsOneWidget);
      expect(
        find.byKey(const ValueKey('person-reminder-active')),
        findsOneWidget,
      );
      await tester.ensureVisible(quick);
      await tester.tap(quick);
      await _settle(tester);
      final amount = find.byKey(const ValueKey('return-field-amount'));
      await tester.ensureVisible(amount);
      await tester.enterText(amount, '2500');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('return-save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await _settle(tester);
      final written = await tester.runAsync(() => store.list('return'));
      expect(written!.single.body['amount'], 25000);
      expect(find.textContaining('Already returned:'), findsOneWidget);
      expect(quick, findsOneWidget);
    },
  );
}
