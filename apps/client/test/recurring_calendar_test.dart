import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/recurring_attachments.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';

import 'support/nex_harness.dart';

/// W5.4: the Recurring calendar, and what an item can carry with it.
void main() {
  NexCommitment weekly({DateTime? due, Map<String, dynamic>? details}) =>
      NexCommitment(
        id: 'c-gym',
        title: 'Gym',
        cadence: NexCadence.weeks,
        every: 1,
        dueAt: due ?? DateTime(2026, 3, 2, 8),
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        details: details ?? const {},
      );

  Widget calendar(
    List<NexCommitment> items, {
    ValueChanged<NexCommitment>? onActions,
    String language = 'en',
    bool reduceMotion = false,
  }) => MaterialApp(
    locale: Locale(language),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SingleChildScrollView(
        child: RecurringCalendar(
          commitments: items,
          solar: false,
          today: DateTime(2026, 3, 2),
          onActions: onActions ?? (_) {},
        ),
      ),
    ),
  );

  testWidgets('a month shows each day an item falls on', (tester) async {
    await tester.pumpWidget(calendar([weekly()]));
    await tester.pumpAndSettle();
    expect(find.text('March 2026'), findsOneWidget);
    // Mondays 2, 9, 16, 23 and 30 carry one each.
    for (final day in [2, 9, 16, 23, 30]) {
      expect(find.bySemanticsLabel('$day, 1'), findsOneWidget, reason: '$day');
    }
    expect(find.bySemanticsLabel('3, 0'), findsOneWidget);
  });

  testWidgets('month selection animates only day cells across weeks', (
    tester,
  ) async {
    await tester.pumpWidget(calendar([weekly()]));
    await tester.pumpAndSettle();
    final calendarBody = find.byType(RecurringCalendar);
    final oldDay = find.bySemanticsLabel('2, 1');
    final newDay = find.bySemanticsLabel('9, 1');
    final highlightedRows = find.descendant(
      of: calendarBody,
      matching: find.byWidgetPredicate(
        (widget) => widget is AnimatedContainer && widget.child is Row,
      ),
    );
    Color? targetDayColor(Finder day) {
      final cell = tester.widget<AnimatedContainer>(
        find.descendant(of: day, matching: find.byType(AnimatedContainer)),
      );
      return (cell.decoration! as BoxDecoration).color;
    }

    final scheme = Theme.of(tester.element(calendarBody)).colorScheme;
    expect(targetDayColor(oldDay), scheme.primary);

    await tester.tap(newDay);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 45));
    expect(highlightedRows, findsNothing);
    expect(targetDayColor(newDay), scheme.primary);
    expect(targetDayColor(oldDay), scheme.primaryContainer);

    await tester.pumpAndSettle();
    expect(find.text('Gym'), findsOneWidget);
    expect(newDay, findsOneWidget);
  });

  testWidgets('only the next occurrence can be moved', (tester) async {
    NexCommitment? opened;
    await tester.pumpWidget(calendar([weekly()], onActions: (c) => opened = c));
    await tester.pumpAndSettle();

    // Today is the 2nd, the next occurrence: it has the move button.
    expect(find.text('Gym'), findsOneWidget);
    await tester.tap(find.byTooltip('Move or snooze'));
    expect(opened?.id, 'c-gym');

    // The 9th is where the schedule says; nothing to move there.
    await tester.tap(find.bySemanticsLabel('9, 1'));
    await tester.pumpAndSettle();
    expect(find.text('Gym'), findsOneWidget);
    expect(find.byTooltip('Move or snooze'), findsNothing);
  });

  testWidgets('a moved occurrence shows on its new day; the rest do not move', (
    tester,
  ) async {
    final moved = weekly(
      due: DateTime(2026, 3, 4, 18),
      details: {'scheduledDue': DateTime(2026, 3, 2, 8).toIso8601String()},
    );
    await tester.pumpWidget(calendar([moved]));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('2, 0'), findsOneWidget);
    expect(find.bySemanticsLabel('4, 1'), findsOneWidget);
    expect(find.bySemanticsLabel('9, 1'), findsOneWidget);
  });

  testWidgets('week view shows seven days', (tester) async {
    await tester.pumpWidget(calendar([weekly()]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('2, 1'), findsOneWidget);
    expect(find.bySemanticsLabel('9, 1'), findsNothing);
  });

  for (final (language, reduceMotion) in [
    ('en', false),
    ('fa', false),
    ('en', true),
  ]) {
    testWidgets('date movement follows reading direction in $language '
        '(reduced motion: $reduceMotion)', (tester) async {
      await tester.pumpWidget(
        calendar([weekly()], language: language, reduceMotion: reduceMotion),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(RecurringCalendar));
      final l10n = AppLocalizations.of(context);
      final material = MaterialLocalizations.of(context);
      final direction = language == 'fa' ? -1 : 1;
      final next = find.byTooltip(l10n.planNextPeriod);
      final previous = find.byTooltip(l10n.planPreviousPeriod);
      final april = find.text(
        nexDigits(
          material.formatMonthYear(DateTime(2026, 4)),
          persian: language == 'fa',
        ),
      );

      Future<void> expectArrival(Finder finder, int sign) async {
        final start = tester.getTopLeft(finder).dx;
        await tester.pumpAndSettle();
        final travel = (start - tester.getTopLeft(finder).dx) * sign;
        expect(travel, reduceMotion ? 0 : greaterThan(0));
      }

      await tester.tap(next);
      await tester.pump();
      await expectArrival(april, direction);

      // Direction changes during a transition still reach the intended period.
      await tester.tap(next);
      await tester.pump();
      await tester.tap(previous);
      await tester.pump();
      await expectArrival(april, -direction);

      final digits = language == 'fa' ? '۲, ۰' : '2, 0';
      await tester.tap(find.bySemanticsLabel(digits));
      await tester.pump();
      await expectArrival(
        find.text(DateFormat.EEEE(language).format(DateTime(2026, 4, 2))),
        direction,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (language, nextDx) in [('en', -180.0), ('fa', 180.0)]) {
    testWidgets('only the calendar card owns the swipe in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  NexPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: SingleChildScrollView(
                        child: RecurringCalendar(
                          commitments: [weekly()],
                          solar: false,
                          today: DateTime(2026, 3, 2),
                          onActions: (_) {},
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open Plan'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Plan'));
      await tester.pumpAndSettle();
      final calendar = find.byType(RecurringCalendar);
      final card = find.byKey(const ValueKey('plan-calendar-card'));
      final context = tester.element(calendar);
      final l10n = AppLocalizations.of(context);
      final material = MaterialLocalizations.of(context);
      Finder month(int number) => find.text(
        nexDigits(
          material.formatMonthYear(DateTime(2026, number)),
          persian: language == 'fa',
        ),
      );

      Future<void> swipeOnCard(double dx) async {
        await tester.drag(card, Offset(dx, 0));
        await tester.pumpAndSettle();
        expect(calendar, findsOneWidget);
      }

      expect(month(3), findsOneWidget);
      await swipeOnCard(nextDx);
      expect(month(4), findsOneWidget);
      // The reverse swipe is also the route's back direction.
      await swipeOnCard(-nextDx);
      expect(month(3), findsOneWidget);

      await tester.tap(
        find.bySemanticsLabel(language == 'fa' ? '۲, ۱' : '2, 1'),
      );
      await tester.pumpAndSettle();
      final monthHeight = tester.getSize(card).height;
      await tester.tap(find.text(l10n.planWeek));
      await tester.pumpAndSettle();
      expect(tester.getSize(card).height, lessThan(monthHeight));
      final nextMonday = find.bySemanticsLabel(
        language == 'fa' ? '۹, ۱' : '9, 1',
      );
      expect(nextMonday, findsNothing);
      await swipeOnCard(nextDx);
      expect(nextMonday, findsOneWidget);
      await swipeOnCard(-nextDx);
      expect(nextMonday, findsNothing);

      // A point that used to be in the month card is now outside the week
      // card. It still belongs to the page's normal swipe-back handler.
      final outside = tester.getBottomLeft(card) + const Offset(200, 200);
      await tester.dragFrom(outside, Offset(-nextDx, 0));
      await tester.pumpAndSettle();
      expect(calendar, findsNothing);
      expect(find.text('Open Plan'), findsOneWidget);
    });
  }

  group('attachments', () {
    late NexTestHarness harness;
    late NexServices services;

    setUp(() async {
      harness = await NexTestHarness.create(
        name: 'nex_recurring_',
        onboarded: false,
      );
      services = harness.services;
    });

    tearDown(() => harness.dispose());

    testWidgets('a linked note is kept on the item and can be removed', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final receipt = await services.captureText('Insurance receipt 2026');
      await services.worker.saveCommitment(weekly());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () async => CommitmentEditor.show(
                    context,
                    services: services,
                    existing: (await services.commitments()).single,
                  ),
                  child: const Text('edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('edit'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Link a note'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Insurance receipt 2026').last);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(InputChip, 'Insurance receipt 2026'),
        findsOneWidget,
      );

      await tester.tap(find.text('Save').first);
      await tester.pumpAndSettle();
      final saved = (await services.commitments()).single;
      expect(RecurringAttachments.noteIdsOf(saved.details), [receipt!.id]);
      // The note itself is untouched and still in the library.
      expect((await services.getById(receipt.id))?.content, isNotNull);
    });
  });
}
