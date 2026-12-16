import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/installments/dues.dart';
import 'package:nex_client/modules/installments/home.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/outlook.dart';
import 'package:nex_client/modules/installments/privacy.dart';
import 'package:nex_client/modules/installments/totals.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import 'fixtures.dart';

void main() {
  test('sums effective open balances only in six civil Gregorian months', () {
    final today = DateTime(2026, 12, 19, 17);
    final records = [
      purchase(
        id: 'plain',
        rows: [
          rowBody('late', 900, due: '2026-12-18', deadline: '2026-12-21'),
          rowBody('today', 200, due: '2026-12-19'),
          rowBody('paid', 100, due: '2027-01-03'),
          rowBody('cancelled', 200, due: '2027-01-06'),
          rowBody('moved', 900, due: '2027-01-09'),
          rowBody('last', 500, due: '2027-05-31'),
          rowBody('beyond', 1000, due: '2027-06-01'),
        ],
        events: [
          eventBody('p', 'paid', 'payment', '2026-12-17', amount: 100),
          eventBody('c', 'cancelled', 'cancel', '2026-12-17'),
          eventBody(
            's',
            'moved',
            'reschedule',
            '2026-12-17',
            newDue: '2027-03-01',
          ),
          eventBody('r', 'moved', 'payment', '2026-12-17', amount: 350),
          eventBody(
            'q',
            'moved',
            'payment',
            '2026-12-17',
            amount: 400,
            pending: true,
          ),
        ],
      ),
      purchase(
        id: 'linked',
        rows: [rowBody('double', 600, due: '2027-02-01')],
      ),
      statement(
        linkedPurchaseIds: ['linked'],
        rows: [rowBody('statement', 700, due: '2027-02-08')],
      ),
    ];
    final months = installmentOutlook(
      InstallmentTotals.of(
        InstallmentDues(records, today: today).lines(),
        today: today,
        solar: false,
      ),
    );
    expect(months.map((m) => (m.month.year, m.month.month)), [
      (2026, 12),
      (2027, 1),
      (2027, 2),
      (2027, 3),
      (2027, 4),
      (2027, 5),
    ]);
    expect(
      months.map((m) => m.remaining),
      [200, 0, 700, 550, 0, 500].map(BigInt.from),
    );
    expect(months.map((m) => m.count), [1, 0, 1, 1, 0, 1]);
  });

  test('respects the Jalali New Year boundary, not the Gregorian month', () {
    final lastDay = NexModuleMonth(
      true,
      1405,
      12,
    ).shift(1).first.subtract(const Duration(days: 1));
    final newYear = NexModuleMonth(true, 1406, 1).first;
    final record = purchase(
      rows: [
        rowBody('esfand', 700, due: instalmentDayKey(lastDay)),
        rowBody('farvardin', 900, due: instalmentDayKey(newYear)),
      ],
    );
    final months = installmentOutlook(
      InstallmentTotals.of(
        InstallmentDues([record], today: lastDay).lines(),
        today: lastDay,
        solar: true,
      ),
    );
    expect(months.first.month, const NexModuleMonth(true, 1405, 12));
    expect(months[1].month, const NexModuleMonth(true, 1406, 1));
    expect(months.first.remaining, BigInt.from(700));
    expect(months[1].remaining, BigInt.from(900));
  });

  group('on the installments dashboard', () {
    late NexTestHarness h;
    late NexModuleStore store;
    setUp(() async {
      h = await NexTestHarness.create(name: 'inst_outlook_');
      store = NexModuleStore(h.services, 'installments');
    });
    tearDown(() => h.dispose());

    Future<void> settle(WidgetTester tester) async {
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('outlook is collapsed and never leaks hidden amounts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(350, 880);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await h.preferences.setSolarCalendar(true);
      final month = const NexModuleMonth(true, 1405, 9);
      await store.put(
        'purchase',
        'p1',
        purchaseBody(
          rows: [
            rowBody('r1', 400000, due: instalmentDayKey(month.dayAt(20))),
            rowBody(
              'r2',
              900000,
              due: instalmentDayKey(month.shift(1).dayAt(5)),
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          theme: ThemeData.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.7)),
            child: child!,
          ),
          home: InstallmentPrivacy(
            child: InstallmentsHome(store: store, now: month.dayAt(18)),
          ),
        ),
      );
      await settle(tester);
      final toggle = find.byKey(const ValueKey('installments-outlook'));
      final peak = find.textContaining('بیشترین مانده');
      final amount = find.byKey(
        const ValueKey('installments-outlook-amount-1405-10'),
      );
      final bars = find.byKey(const ValueKey('installments-outlook-bar'));
      expect(amount, findsNothing);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await settle(tester);
      expect(find.text('آذر ۱۴۰۵'), findsOneWidget);
      expect(find.text('دی ۱۴۰۵'), findsOneWidget);
      expect(peak, findsOneWidget);
      expect(tester.widget<Text>(amount).data, isNot('••••'));
      expect(bars, findsNWidgets(2));

      await tester.tap(find.byType(InstallmentPrivacyButton));
      await settle(tester);
      expect(peak, findsNothing);
      expect(bars, findsNothing);
      expect(tester.widget<Text>(amount).data, '••••');
      expect(tester.widget<Text>(amount).semanticsLabel, 'مبلغ پنهان است');
      expect(tester.takeException(), isNull);
    });
  });
}
