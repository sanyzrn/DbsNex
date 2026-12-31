import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/plan_calendar_model.dart';
import 'package:nex_client/widgets/planner/planner_logic.dart';
import 'package:nex_client/widgets/planner/planner_month_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'support/nex_harness.dart';

class _SlowMonthStore extends InMemorySharedPreferencesStore {
  _SlowMonthStore() : super.withData({});
  final finish = Completer<void>();
  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (key.endsWith('plan.month.hiddenSources')) await finish.future;
    return super.setValue(valueType, key, value);
  }
}

void main() {
  testWidgets(
    'source choices project one month snapshot and survive reopening',
    (t) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setModuleOn('habits', true);
      await h.preferences.setModuleOn('medicine', true);
      await h.preferences.setModuleOn('parking', false);
      t.view.physicalSize = const Size(390, 1100);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final day = DateTime(2026, 1, 2);
      final charge = NexCommitment(
        id: 'bill',
        title: 'Studio rent',
        cadence: NexCadence.months,
        every: 1,
        dueAt: day,
        createdAt: day,
        updatedAt: day,
        details: const {'amountMinor': 987654},
      );
      final bill = PlanAgendaEntry(
        id: 'bill',
        kind: PlanEntryKind.recurring,
        at: day,
        title: charge.title,
        commitment: charge,
      );
      expect(isPlanEntrySensitive(bill), isTrue);
      expect(canRescheduleInBulk(bill), isFalse);
      PlanAgendaEntry tool(String id, String title) => PlanAgendaEntry(
        id: id,
        kind: PlanEntryKind.moduleDue,
        at: day,
        title: title,
        moduleDue: PlanModuleDue(
          id: id,
          moduleId: id,
          moduleTitle: id,
          recordId: id,
          recordKind: 'record',
          at: day,
          kind: 'due',
          title: title,
          isSensitive: id == 'medicine',
        ),
      );
      final snapshot = {
        day: [
          bill,
          PlanAgendaEntry(
            id: 'alert',
            kind: PlanEntryKind.recurring,
            at: day,
            title: charge.title,
            commitment: charge,
            isAdvanceAlert: true,
          ),
          PlanAgendaEntry(
            id: 'note',
            kind: PlanEntryKind.noteReminder,
            at: day,
            title: 'Meeting',
          ),
          tool('habits', 'Water'),
          tool('medicine', 'Hidden prescription'),
        ],
      };
      var loads = 0;
      DateTime? picked;
      await t.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                child: const Text('Open'),
                onPressed: () async {
                  picked = await nexShowPlannerMonthSheet(
                    context,
                    services: h.services,
                    selectedDay: day,
                    today: day,
                    solar: false,
                    showSecondary: true,
                    byDay: snapshot,
                    loadMonth: (_, _) async {
                      loads++;
                      return snapshot;
                    },
                  );
                },
              ),
            ),
          ),
        ),
      );
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> open() async {
        await tap(find.text('Open'));
        await t.drag(key('plan-month-viewport'), const Offset(0, -230));
        await t.pumpAndSettle();
      }

      final cell = key('plan-month-day-${day.toIso8601String()}');
      String label() => t.widget<Semantics>(cell).properties.label!;
      final filters = key('plan-month-filters');
      final save = key('month-sources-save');
      await open();
      expect(label(), endsWith('4'));
      expect(find.text('Studio rent'), findsNWidgets(2));
      expect(find.textContaining('987654'), findsNothing);
      expect(find.text('Hidden prescription'), findsNothing);
      expect(find.text('Water'), findsOneWidget);
      final height = t.getSize(key('plan-month-panel')).height;
      await tap(filters);
      expect(find.text('Modules'), findsOneWidget);
      expect(key('month-source-parking'), findsNothing);
      await tap(key('month-source-habits'));
      await tap(key('month-source-recurring'));
      // Dismiss only the filter sheet while the preference write is pending.
      final previous = SharedPreferencesStorePlatform.instance;
      final slow = _SlowMonthStore();
      addTearDown(() => SharedPreferencesStorePlatform.instance = previous);
      SharedPreferencesStorePlatform.instance = slow;
      await tap(save);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(save, findsNothing);
      expect(label(), endsWith('4'));
      slow.finish.complete();
      await t.pumpAndSettle();
      expect(label(), endsWith('2'));
      expect(find.text('Studio rent'), findsNothing);
      expect(find.text('Water'), findsNothing);
      expect(find.text('Meeting'), findsOneWidget);
      expect(loads, 1);
      expect(
        (await NexPreferences.load()).hiddenMonthSources,
        unorderedEquals(['habits', 'recurring']),
      );
      final modules = key('month-source-modules');
      await tap(filters);
      await tap(modules);
      expect(find.text('Modules'), findsOneWidget);
      expect(key('month-source-medicine'), findsNothing);
      await tap(save);
      expect(label(), endsWith('1'));
      expect(find.text('Meeting'), findsOneWidget);
      await tap(filters);
      expect(key('month-source-habits'), findsNothing);
      await tap(modules);
      expect(key('month-source-habits'), findsOneWidget);
      await tap(save);
      expect(label(), endsWith('2'));
      expect(find.text('Water'), findsNothing);
      expect(loads, 1);
      await tap(filters);
      await tap(key('month-sources-all'));
      await tap(key('month-sources-all'));
      await tap(save);
      expect(label(), endsWith('0'));
      expect(find.text('No events this month'), findsOneWidget);
      expect(t.getSize(key('plan-month-panel')).height, height);
      expect(loads, 1);
      await tap(cell);
      expect(picked, isNull);
      expect(find.text('No events match your filters'), findsOneWidget);
      await tap(key('plan-month-open-day'));
      expect(picked, day);
      await open();
      expect(label(), endsWith('0'));
      await tap(filters);
      await tap(key('month-sources-all'));
      await tap(save);
      expect(label(), endsWith('4'));
      expect(find.text('Water'), findsOneWidget);
      expect(loads, 2);
      expect(snapshot[day], hasLength(5));
      expect(isPlanEntrySensitive(bill), isTrue);
      await tap(cell);
      expect(find.text('Meeting'), findsOneWidget);
      expect(find.text('Hidden prescription'), findsNothing);
      final otherDay = day.add(const Duration(days: 1));
      await tap(key('plan-month-day-${otherDay.toIso8601String()}'));
      expect(find.text('No events this day'), findsOneWidget);
      expect(find.text('Meeting'), findsNothing);
      await tap(key('plan-month-day-${otherDay.toIso8601String()}'));
      expect(find.text('Month events'), findsOneWidget);
      expect(find.text('Meeting'), findsOneWidget);
      expect(loads, 2);
      await tap(cell);
      await t.fling(key('plan-month-viewport'), const Offset(-230, 0), 1100);
      await t.pumpAndSettle();
      expect(key('plan-month-open-day'), findsNothing);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(picked, isNull);
    },
  );
}
