import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
import 'package:nex_client/widgets/planner/planner_logic.dart';
import 'package:nex_ui/nex_ui.dart';

final _viewport = find.byKey(const ValueKey('plan-month-viewport'));
final _loading = find.descendant(
  of: find.byKey(const ValueKey('plan-month-loading-slot')),
  matching: find.byType(LinearProgressIndicator),
);
final _heading = find.byKey(const ValueKey('plan-month-heading'));
Finder _grid(DateTime month) =>
    find.byKey(ValueKey('plan-month-grid-${month.toIso8601String()}'));

Future<void> _openSheet(
  WidgetTester tester, {
  required DateTime initial,
  bool solar = false,
  bool showSecondary = true,
  Locale locale = const Locale('en'),
  Size size = const Size(400, 800),
  double textScale = 1,
  ThemeData? theme,
  DateTime? today,
  DateTime Function()? clock,
  ValueChanged<DateTime?>? picked,
  Future<void> Function(PlanAgendaEntry)? openEntry,
  Future<void> Function(PlanPrivateGroup)? openPrivate,
  Future<Map<DateTime, List<PlanAgendaEntry>>> Function(DateTime, DateTime)?
  load,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => unawaited(
              nexShowPlannerMonthSheet(
                context,
                selectedDay: initial,
                today: today ?? initial,
                clock: clock,
                openEntry: openEntry,
                openPrivate: openPrivate,
                solar: solar,
                showSecondary: showSecondary,
                byDay: const {},
                loadMonth: load ?? (_, _) async => {},
              ).then((day) {
                picked?.call(day);
              }),
            ),
            child: const Text('Open calendar'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open calendar'));
  await tester.pump();
  await tester.pump(NexMotion.enter);
}

String _month(WidgetTester tester) => tester.widget<Text>(_heading).data!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      nexLatinFont,
    )..addFont(rootBundle.load('assets/fonts/Inter-subset.ttf'))).load();
    await (FontLoader(
      nexPersianFont,
    )..addFont(rootBundle.load('assets/fonts/VazirmatnVariable.ttf'))).load();
  });

  for (final locale in [const Locale('fa'), const Locale('en')]) {
    final persian = locale.languageCode == 'fa';
    final family = persian ? nexPersianFont : nexLatinFont;
    for (final (name, theme) in [
      ('light', nexLightTheme(fontFamily: family)),
      ('dark', nexSoftDarkTheme(fontFamily: family)),
      ('night', nexNightTheme(fontFamily: family)),
    ]) {
      for (final (width, scale) in [(390.0, 1.0), (320.0, 1.6), (320.0, 2.0)]) {
        testWidgets(
          'month dates have a larger primary and separated secondary: ${locale.languageCode} '
          '$name ${width}dp x$scale',
          (tester) async {
            final day = DateTime(2025, 3, 20);
            await _openSheet(
              tester,
              initial: day,
              solar: true,
              locale: locale,
              size: Size(width, 844),
              textScale: scale,
              theme: theme,
            );
            await tester.pumpAndSettle();
            final cell = find.byKey(
              ValueKey('plan-month-day-${day.toIso8601String()}'),
            );
            final primary = find.descendant(
              of: cell,
              matching: find.text('۳۰'),
            );
            final secondary = find.byKey(
              ValueKey('plan-gregorian-${day.toIso8601String()}'),
            );
            expect(primary, findsOneWidget);
            expect(secondary, findsOneWidget);
            final mainSize = tester.widget<Text>(primary).style!.fontSize!;
            final subStyle = tester.widget<Text>(secondary).style!;
            final subSize = subStyle.fontSize!;
            expect(subStyle.fontWeight, FontWeight.w300);
            expect(
              subStyle.fontVariations,
              contains(const FontVariation('wght', 300)),
            );
            expect(subStyle.color!.a, closeTo(.88, 0.001));
            final ordinary = find.byKey(
              ValueKey(
                'plan-gregorian-${DateTime(2025, 3, 19).toIso8601String()}',
              ),
            );
            final ordinaryStyle = tester.widget<Text>(ordinary).style!;
            expect(ordinaryStyle.color!.a, closeTo(.70, 0.001));
            expect(mainSize, theme.textTheme.titleSmall!.fontSize);
            expect(mainSize, greaterThan(theme.textTheme.bodySmall!.fontSize!));
            expect(subSize, lessThan(mainSize));
            final mainRect = tester.getRect(primary);
            final subRect = tester.getRect(secondary);
            final cellRect = tester.getRect(cell);
            expect(subRect.top, greaterThan(mainRect.bottom));
            expect(subRect.center.dx, closeTo(mainRect.center.dx, 0.5));
            expect(mainRect.top, greaterThanOrEqualTo(cellRect.top));
            expect(subRect.bottom, lessThan(cellRect.bottom - 5));
            expect(mainRect.left, greaterThanOrEqualTo(cellRect.left));
            expect(subRect.right, lessThanOrEqualTo(cellRect.right));
            // The calendar retains its ordinary scrim; only Home layout
            // is exempt from dimming.
            expect(
              ModalRoute.of(tester.element(cell))!.barrierColor,
              isNot(Colors.transparent),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final solar in [true, false]) {
    testWidgets(
      'calendar-specific digits and optional secondary date ($solar)',
      (tester) async {
        final day = DateTime(2025, 3, 20);
        await _openSheet(
          tester,
          initial: day,
          solar: solar,
          locale: const Locale('fa'),
        );
        await tester.pumpAndSettle();
        final secondary = find.byKey(
          ValueKey('plan-gregorian-${day.toIso8601String()}'),
        );
        if (solar) {
          expect(tester.widget<Text>(secondary).data, '20');
        } else {
          expect(secondary, findsNothing);
          expect(
            tester
                .widget<Text>(
                  find.byKey(ValueKey('plan-persian-${day.toIso8601String()}')),
                )
                .data,
            '۳۰',
          );
          expect(
            find.descendant(
              of: find.byKey(
                ValueKey('plan-month-day-${day.toIso8601String()}'),
              ),
              matching: find.text('20'),
            ),
            findsOneWidget,
          );
        }
      },
    );
  }
  testWidgets('secondary calendars can be hidden', (t) async {
    final day = DateTime(2025, 3, 20);
    await _openSheet(t, initial: day, showSecondary: false);
    await t.pumpAndSettle();
    expect(
      find.byKey(ValueKey('plan-persian-${day.toIso8601String()}')),
      findsNothing,
    );
  });
  testWidgets(
    'six fixed rows and no jump during loading, swipe and accessible steps',
    (tester) async {
      final pending = <Completer<Map<DateTime, List<PlanAgendaEntry>>>>[];
      await _openSheet(
        tester,
        initial: DateTime(2026, 2, 15),
        load: (_, _) {
          final load = Completer<Map<DateTime, List<PlanAgendaEntry>>>();
          pending.add(load);
          return load.future;
        },
      );
      expect(pending, hasLength(1));
      final bounds = tester.getRect(_viewport);
      expect(_loading, findsOneWidget);
      pending.first.complete({});
      await tester.pumpAndSettle();
      expect(tester.getRect(_viewport), bounds);
      expect(_month(tester), 'February 2026');
      final old = _grid(DateTime(2026, 2));
      final original = tester.getCenter(old).dx;
      expect(find.byIcon(Icons.navigate_next), findsNothing);
      expect(find.byIcon(Icons.navigate_before), findsNothing);
      final drag = await tester.startGesture(tester.getCenter(_viewport));
      await drag.moveBy(const Offset(-50, 0));
      await drag.moveBy(const Offset(-240, 0));
      await tester.pump();
      expect(tester.getCenter(old).dx, lessThan(original));
      expect(tester.getRect(_viewport), bounds);
      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(_month(tester), 'March 2026');
      expect(_loading, findsOneWidget);
      expect(tester.getRect(_viewport), bounds);
      expect(pending, hasLength(2));

      // A previous month's late reply must not clear the active loading slot.
      final heading = find
          .ancestor(
            of: _heading,
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.onIncrease != null,
            ),
          )
          .first;
      tester.widget<Semantics>(heading).properties.onIncrease!();
      await tester.pump();
      await tester.pump(NexMotion.standard);
      expect(_month(tester), 'April 2026');
      expect(pending, hasLength(3));
      pending[1].complete({});
      await tester.pump();
      expect(_loading, findsOneWidget);
      expect(tester.getRect(_viewport), bounds);
      pending[2].complete({});
      await tester.pumpAndSettle();
      expect(_loading, findsNothing);
      expect(tester.getRect(_viewport), bounds);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RTL swipe crosses Jalali year by one month, with fixed geometry',
    (tester) async {
      await _openSheet(
        tester,
        initial: DateTime(2026, 3, 15),
        solar: true,
        locale: const Locale('fa'),
      );
      await tester.pumpAndSettle();
      expect(_month(tester), 'اسفند ۱۴۰۴');
      final bounds = tester.getRect(_viewport);
      await tester.fling(_viewport, const Offset(210, 0), 1200);
      await tester.pumpAndSettle();
      expect(_month(tester), 'فروردین ۱۴۰۵');
      expect(tester.getRect(_viewport), bounds);
      await tester.fling(_viewport, const Offset(-210, 0), 1200);
      await tester.pumpAndSettle();
      expect(_month(tester), 'اسفند ۱۴۰۴');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reduced motion waits until swipe release and switches in place',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _openSheet(tester, initial: DateTime(2026, 2, 15));
      await tester.pumpAndSettle();
      final old = _grid(DateTime(2026, 2));
      final bounds = tester.getRect(old);
      final swipe = await tester.startGesture(tester.getCenter(_viewport));
      await swipe.moveBy(const Offset(-150, 0));
      await tester.pump();
      expect(tester.getRect(old), bounds);
      await swipe.up();
      await tester.pumpAndSettle();
      expect(_month(tester), 'March 2026');
      expect(tester.getRect(_grid(DateTime(2026, 3))), bounds);
    },
  );
  final panel = find.byKey(const ValueKey('plan-month-panel'));
  final list = find.byKey(const ValueKey('plan-month-scroll'));
  Finder cell(DateTime day) =>
      find.byKey(ValueKey('plan-month-day-${day.toIso8601String()}'));
  Future<void> expand(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.drag(_heading, const Offset(0, -190));
    await tester.pumpAndSettle();
  }

  testWidgets('panel continues moving on the first frame after release', (
    t,
  ) async {
    await _openSheet(t, initial: DateTime(2026, 2, 15));
    await t.pumpAndSettle();
    for (final sign in [-1.0, 1.0]) {
      final drag = await t.startGesture(t.getCenter(_heading));
      await drag.moveBy(Offset(0, sign * 100));
      await t.pump();
      final released = t.getRect(panel).top;
      await drag.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect((t.getRect(panel).top - released) * sign, greaterThan(2));
      await t.pumpAndSettle();
    }
  });

  testWidgets(
    'empty month expands to the safe area and closes one stop per swipe',
    (t) async {
      t.view.padding = const FakeViewPadding(top: 30, bottom: 18);
      final feb = DateTime(2024, 2, 29);
      await _openSheet(
        t,
        initial: feb,
        load: (from, to) async => {
          feb: [
            PlanAgendaEntry(
              id: 'daily',
              title: 'Nudge',
              at: feb,
              kind: PlanEntryKind.dailyNudge,
              isOptional: true,
            ),
          ],
        },
      );
      await t.pumpAndSettle();
      final compact = t.getRect(panel);
      expect(find.text('Month events'), findsNothing);
      expect(find.text('Tomorrow'), findsNothing);
      await t.fling(_viewport, const Offset(0, -180), 950);
      await t.pumpAndSettle();
      expect(t.getRect(panel).top, 30);
      expect(t.getRect(panel).bottom, 782);
      expect(find.text('No events this month'), findsOneWidget);
      expect(find.text('Nudge'), findsNothing);
      await t.fling(_viewport, const Offset(-230, 0), 1000);
      await t.pumpAndSettle();
      expect(_month(t), 'March 2024');
      expect(t.getRect(panel).top, 30);
      await t.drag(list, const Offset(0, 130));
      await t.pumpAndSettle();
      expect(t.getRect(panel), compact);
      expect(find.text('Month events'), findsNothing);
      await t.drag(_viewport, const Offset(0, 160));
      await t.pumpAndSettle();
      expect(panel, findsNothing);
    },
  );

  testWidgets('only the explicit day action returns a date', (t) async {
    final picks = <DateTime?>[];
    final target = DateTime(2024, 2, 29);
    await _openSheet(
      t,
      initial: DateTime(2023, 12, 12),
      today: target,
      picked: picks.add,
    );
    await expand(t);
    await t.tap(find.text('This month'));
    await t.pumpAndSettle();
    expect(_month(t), 'February 2024');
    expect(picks, isEmpty);
    expect(find.text('Month events'), findsOneWidget);
    await t.tap(cell(target));
    await t.pumpAndSettle();
    expect(picks, isEmpty);
    expect(find.text('No events this day'), findsOneWidget);
    expect(find.text('This month'), findsNothing);
    await t.tap(cell(target));
    await t.pumpAndSettle();
    expect(find.text('Go to day plan'), findsNothing);
    await t.tap(cell(target));
    await t.pumpAndSettle();
    await t.tap(find.text('Go to day plan'));
    await t.pumpAndSettle();
    expect(picks, [target]);
    expect(panel, findsNothing);
  });

  testWidgets('partial results, retry and errors never claim an empty month', (
    t,
  ) async {
    final day = DateTime(2026, 1, 20);
    var reads = 0;
    await _openSheet(
      t,
      initial: day,
      load: (_, _) async {
        reads++;
        if (reads == 1) {
          throw PlanMonthIncomplete({
            day: [
              PlanAgendaEntry(
                id: '1',
                title: 'Still available',
                kind: PlanEntryKind.noteReminder,
                at: day,
              ),
            ],
          });
        }
        if (reads == 2) throw StateError('read failed');
        return {};
      },
    );
    await expand(t);
    expect(find.text('Still available'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      expect(find.text('No events this month'), findsNothing);
      await t.tap(find.text('Try again'));
      await t.pumpAndSettle();
    }
    expect(find.text('No events this month'), findsOneWidget);
    expect(reads, 3);
  });

  testWidgets(
    'sorted days, boundaries, privacy, statuses and alert markers share a snapshot',
    (t) async {
      final day = DateTime(2026, 3, 1);
      PlanAgendaEntry secret(String id) => PlanAgendaEntry(
        id: id,
        title: 'Secret amount',
        at: day,
        kind: PlanEntryKind.moduleDue,
        moduleDue: PlanModuleDue(
          id: id,
          moduleId: 'medicine',
          moduleTitle: 'Medicine',
          recordKind: 'dose',
          recordId: id,
          at: day,
          kind: 'dose',
          isSensitive: true,
          title: 'Secret dose',
        ),
      );
      final due = DateTime(2026, 3, 2, 10);
      final event = PlanAgendaEntry(
        id: 'due',
        title: 'Renew',
        kind: PlanEntryKind.recurring,
        at: due,
      );
      PlanPrivateGroup? tapped;
      await _openSheet(
        t,
        initial: DateTime(2026, 3, 2),
        size: const Size(420, 1300),
        openPrivate: (g) async {
          tapped = g;
        },
        load: (_, _) async => {
          day: [
            event,
            event,
            PlanAgendaEntry(
              id: 'other',
              title: 'Outside',
              kind: PlanEntryKind.noteReminder,
              at: DateTime(2026, 4),
            ),
            PlanAgendaEntry(
              id: 'past',
              title: 'Overdue task',
              kind: PlanEntryKind.noteReminder,
              at: DateTime(2026, 3, 1, 13),
              isOverdue: true,
            ),
            PlanAgendaEntry(
              id: 'alert',
              title: 'Heads up',
              kind: PlanEntryKind.recurring,
              at: DateTime(2026, 3, 1, 10),
              isAdvanceAlert: true,
              actualDueAt: due,
            ),
            secret('a'),
            secret('b'),
            PlanAgendaEntry(
              id: 'completed',
              title: 'Checked off',
              kind: PlanEntryKind.noteReminder,
              at: DateTime(2026, 3, 1, 11),
              isDone: true,
            ),
          ],
        },
      );
      await expand(t);
      expect(find.textContaining('Secret'), findsNothing);
      expect(find.text('Outside'), findsNothing);
      expect(find.text('Renew'), findsOneWidget);
      expect(find.text('All day'), findsOneWidget);
      expect(find.textContaining('Advance alert'), findsOneWidget);
      expect(find.textContaining('Overdue'), findsNWidgets(2));
      expect(find.textContaining('Done'), findsOneWidget);
      expect(t.widget<Semantics>(cell(day)).properties.label, endsWith(', 4'));
      final titles = [
        'Medicine',
        'Heads up',
        'Checked off',
        'Overdue task',
        'Renew',
      ];
      final y = titles
          .map((title) => t.getCenter(find.text(title)).dy)
          .toList();
      expect(y, orderedEquals(y.toList()..sort()));
      await t.tap(find.text('Medicine'));
      await t.pumpAndSettle();
      expect(tapped?.count, 2);
    },
  );

  testWidgets(
    'dense agenda is lazy, scroll wins, returning from details reloads without a jump',
    (t) async {
      final day = DateTime(2026, 12, 15);
      var reads = 0;
      String? opened;
      final back = Completer<void>();
      await _openSheet(
        t,
        initial: day,
        load: (_, _) async {
          reads++;
          return {
            day: List.generate(
              2000,
              (i) => PlanAgendaEntry(
                id: '$i',
                kind: PlanEntryKind.noteReminder,
                at: day.add(Duration(seconds: i)),
                title: 'Event $i v$reads',
              ),
            ),
          };
        },
        openEntry: (entry) async {
          opened = entry.id;
          await back.future;
        },
      );
      await expand(t);
      final events = find.textContaining('Event ');
      expect(events.evaluate().length, inInclusiveRange(1, 30));
      await t.drag(list, const Offset(0, -480));
      await t.pumpAndSettle();
      final controller = t.widget<CustomScrollView>(list).controller!;
      final offset = controller.offset;
      expect(offset, greaterThan(200));
      await t.tap(events.hitTestable().first);
      await t.pump();
      expect(opened, isNotNull);
      back.complete();
      await t.pumpAndSettle();
      expect(reads, 2);
      expect(find.text('Event $opened v2'), findsOneWidget);
      expect(controller.offset, offset);
      expect(_month(t), 'December 2026');
      await t.drag(list, const Offset(0, 900));
      await t.pumpAndSettle();
      expect(controller.offset, 0);
      expect(t.getRect(panel).top, 0);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.getRect(panel).top, greaterThan(0));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(panel, findsNothing);
    },
  );

  testWidgets(
    'small RTL screen with large text scrolls through the calendar to the agenda without motion',
    (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final day = DateTime(2025, 3, 20);
      await _openSheet(
        t,
        initial: day,
        solar: true,
        locale: const Locale('fa'),
        size: const Size(320, 480),
        textScale: 2,
        load: (from, to) async {
          expect(to, day);
          return {
            day: [
              PlanAgendaEntry(
                id: 'last',
                title: 'آخرین روز اسفند',
                at: day,
                kind: PlanEntryKind.archiveReturn,
              ),
            ],
          };
        },
      );
      await t.pumpAndSettle();
      expect(cell(day).hitTestable(), findsOneWidget);
      expect(
        t.getRect(cell(day)).bottom,
        lessThanOrEqualTo(t.getRect(panel).bottom),
      );
      await expand(t);
      expect(t.getRect(panel).top, 0);
      await t.drag(list, const Offset(0, -800));
      await t.pumpAndSettle();
      expect(find.text('آخرین روز اسفند').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('expanded agenda ignores an older reply after a year change', (
    t,
  ) async {
    final dec = DateTime(2026, 12);
    final jan = DateTime(2027);
    final pending = Completer<PlanMonthDays>();
    PlanMonthDays event(DateTime at, String title) => {
      at: [
        PlanAgendaEntry(
          id: 'moved',
          title: title,
          kind: PlanEntryKind.noteReminder,
          at: at,
        ),
      ],
    };
    await _openSheet(
      t,
      initial: dec,
      load: (from, _) async =>
          from == dec ? pending.future : event(jan, 'Rescheduled'),
    );
    await t.drag(_viewport, const Offset(0, -180));
    await t.pump();
    await t.pump(NexMotion.enter);
    expect(find.text('Loading events…'), findsOneWidget);
    expect(find.text('No events this month'), findsNothing);
    await t.fling(_viewport, const Offset(-220, 0), 1100);
    await t.pumpAndSettle();
    expect(find.text('Rescheduled'), findsOneWidget);
    pending.complete(event(dec, 'Stale'));
    await t.pumpAndSettle();
    expect(_month(t), 'January 2027');
    expect(find.text('Stale'), findsNothing);
    expect(find.text('Rescheduled'), findsOneWidget);
    expect(t.widget<Semantics>(cell(jan)).properties.label, endsWith(', 1'));
  });
  testWidgets(
    'minutes update visible deadlines without querying sources or disturbing details',
    (t) async {
      var now = DateTime(2026, 1, 7, 10);
      final day = DateUtils.dateOnly(now);
      final due = now.add(const Duration(minutes: 4));
      var reads = 0;
      final back = Completer<void>();
      await _openSheet(
        t,
        initial: day,
        clock: () => now,
        openEntry: (_) => back.future,
        load: (_, _) async {
          reads++;
          return {
            day: [
              PlanAgendaEntry(
                id: 'one',
                kind: PlanEntryKind.noteReminder,
                at: due,
                title: 'Clock test',
              ),
            ],
          };
        },
      );
      Future<void> advance(int minutes) async {
        now = now.add(Duration(minutes: minutes));
        await t.pump(Duration(minutes: minutes));
        await t.pump(const Duration(milliseconds: 300));
        await t.pumpAndSettle();
      }

      await advance(3);
      await expand(t);
      expect(find.textContaining('Overdue'), findsNothing);
      await advance(2);
      expect(find.textContaining('Overdue'), findsOneWidget);
      await t.tap(find.text('Clock test'));
      await t.pump();
      await advance(3);
      expect(reads, 1);
      back.complete();
      await t.pumpAndSettle();
      expect(reads, 2);
      await advance(24 * 60);
      expect(reads, 3);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('last day in sixth row can be picked before expanding at 2x', (
    t,
  ) async {
    final day = DateTime(2026, 3, 31);
    DateTime? picked;
    await _openSheet(
      t,
      initial: DateTime(2026, 3, 1),
      size: const Size(320, 480),
      textScale: 2,
      picked: (day) => picked = day,
    );
    await t.pumpAndSettle();
    expect(cell(day).hitTestable(), findsOneWidget);
    expect(
      t.getRect(cell(day)).bottom,
      lessThanOrEqualTo(t.getRect(panel).bottom + .001),
    );
    await t.tap(cell(day));
    await t.pumpAndSettle();
    expect(picked, isNull);
    await t.tap(find.text('Go to day plan').hitTestable());
    await t.pumpAndSettle();
    expect(picked, day);
  });
}
