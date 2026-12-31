import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/cheques/module.dart';
import 'package:nex_client/modules/habits/module.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_client/widgets/planner/planner_module_loader.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  group('PlanHub widget behavior', () {
    testWidgets(
      'shows secondary date by default and respects Settings toggle',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': true},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 11, 0); // 3 Dey 1405

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fa'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('۲۴ دسامبر'), findsOneWidget);
        expect(harness.preferences.showSecondaryCalendar, isTrue);

        await harness.preferences.setSecondaryCalendar(false);
        await tester.pumpAndSettle();
        expect(find.text('۲۴ دسامبر'), findsNothing);
      },
    );

    testWidgets(
      'Flow and Timeline share quiet days and only preview real next days',
      (t) async {
        final h = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(h.dispose);
        final now = DateTime.now();
        DateTime day(int offset) =>
            DateTime(now.year, now.month, now.day + offset);
        final quiet = find.text('A quiet, open day');
        final preview = find.byKey(const ValueKey('plan-tomorrow-toggle'));
        Future<void> tap(Finder f) async {
          await t.tap(f);
          await t.pumpAndSettle();
        }

        await t.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: h.services, clock: () => now),
          ),
        );
        expect(quiet, findsNothing);
        await t.pumpAndSettle();
        final card = find
            .ancestor(of: quiet, matching: find.byType(NexSurface))
            .first;
        final rect = t.getRect(card);
        expect(
          rect.width,
          t.getSize(find.byType(Scaffold).first).width - 2 * NexSpacing.md,
        );
        expect(preview, findsNothing);
        await tap(find.text('Timeline'));
        expect(t.getRect(card), rect);
        expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
        expect(find.text('New plan'), findsNothing);
        final n = (await h.services.captureText('Returns tomorrow'))!;
        await h.services.setAside(
          n.id,
          until: day(1).add(const Duration(hours: 12)).toUtc(),
        );
        final next = (await h.services.captureText('Later'))!;
        await h.services.setDueAt(
          next.id,
          day(2).add(const Duration(hours: 12)).toUtc(),
        );
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(find.text('Tomorrow'), findsOneWidget);
        await tap(preview);
        expect(find.text('Open tomorrow'), findsNothing);
        await tap(
          find.byKey(ValueKey('plan-ribbon-day-${day(1).toIso8601String()}')),
        );
        expect(
          find.byKey(const ValueKey('plan-allday-toggle')),
          findsOneWidget,
        );
        expect(quiet, findsNothing);
        expect(find.text('Next day'), findsOneWidget);
        await tap(find.text('Flow'));
        expect(quiet, findsNothing);
        await tap(
          find.byKey(ValueKey('plan-ribbon-day-${day(2).toIso8601String()}')),
        );
        expect(preview, findsNothing);
      },
    );

    testWidgets('Flow is default and switches to Timeline in one tap', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 11, 0);
      final note = (await harness.services.captureText('Design review'))!;
      await harness.services.setDueAt(
        note.id,
        DateTime(2026, 12, 24, 14, 0).toUtc(),
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Design review'), findsWidgets);
      expect(find.textContaining('Now · 11:00'), findsNothing);

      await tester.tap(find.text('Timeline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Now · 11:00'), findsOneWidget);
      expect(find.text('Design review'), findsWidgets);
    });

    testWidgets('Quick Add creates a real reminder and updates the day', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 10, 0);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('planner-quick-add-input')),
        'Buy coffee beans',
      );
      await tester.tap(find.byKey(const ValueKey('planner-quick-add-submit')));
      await tester.pumpAndSettle();

      expect(find.text('Buy coffee beans'), findsWidgets);
      final stored = await harness.services.planNotes(
        DateTime(2026, 12, 24),
        DateTime(2026, 12, 25),
      );
      expect(stored.map((n) => n.content), contains('Buy coffee beans'));
    });

    testWidgets('masks sensitive module dues and connects active modules', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': false},
      );
      addTearDown(harness.dispose);
      await harness.preferences.setModuleOn(
        const ChequeManagerModule().id,
        true,
      );
      await harness.preferences.setModuleOn(const HabitsModule().id, true);
      final fixed = DateTime(2026, 12, 24, 10, 0);

      final chequeStore = NexModuleStore(
        harness.services,
        const ChequeManagerModule().id,
      );
      await chequeStore.put('cheque', 'ch-secret', {
        'v': 1,
        'bank': 'Mellat',
        'account': '',
        'number': '100200',
        'sayad': '',
        'note': '',
        'direction': 'outgoing',
        'purpose': 'payment',
        'unit': 'toman',
        'status': 'active',
        'sayadState': 'unknown',
        'due': '2026-12-24',
        'followUp': '',
        'amountRial': 98000000,
        'person': {'name': 'Mr. Hidden'},
        'events': <Object?>[],
        'remind': false,
        'reminderDays': <int>[],
        'minutes': 540,
      });

      final habitStore = NexModuleStore(
        harness.services,
        const HabitsModule().id,
      );
      await habitStore.put('habit', 'h-walk', {
        'name': 'Morning walk',
        'schedule': 'daily',
        'createdAt': '2026-12-01T00:00:00.000',
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PlanHub(services: harness.services, clock: () => fixed),
        ),
      );
      await tester.pumpAndSettle();

      // Sensitive cheque title, person name, and amount must NEVER appear.
      expect(find.textContaining('Secret Cheque'), findsNothing);
      expect(find.textContaining('Mr. Hidden'), findsNothing);
      expect(find.textContaining('98,000'), findsNothing);
      expect(find.textContaining('9,800'), findsNothing);
      expect(
        find.byKey(const ValueKey('plan-private-cheques')),
        findsOneWidget,
      );
      // Non-sensitive habits module shows cleanly.
      expect(find.textContaining('Habits'), findsWidgets);
    });

    testWidgets(
      'shows overlap and overdue review pills requiring confirmation',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 9, 0);

        final a = (await harness.services.captureText('Meeting A'))!;
        await harness.services.setDueAt(
          a.id,
          DateTime(2026, 12, 24, 14, 0).toUtc(),
        );
        final b = (await harness.services.captureText('Meeting B'))!;
        await harness.services.setDueAt(
          b.id,
          DateTime(2026, 12, 24, 14, 15).toUtc(),
        );
        final ov = (await harness.services.captureText('Old errand'))!;
        await harness.services.setDueAt(
          ov.id,
          DateTime(2026, 12, 22, 11, 0).toUtc(),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('plan-conflict-pill')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('plan-overdue-pill')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('plan-conflict-pill')));
        await tester.pumpAndSettle();
        expect(find.text('Time overlaps'), findsOneWidget);
        // Nothing moved merely by opening review.
        expect(
          (await harness.db.getById(b.id))!.dueAt!.toLocal(),
          DateTime(2026, 12, 24, 14, 15),
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('plan-overdue-pill')));
        await tester.pumpAndSettle();
        expect(find.text('Overdue review'), findsOneWidget);
        expect(find.text('Old errand'), findsOneWidget);
      },
    );

    testWidgets('renders cleanly on 320px Persian RTL Jalali across themes', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final harness = await NexTestHarness.create(
        preferences: {'appearance.solar_calendar': true},
      );
      addTearDown(harness.dispose);
      final fixed = DateTime(2026, 12, 24, 11, 0);

      for (final theme in [
        nexSoftLightTheme(fontFamily: nexPersianFont),
        nexSoftDarkTheme(fontFamily: nexPersianFont),
        nexOledNightTheme(fontFamily: nexPersianFont),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: const Locale('fa'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RecurringScreen(services: harness.services, asPlan: true),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('plan-quick-add-fab')),
          findsOneWidget,
        );
      }
      expect(fixed.year, 2026);
    });

    testWidgets(
      'Quick Add preserves weekly/monthly cadence and manual repeat override',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        final fixed = DateTime(2026, 12, 24, 10, 0);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        // Weekly phrase -> NexCadence.weeks
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Team sync weekly',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        // Monthly phrase -> NexCadence.months
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Building fee monthly',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        // Daily phrase manually overridden to Monthly -> NexCadence.months
        await tester.tap(find.byKey(const ValueKey('plan-quick-add-fab')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('planner-quick-add-input')),
          'Stretch daily',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-repeat')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-repeat')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('planner-quick-add-submit')),
        );
        await tester.pumpAndSettle();

        final commitments = await harness.services.commitments();
        final byTitle = {for (final c in commitments) c.title: c.cadence};
        expect(byTitle['Team sync weekly'], NexCadence.weeks);
        expect(byTitle['Building fee monthly'], NexCadence.months);
        expect(byTitle['Stretch daily'], NexCadence.months);
      },
    );

    testWidgets(
      'bulk overdue move skips items when target day is full instead of forcing past/conflicting times',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        // Late evening with only 21:00..22:00 remaining, already blocked.
        final fixed = DateTime(2026, 12, 24, 21, 0);
        final blocker = (await harness.services.captureText('Late block'))!;
        await harness.services.setDueAt(
          blocker.id,
          DateTime(2026, 12, 24, 21, 15).toUtc(),
        );
        final blocker2 = (await harness.services.captureText('Late block 2'))!;
        await harness.services.setDueAt(
          blocker2.id,
          DateTime(2026, 12, 24, 21, 30).toUtc(),
        );
        final overdue = (await harness.services.captureText('Unmoved task'))!;
        final originalAt = DateTime(2026, 12, 22, 10, 0);
        await harness.services.setDueAt(overdue.id, originalAt.toUtc());

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanHub(services: harness.services, clock: () => fixed),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('plan-overdue-pill')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move selected to today'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move'));
        await tester.pumpAndSettle();

        // Must stay on its original overdue time (never forced into past/overlap).
        expect(
          (await harness.db.getById(overdue.id))!.dueAt!.toLocal(),
          originalAt,
        );
        expect(find.textContaining('0 moved; 1 stayed'), findsOneWidget);
      },
    );

    testWidgets(
      'PlanModuleDuesLoader clears disabled modules immediately and preserves active ones on partial refresh',
      (tester) async {
        final harness = await NexTestHarness.create(
          preferences: {'appearance.solar_calendar': false},
        );
        addTearDown(harness.dispose);
        await harness.preferences.setModuleOn(
          const ChequeManagerModule().id,
          true,
        );
        await harness.preferences.setModuleOn(const HabitsModule().id, true);

        final chequeStore = NexModuleStore(
          harness.services,
          const ChequeManagerModule().id,
        );
        await chequeStore.put('cheque', 'ch-live', {
          'v': 1,
          'bank': 'Mellat',
          'account': '',
          'number': '100200',
          'sayad': '',
          'note': '',
          'direction': 'outgoing',
          'purpose': 'payment',
          'unit': 'toman',
          'status': 'active',
          'sayadState': 'unknown',
          'due': '2026-12-24',
          'followUp': '',
          'amountRial': 50000000,
          'person': {'name': 'Private Party'},
          'events': <Object?>[],
          'remind': false,
          'reminderDays': <int>[],
          'minutes': 540,
        });

        List<PlanModuleDue> latest = const [];
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlanModuleDuesLoader(
              services: harness.services,
              from: DateTime(2026, 12, 1),
              to: DateTime(2026, 12, 31),
              builder: (context, dues, hasErrors, loading, retry) {
                latest = dues;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latest.where((d) => d.moduleId == 'cheques'), hasLength(1));
        expect(latest.single.title, isEmpty);
        expect(latest.single.isSensitive, isTrue);

        // Trigger a write in habits while cheques stays enabled.
        final habitStore = NexModuleStore(
          harness.services,
          const HabitsModule().id,
        );
        await habitStore.put('habit', 'h1', {
          'name': 'Read',
          'schedule': 'daily',
          'createdAt': '2026-12-01T00:00:00.000',
        });
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        // Cheques must NOT be dropped by a partial habits update.
        expect(latest.where((d) => d.moduleId == 'cheques'), hasLength(1));

        // Disabling cheques clears its entries immediately.
        await harness.preferences.setModuleOn(
          const ChequeManagerModule().id,
          false,
        );
        await tester.pump();
        expect(latest.where((d) => d.moduleId == 'cheques'), isEmpty);
      },
    );
  });
}
