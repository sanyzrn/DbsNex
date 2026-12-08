import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart'
    show lookupAppLocalizations;
import 'package:nex_client/modules/installments/editor.dart';
import 'package:nex_client/modules/installments/model.dart';
import 'package:nex_client/modules/installments/reminders.dart';
import 'package:nex_client/modules/installments/statement_editor.dart';
import 'package:nex_client/modules/module_api.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';
import 'fixtures.dart';

void main() {
  late NexTestHarness harness;
  late _ReminderStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'installment_editor_save_');
    store = _ReminderStore(harness);
  });
  tearDown(() => harness.dispose());

  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> open(WidgetTester tester, Widget editor) async {
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: editor,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> scrollAndTap(
    WidgetTester tester,
    Finder finder, {
    double delta = 180,
  }) async {
    await tester.scrollUntilVisible(
      finder,
      delta,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(finder.hitTestable());
    await tester.pumpAndSettle();
  }

  for (final kind in ['purchase', 'statement']) {
    testWidgets('title-only edit keeps the rial $kind total and rows', (
      tester,
    ) async {
      final purchase = kind == 'purchase';
      final body = {
        ...(purchase
            ? purchaseBody(
                total: 1000000,
                downPayment: 200000,
                rows: [
                  rowBody(
                    'a',
                    400000,
                    due: '2027-02-10',
                    deadline: '2027-02-12',
                  ),
                  rowBody('b', 400000, due: '2027-03-10'),
                ],
              )
            : statementBody(
                total: 1000000,
                rows: [rowBody('a', 1000000, due: '2027-03-10')],
              )),
        'unit': 'rial',
      };
      await store.put(kind, 'r', body);
      final record = InstalmentRecord('r', kind, body);
      final prefix = purchase ? 'installments' : 'statement';
      await open(
        tester,
        purchase
            ? InstallmentEditor(store: store, existing: record)
            : StatementEditor(store: store, existing: record),
      );
      expect(
        tester.widget<TextField>(key('$prefix-total')).controller!.text,
        '1,000,000',
      );
      if (purchase) {
        final down = key('installments-down');
        await tester.scrollUntilVisible(
          down,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.widget<TextField>(down).controller!.text, '200,000');
      }
      final title = key('$prefix-title');
      await tester.scrollUntilVisible(
        title,
        -160,
        scrollable: find.byType(Scrollable).first,
      );
      await enterNexText(tester, title, 'Updated title');
      await scrollAndTap(tester, key('$prefix-save'));
      final saved = (await store.get(kind, 'r'))!;
      expect(saved['title'], 'Updated title');
      expect(saved['unit'], 'rial');
      expect(saved['totalRial'], '1000000');
      expect(saved['downPaymentRial'], body['downPaymentRial']);
      expect(saved['rows'], body['rows']);
    });
  }

  testWidgets('an existing statement opens as an edit, in its own words', (
    tester,
  ) async {
    final body = statementBody(
      rows: [rowBody('a', 1000000, due: '2027-03-10')],
    );
    await store.put('statement', 's', body);
    await open(
      tester,
      StatementEditor(
        store: store,
        existing: InstalmentRecord('s', 'statement', body),
      ),
    );
    // The words of an edit, not of a fresh entry — the purchase editor
    // already says "Edit schedule" for the same action.
    expect(find.text('Edit statement'), findsOneWidget);
    expect(find.text('Statement only'), findsNothing);
  });

  testWidgets('a focused dotted Jalali statement date saves as ISO', (
    tester,
  ) async {
    // Keep both the date field and Save on screen so the test can submit
    // directly without blurring or scrolling the field first.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final body = statementBody(
      rows: [rowBody('first', 250000, due: '2026-12-25')],
    );
    await store.put('statement', 's', body);
    await open(
      tester,
      NexModuleCalendar(
        solar: true,
        child: StatementEditor(
          store: store,
          existing: InstalmentRecord('s', 'statement', body),
        ),
      ),
    );
    final date = key('statement-date');
    final save = key('statement-save');
    final preview = find.descendant(
      of: find.ancestor(of: date, matching: find.byType(NexModuleDateEntry)),
      matching: key('module-date-solar'),
    );

    await tester.enterText(date, '۱۴۰۵.۰۹.۳۱');
    await tester.pump();
    expect(preview, findsNothing);
    await tester.tap(save.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid statement date.'), findsOneWidget);
    expect(await store.get('statement', 's'), body);

    await tester.enterText(date, '۱۴۰۵.۰۹.۱۴');
    await tester.pump();
    expect(tester.widget<TextField>(date).controller!.text, '۱۴۰۵.۰۹.۱۴');
    expect(
      tester.widget<Text>(preview).data,
      nexReadableDate(DateTime(2026, 12, 5), solar: true, persian: false),
    );
    await tester.tap(save.hitTestable());
    await tester.pumpAndSettle();
    final saved = (await store.get('statement', 's'))!;
    expect(saved['statementDate'], '2026-12-05');
    expect(saved['rows'], body['rows']);
  });

  testWidgets('keeping a four-row preview discards the proposed six-row rule', (
    tester,
  ) async {
    final today = DateTime.now();
    String day(int offset) =>
        instalmentDayKey(DateTime(today.year, today.month, today.day + offset));
    final body = purchaseBody(
      remind: true,
      remindDeadline: true,
      rows: [
        rowBody('r1', 100000, due: day(25), deadline: day(28)),
        rowBody('r2', 200000, due: day(55)),
        rowBody('r3', 300000, due: day(85)),
        rowBody('r4', 400000, due: day(115)),
      ],
    );
    await store.put('purchase', 'p', body);
    await reconcileInstallmentAlarms(
      store,
      lookupAppLocalizations(const Locale('en')),
    );
    Future<Map<String, Object?>> alarms() async => {
      for (final alarm in await store.list('__reminder')) alarm.id: alarm.body,
    };
    final before = await alarms();
    expect(before.keys, contains('instalment:purchase:p:r1:deadline:0'));

    await open(
      tester,
      InstallmentEditor(
        store: store,
        existing: InstalmentRecord('p', 'purchase', body),
        now: today,
      ),
    );
    final anchor = key('installments-first-due');
    await tester.ensureVisible(anchor);
    await tester.enterText(anchor, day(60));
    await scrollAndTap(tester, key('installments-count-plus'));
    await scrollAndTap(tester, key('installments-count-plus'));
    await tester.tap(find.text('End of each Jalali month').hitTestable());
    await tester.pumpAndSettle();
    await scrollAndTap(tester, key('installments-save'));
    expect(key('installments-keep-preview'), findsOneWidget);
    await tester.tap(key('installments-back-to-schedule').hitTestable());
    await tester.pumpAndSettle();
    expect(await store.get('purchase', 'p'), body);
    expect(await alarms(), before);

    await scrollAndTap(tester, key('installments-save'));
    await tester.tap(key('installments-keep-preview').hitTestable());
    await tester.pumpAndSettle();
    final saved = (await store.get('purchase', 'p'))!;
    expect(saved['scheduleMode'], 'manual');
    expect(saved['rows'], body['rows']);
    expect(await alarms(), before);

    await open(
      tester,
      InstallmentEditor(
        store: store,
        existing: InstalmentRecord('p', 'purchase', saved),
        now: today,
      ),
    );
    final count = key('installments-count');
    await tester.ensureVisible(count);
    expect(tester.widget<Text>(count).data, '4');
    expect(tester.widget<TextField>(anchor).controller!.text, day(25));
  });

  testWidgets('a restored unapplied rule stays pending until regeneration', (
    tester,
  ) async {
    final checkpoint = NexModuleFormDraft(
      store,
      'purchase:new',
      instalmentNewPurchaseBase,
      {},
      () => {
        'title': 'Draft',
        'total': '20000',
        'unit': 'toman',
        'count': '2',
        'mode': 'monthEnd',
        'firstDue': '2027-01-08',
        'schedulePending': true,
        'rows': [
          {
            'id': 'first',
            'amount': '20000',
            'due': '2027-01-04',
            'deadline': '2027-01-06',
          },
        ],
      },
    );
    checkpoint.start();
    checkpoint.changed();
    expect(await checkpoint.finish(), isTrue);
    await open(
      tester,
      InstallmentEditor(store: store, now: DateTime(2027, 1, 1)),
    );
    await scrollAndTap(tester, key('installments-save'));
    expect(key('installments-keep-preview'), findsOneWidget);
    await tester.tap(key('installments-back-to-schedule').hitTestable());
    await tester.pumpAndSettle();
    expect(await store.list('purchase'), isEmpty);
    await scrollAndTap(tester, key('installments-rebuild'), delta: -200);
    await tester.tap(key('installments-regenerate-ok').hitTestable());
    await tester.pumpAndSettle();
    await scrollAndTap(tester, key('installments-save'));
    expect(key('installments-keep-preview'), findsNothing);
    final saved = InstalmentRecord.fromRecord(
      (await store.list('purchase')).single,
    );
    expect(saved.scheduleMode, 'monthEnd');
    expect(saved.rows, hasLength(2));
    expect(saved.rows.first.id, 'first');
    expect(saved.rows.first.deadline, isNull);
    final first = nexPersianDate(saved.rows.first.due!);
    expect(first.day, nexPersianMonthDays(first.year, first.month));
  });

  for (final kind in ['purchase', 'statement']) {
    testWidgets('an edit left on a saved $kind resumes when reopened', (
      tester,
    ) async {
      final purchase = kind == 'purchase';
      final body = purchase ? purchaseBody() : statementBody();
      await store.put(kind, 'r', body);
      final prefix = purchase ? 'installments' : 'statement';
      Widget editor() => purchase
          ? InstallmentEditor(
              store: store,
              existing: InstalmentRecord('r', kind, body),
            )
          : StatementEditor(
              store: store,
              existing: InstalmentRecord('r', kind, body),
            );

      await open(tester, editor());
      await enterNexText(tester, key('$prefix-title'), 'Half-done title');
      // Leaving the editor keeps what was typed; only a save clears it.
      await open(tester, const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      expect(await store.get('draft', '$kind:r'), isNotNull);

      await open(tester, editor());
      expect(
        nexInputController(tester, key('$prefix-title')).text,
        'Half-done title',
      );
      expect(
        (await store.get(kind, 'r'))!['title'],
        purchase ? 'Winter coat' : 'Azar statement',
      );
    });
  }

  testWidgets('a draft written against an older record is not reapplied', (
    tester,
  ) async {
    final body = purchaseBody();
    await store.put('purchase', 'r', body);
    // The record was paid while an older edit draft was left behind: the
    // draft's base is no longer the record it was written for.
    await store.put('draft', 'purchase:r', {
      'v': 1,
      'base': '{"v":1,"kind":"purchase"}',
      'fields': {'title': 'Stale title'},
    });
    await open(
      tester,
      InstallmentEditor(
        store: store,
        existing: InstalmentRecord('r', 'purchase', body),
      ),
    );
    expect(
      nexInputController(tester, key('installments-title')).text,
      'Winter coat',
    );
  });
}

/// Capture the platform reminder requests while using the real local store.
class _ReminderStore extends NexModuleStore {
  _ReminderStore(this.harness) : super(harness.services, 'installments');

  final NexTestHarness harness;

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    await harness.services.worker.modulePut(module, '__reminder', key, {
      'sourceKind': sourceKind,
      'sourceId': sourceId,
      'at': at.toUtc().toIso8601String(),
      'title': title,
      'body': body,
    });
    return true;
  }

  @override
  Future<void> clearReminder(String key) =>
      harness.services.worker.moduleDelete(module, '__reminder', key);
}
