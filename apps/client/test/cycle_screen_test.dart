import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/reminders.dart';
import 'package:nex_client/screens/cycle/cycle_calendar.dart';
import 'package:nex_client/screens/cycle/cycle_report_screen.dart';
import 'package:nex_client/screens/cycle/cycle_ring.dart';
import 'package:nex_client/screens/cycle_screen.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// «Cycle»: the first questions, the one big button, a day's log, and
/// deleting it all.
/// Back to Modules if on the cycle page, then into it again.
Future<void> reopen(WidgetTester tester) async {
  if (find.byType(CycleScreen).evaluate().isNotEmpty) {
    Navigator.of(tester.element(find.byType(CycleScreen))).pop();
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('module-cycle-go')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('module-cycle-open')));
  await tester.pumpAndSettle();
  expect(find.byType(CycleScreen), findsOneWidget);
}

Future<void> scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    300,
    scrollable: find
        .descendant(
          of: find.byType(CycleScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  // Nightly stress #14: revealing at the leading edge could leave the mood
  // row's tap point under the AppBar (y=50). Wait for layout/entrance motion,
  // then put the actual target inside the viewport rather than at its edge.
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
}

void main() {
  Future<NexTestHarness> openCycle(
    WidgetTester tester, {
    Map<String, Object> preferences = const {},
  }) async {
    tester.view.devicePixelRatio = 2.75;
    tester.view.physicalSize = const Size(1080, 2340);
    addTearDown(tester.view.reset);
    final harness = await pumpNexApp(
      tester,
      preferences: {'cycle.enabled': true, ...preferences},
    );
    await tester.tap(find.byIcon(Icons.extension_outlined));
    await tester.pumpAndSettle();
    await reopen(tester);
    return harness;
  }

  DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  testWidgets('first use asks, then one tap starts a period', (tester) async {
    final harness = await openCycle(tester);
    expect(find.text('A few questions to begin'), findsOneWidget);
    // Nothing known: no date, and the lengths left as they are.
    await scrollTo(tester, find.byKey(const ValueKey('cycle-welcome-begin')));
    await tester.tap(find.byKey(const ValueKey('cycle-welcome-begin')));
    await tester.pumpAndSettle();
    expect(harness.preferences.cycleSetUp, isTrue);
    final frame = tester.widget<NexScrollFrame>(find.byType(NexScrollFrame));
    expect(frame.cardRadius, NexRadius.xl);
    expect(find.text('Period started'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cycle-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Period, day 1'), findsOneWidget);
    expect(find.text('Period ended'), findsOneWidget);
    final periods = await harness.services.cyclePeriods();
    expect(periods.single.start, CycleDate.of(today()));
    expect(periods.single.isOpen, isTrue);

    await tester.tap(find.byKey(const ValueKey('cycle-primary')));
    await tester.pumpAndSettle();
    expect((await harness.services.cyclePeriods()).single.isOpen, isFalse);
  });

  testWidgets('a known history shows where the cycle is and what is next', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final services = harness.services;
    // Three 29-day cycles; the last began ten days ago.
    final last = today().subtract(const Duration(days: 10));
    for (var k = 3; k >= 0; k--) {
      final start = last.subtract(Duration(days: 29 * k));
      final p = await services.cycleStartPeriod(start);
      await services.cycleEndPeriod(p.id, start.add(const Duration(days: 4)));
    }
    await reopen(tester);

    expect(find.text('19 days until your period'), findsOneWidget);
    expect(find.text('Day 11 of your cycle'), findsOneWidget);
    expect(find.text('Based on your regular cycles'), findsOneWidget);
    expect(find.textContaining('Likely between'), findsOneWidget);
    await scrollTo(tester, find.text('29 days'));
    expect(find.text('29 days'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the overdue page explains why calendar estimates have paused', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 40));
    final period = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      period.id,
      start.add(const Duration(days: 4)),
    );
    await reopen(tester);

    expect(find.text('12 days late'), findsOneWidget);
    expect(
      find.textContaining('The expected range has passed'),
      findsOneWidget,
    );
    expect(find.textContaining('Likely between'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a calendar day says what it is, and opens with TalkBack '
      '(LOC-02, LOC-13)', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 2));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(p.id, today());
    await reopen(tester);

    // Off-screen semantics nodes are culled. Locate the widget first, then
    // scroll it into view before checking the exposed TalkBack node.
    final label = RegExp(r', today, Period$');
    final days = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics && label.hasMatch(widget.properties.label ?? ''),
    );
    await scrollTo(tester, find.byType(CycleCalendar));
    await scrollTo(tester, days.first);
    final node = tester.getSemantics(days.first);
    expect(node.getSemanticsData().label, matches(label));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();
  });

  testWidgets("today's log is saved and summarised", (tester) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    await scrollTo(tester, find.byKey(const ValueKey('cycle-log-today')));
    await tester.tap(find.byKey(const ValueKey('cycle-log-today')));
    await tester.pumpAndSettle();
    // The quick row on the page behind the sheet also says "Heavy" now, so
    // the sheet's own chip is addressed by its key.
    await tester.tap(find.byKey(const ValueKey('cycle-day-flow-heavy')));
    await tester.tap(find.text('Cramps'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('cycle-day-save')));
    await tester.tap(find.byKey(const ValueKey('cycle-day-save')));
    await tester.pumpAndSettle();

    final log = (await harness.services.cycleDays(today(), today())).single;
    expect(log.flow, CycleFlow.heavy);
    expect(log.symptoms, {CycleSymptom.cramps});
    expect(find.text('Heavy · Cramps'), findsOneWidget);
  });

  testWidgets('gentle companion is off until turned on in settings', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    expect(harness.preferences.cycleGentle, isFalse);
    await tester.tap(find.byTooltip('Cycle settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('cycle-gentle')));
    await tester.tap(find.byKey(const ValueKey('cycle-gentle')));
    await tester.pumpAndSettle();
    expect(harness.preferences.cycleGentle, isTrue);
  });

  testWidgets('delete all takes the cycle back to its first questions', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    await harness.services.cycleStartPeriod(today());
    await tester.tap(find.byTooltip('Cycle settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('cycle-delete-all')));
    await tester.tap(find.byKey(const ValueKey('cycle-delete-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cycle-delete-all-confirm')));
    await tester.pumpAndSettle();

    expect(await harness.services.cyclePeriods(), isEmpty);
    expect(harness.preferences.cycleSetUp, isFalse);
    expect(find.text('A few questions to begin'), findsOneWidget);
  });

  testWidgets('in Persian with the solar calendar, nothing overflows', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {
        'cycle.set_up': true,
        'appearance.locale': 'fa',
        'appearance.solar_calendar': true,
      },
    );
    await harness.services.cycleStartPeriod(
      today().subtract(const Duration(days: 2)),
    );
    await reopen(tester);
    expect(find.text('پریود، روز ۳'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'the cycle alarms have their own ids, clear of notes and each other',
    () {
      final ids = {
        for (final key in NexReminders.cycleKeys) NexReminders.cycleIdFor(key),
      };
      expect(ids, hasLength(NexReminders.cycleKeys.length));
      expect(ids.every((id) => id >= NexReminders.reservedIds), isTrue);
      expect(ids, isNot(contains(NexReminders.idFor('soon'))));
    },
  );

  group('modes', () {
    Future<void> history(NexTestHarness harness, {int daysAgo = 3}) async {
      final last = today().subtract(Duration(days: daysAgo));
      for (var k = 3; k >= 0; k--) {
        final start = last.subtract(Duration(days: 28 * k));
        final p = await harness.services.cycleStartPeriod(start);
        await harness.services.cycleEndPeriod(
          p.id,
          start.add(const Duration(days: 4)),
        );
      }
    }

    testWidgets('trying to conceive puts the fertile window first', (
      tester,
    ) async {
      final harness = await openCycle(
        tester,
        preferences: {'cycle.set_up': true, 'cycle.mode': 'conceive'},
      );
      // Day 7 of a 28-day cycle, the period over: the fertile window opens
      // on day 10.
      await history(harness, daysAgo: 6);
      await reopen(tester);
      expect(find.text('3 days to your fertile window'), findsOneWidget);
      expect(find.textContaining('Likely ovulation'), findsOneWidget);
      expect(find.text('Trying to conceive'), findsOneWidget);
    });

    testWidgets('trying to conceive logs fertility signs', (tester) async {
      final harness = await openCycle(
        tester,
        preferences: {'cycle.set_up': true, 'cycle.mode': 'conceive'},
      );
      await history(harness, daysAgo: 6);
      await reopen(tester);
      await scrollTo(tester, find.byKey(const ValueKey('cycle-log-today')));
      await tester.tap(find.byKey(const ValueKey('cycle-log-today')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Fertility signs'));
      // Persian digits and the Persian decimal sign are read as a number.
      await tester.enterText(
        find.byKey(const ValueKey('cycle-temperature')),
        '۳۶٫۶۵',
      );
      await tester.ensureVisible(find.text('Positive'));
      await tester.tap(find.text('Positive'));
      await tester.ensureVisible(find.text('Egg white'));
      await tester.tap(find.text('Egg white'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('cycle-day-save')));
      await tester.tap(find.byKey(const ValueKey('cycle-day-save')));
      await tester.pumpAndSettle();

      final log = (await harness.services.cycleDays(today(), today())).single;
      expect(log.temperature, 36.65);
      expect(log.ovulationTest, CycleOvulationTest.positive);
      expect(log.mucus, CycleMucus.eggWhite);
      // Back up to the top of the page, where the test is reported.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('cycle-positive-test')),
        -300,
        scrollable: find
            .descendant(
              of: find.byType(CycleScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byKey(const ValueKey('cycle-positive-test')), findsOneWidget);
    });

    testWidgets('fertility signs stay out of the way otherwise', (
      tester,
    ) async {
      await openCycle(tester, preferences: {'cycle.set_up': true});
      await scrollTo(tester, find.byKey(const ValueKey('cycle-log-today')));
      await tester.tap(find.byKey(const ValueKey('cycle-log-today')));
      await tester.pumpAndSettle();
      expect(find.text('Fertility signs'), findsNothing);
    });

    testWidgets('after the due date, asks whether the baby has arrived', (
      tester,
    ) async {
      final start = CycleDate.of(today()).addDays(-281);
      final harness = await openCycle(
        tester,
        preferences: {
          'cycle.set_up': true,
          'cycle.mode': 'pregnant',
          'cycle.pregnancy_start': '$start',
        },
      );
      expect(find.text('Has your baby arrived?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cycle-to-breastfeeding')));
      await tester.pumpAndSettle();
      expect(harness.preferences.cycleMode, CycleMode.breastfeeding);
      expect(find.text('Has your baby arrived?'), findsNothing);
    });

    testWidgets('pregnancy counts weeks and hides the period button', (
      tester,
    ) async {
      final start = CycleDate.of(today()).addDays(-86);
      final harness = await openCycle(
        tester,
        preferences: {
          'cycle.set_up': true,
          'cycle.mode': 'pregnant',
          'cycle.pregnancy_start': '$start',
        },
      );
      expect(harness.preferences.cyclePregnancyStart, start);
      expect(find.text('Week 12, day 2'), findsOneWidget);
      expect(find.textContaining('Due date'), findsOneWidget);
      expect(find.textContaining('Trimester 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('cycle-primary')), findsNothing);
      expect(find.byType(CycleRing), findsNothing);
      // The page opens on a person: a greeting and a line for the moment.
      expect(find.text('Two heartbeats, one gentle rhythm.'), findsOneWidget);
    });

    testWidgets('menopause logs without predicting', (tester) async {
      final harness = await openCycle(
        tester,
        preferences: {'cycle.set_up': true, 'cycle.mode': 'menopause'},
      );
      await history(harness);
      await reopen(tester);
      expect(find.byType(CycleRing), findsNothing);
      expect(find.textContaining('Predictions are off'), findsOneWidget);
      expect(find.textContaining('Likely between'), findsNothing);
      expect(find.byKey(const ValueKey('cycle-primary')), findsOneWidget);
    });
  });

  testWidgets('patterns show, and the report opens on its A4 page', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final services = harness.services;
    final last = today().subtract(const Duration(days: 10));
    for (var k = 3; k >= 0; k--) {
      final start = last.subtract(Duration(days: 28 * k));
      final p = await services.cycleStartPeriod(start);
      await services.cycleEndPeriod(p.id, start.add(const Duration(days: 4)));
      if (k > 0) {
        // A headache two days before each of the next periods.
        await services.cycleSaveDay(
          CycleDayLog(
            day: CycleDate.of(start.add(const Duration(days: 26))),
            symptoms: {CycleSymptom.headache},
          ),
        );
      }
    }
    await reopen(tester);
    await scrollTo(tester, find.textContaining('Headache: usually'));
    expect(
      find.text('Headache: usually about 2 days before your period'),
      findsOneWidget,
    );

    await scrollTo(tester, find.byKey(const ValueKey('cycle-report')));
    await tester.tap(find.byKey(const ValueKey('cycle-report')));
    await tester.pumpAndSettle();
    expect(find.byType(CycleReportScreen), findsOneWidget);
    expect(find.text('Cycle report'), findsOneWidget);
    expect(find.text('Recent periods'), findsOneWidget);
    // The two dates a doctor asks for first.
    expect(find.textContaining('Last period started'), findsOneWidget);
    expect(find.textContaining('Next period, likely'), findsOneWidget);
    expect(find.byKey(const ValueKey('cycle-report-save')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Reported in review: a period could be started but never ended in the
  // modes that predict nothing.
  testWidgets('a period can be ended in breastfeeding mode too', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true, 'cycle.mode': 'breastfeeding'},
    );
    await harness.services.cycleStartPeriod(
      today().subtract(const Duration(days: 1)),
    );
    await reopen(tester);
    expect(find.text('Period ended'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('cycle-primary')));
    await tester.pumpAndSettle();
    expect((await harness.services.cyclePeriods()).single.isOpen, isFalse);
  });

  testWidgets('a period left open longer than usual is asked about', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    await harness.services.cycleStartPeriod(
      today().subtract(const Duration(days: 7)),
    );
    await reopen(tester);
    expect(find.byKey(const ValueKey('cycle-end-check')), findsOneWidget);
    await tester.tap(find.text('Still going'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cycle-end-check')), findsNothing);
  });

  testWidgets('the day has a tip, and the mood is one tap', (tester) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 10));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      p.id,
      start.add(const Duration(days: 4)),
    );
    await reopen(tester);
    await scrollTo(tester, find.byKey(const ValueKey('cycle-tip')));
    expect(find.textContaining('For today'), findsOneWidget);
    await scrollTo(tester, find.byKey(const ValueKey('cycle-quick-mood-good')));
    expect(
      find.byKey(const ValueKey('cycle-quick-mood-good')).hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('cycle-quick-mood-good')));
    await tester.pumpAndSettle();
    final log = (await harness.services.cycleDays(today(), today())).single;
    expect(log.mood, CycleMood.good);
  });

  testWidgets('touching the ring shows that day, the middle comes back', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 10));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      p.id,
      start.add(const Duration(days: 4)),
    );
    await reopen(tester);
    final ring = find.byType(CycleRing);
    final box = tester.getRect(ring);
    // The top of the ring: the first day of the cycle.
    await tester.tapAt(Offset(box.center.dx + 2, box.top + box.height * 0.08));
    await tester.pumpAndSettle();
    expect(find.text('Back to today'), findsOneWidget);
    expect(find.textContaining('Period · day 1'), findsOneWidget);
    await tester.tapAt(box.center);
    await tester.pumpAndSettle();
    expect(find.text('Back to today'), findsNothing);
  });

  testWidgets('flow is one tap, and tapping it again takes it back', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    await scrollTo(
      tester,
      find.byKey(const ValueKey('cycle-quick-flow-medium')),
    );
    await tester.tap(find.byKey(const ValueKey('cycle-quick-flow-medium')));
    await tester.pumpAndSettle();
    expect(
      (await harness.services.cycleDays(today(), today())).single.flow,
      CycleFlow.medium,
    );
    // The same tap takes it back, and a day with nothing on it is forgotten.
    await tester.tap(find.byKey(const ValueKey('cycle-quick-flow-medium')));
    await tester.pumpAndSettle();
    expect(await harness.services.cycleDays(today(), today()), isEmpty);
  });

  testWidgets('a mood and a flow tapped together are both kept', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    await scrollTo(tester, find.byKey(const ValueKey('cycle-quick-mood-good')));
    // Two taps in flight at once: the second must see the first's day log,
    // not the one that was on screen when the finger landed.
    await tester.tap(find.byKey(const ValueKey('cycle-quick-flow-medium')));
    await tester.tap(find.byKey(const ValueKey('cycle-quick-mood-good')));
    await tester.pumpAndSettle();
    final log = (await harness.services.cycleDays(today(), today())).single;
    expect(log.flow, CycleFlow.medium);
    expect(log.mood, CycleMood.good);
  });

  testWidgets('a period is deleted only after the question is answered', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 5));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      p.id,
      start.add(const Duration(days: 2)),
    );
    await reopen(tester);
    await scrollTo(tester, find.byKey(ValueKey('cycle-period-${p.id}')));
    await tester.tap(find.byKey(ValueKey('cycle-period-${p.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Edit period'), findsOneWidget);

    // Backing out of the question leaves the period where it was.
    await tester.tap(find.byKey(const ValueKey('cycle-edit-delete')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('cycle-edit-delete-confirm')),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await harness.services.cyclePeriods(), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('cycle-edit-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cycle-edit-delete-confirm')));
    await tester.pumpAndSettle();
    expect(await harness.services.cyclePeriods(), isEmpty);
  });

  testWidgets('a temperature that is not one is said, not swallowed', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true, 'cycle.mode': 'conceive'},
    );
    final start = today().subtract(const Duration(days: 6));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      p.id,
      start.add(const Duration(days: 4)),
    );
    await reopen(tester);
    await scrollTo(tester, find.byKey(const ValueKey('cycle-log-today')));
    await tester.tap(find.byKey(const ValueKey('cycle-log-today')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('cycle-temperature')));
    final field = find.byKey(const ValueKey('cycle-temperature'));
    await tester.enterText(field, '99');
    await tester.pumpAndSettle();
    expect(find.text('Enter a temperature between 34 and 43.'), findsOne);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('cycle-day-save')))
          .onPressed,
      isNull,
    );
    await tester.enterText(field, 'NaN');
    await tester.pumpAndSettle();
    expect(find.text('Enter a temperature between 34 and 43.'), findsOne);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('cycle-day-save')))
          .onPressed,
      isNull,
    );
  });

  testWidgets('an older period can open the date picker for editing', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final start = today().subtract(const Duration(days: 600));
    final p = await harness.services.cycleStartPeriod(start);
    await harness.services.cycleEndPeriod(
      p.id,
      start.add(const Duration(days: 4)),
    );
    await reopen(tester);
    final period = find.byKey(ValueKey('cycle-period-${p.id}'));
    await scrollTo(tester, period);
    await tester.tap(period);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cycle-edit-start')));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the calendar keeps predicting past the next three cycles', (
    tester,
  ) async {
    final harness = await openCycle(
      tester,
      preferences: {'cycle.set_up': true},
    );
    final last = today().subtract(const Duration(days: 10));
    for (var k = 3; k >= 0; k--) {
      final start = last.subtract(Duration(days: 28 * k));
      final p = await harness.services.cycleStartPeriod(start);
      await harness.services.cycleEndPeriod(
        p.id,
        start.add(const Duration(days: 4)),
      );
    }
    await reopen(tester);
    await scrollTo(tester, find.byKey(const ValueKey('cycle-calendar-next')));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('cycle-calendar-next')));
      await tester.pumpAndSettle();
    }
    // Four months on, `upcoming` has run out; the month still shows the
    // expected days.
    final expected = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label ?? '').contains('Expected'),
    );
    expect(expected, findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('month arrows follow the reading direction', (tester) async {
    await openCycle(
      tester,
      preferences: {
        'cycle.set_up': true,
        'appearance.locale': 'fa',
        'appearance.solar_calendar': true,
      },
    );
    await scrollTo(tester, find.byKey(const ValueKey('cycle-calendar-prev')));
    final prev = tester.widget<IconButton>(
      find.byKey(const ValueKey('cycle-calendar-prev')),
    );
    final next = tester.widget<IconButton>(
      find.byKey(const ValueKey('cycle-calendar-next')),
    );
    // In Persian a month back is to the right.
    expect((prev.icon as Icon).icon, Icons.chevron_right);
    expect((next.icon as Icon).icon, Icons.chevron_left);
  });
}
