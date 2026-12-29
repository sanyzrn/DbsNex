import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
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
                today: initial,
                solar: solar,
                showSecondary: showSecondary,
                byDay: const {},
                loadMonth: load ?? (_, _) async => {},
              ),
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
          'month dates are smaller, stacked and separated: ${locale.languageCode} '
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
            expect(mainSize, lessThan(theme.textTheme.titleSmall!.fontSize!));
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
  testWidgets('six fixed rows and no jump during loading, arrows slide', (
    tester,
  ) async {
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
    final next = find.byTooltip('Next');
    await tester.tap(next);
    await tester.pump();
    await tester.pump(NexMotion.standard ~/ 2);
    expect(tester.getCenter(old).dx, lessThan(original));
    expect(tester.getRect(_viewport), bounds);
    await tester.pump(NexMotion.standard);
    expect(_month(tester), 'March 2026');
    expect(_loading, findsOneWidget);
    expect(tester.getRect(_viewport), bounds);
    expect(pending, hasLength(2));

    // A previous month's late reply must not clear the active loading slot.
    await tester.tap(next);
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
  });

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
}
