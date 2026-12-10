import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/beauty_services/module.dart';
import 'package:nex_client/modules/home_care/module.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/my_library/module.dart';
import 'package:nex_client/modules/my_library/my_library_quotes.dart';
import 'package:nex_client/modules/orders_projects/module.dart';
import 'package:nex_client/modules/personal_journals/journals_review.dart';
import 'package:nex_client/modules/personal_journals/journals_search.dart';
import 'package:nex_client/modules/personal_journals/module.dart';
import 'package:nex_client/modules/sessions_learning/module.dart';
import 'package:nex_client/widgets/notebooks/notebook_screen.dart'
    show notebookPreviousSession;

import 'support/nex_harness.dart';
import 'support/notebook_test_flows.dart';
import 'support/text_input.dart'
    show enterNexText, nexInputController, nexInputs;

/// Phase 5 regression suite covering all reproduced bugs, verified findings,
/// and narrow Persian RTL screen flows across the shared Notebook engine and
/// all six notebook modules.
void main() {
  Widget host(
    Widget child, {
    Locale locale = const Locale('en'),
    bool? solar,
    double textScale = 1.0,
  }) => MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: NexModuleCalendar(
        solar: solar ?? (locale.languageCode == 'fa'),
        child: inner!,
      ),
    ),
    home: child,
  );

  group('Bug #1: custom field IDs are unique, stable, and safe', () {
    test('Field + !!! + reserved keys produce unique valid keys', () {
      final taken = <String>{'person', 'date'};
      final k1 = notebookCustomFieldKey('Field', taken: taken);
      expect(k1, 'field');
      taken.add(k1);

      final k2 = notebookCustomFieldKey('!!!', taken: taken);
      expect(k2, isNot(equals(k1)));
      expect(k2, 'field_2');
      taken.add(k2);

      final k3 = notebookCustomFieldKey('???', taken: taken);
      expect(k3, 'field_3');
      taken.add(k3);

      // Reserved record-body keys must never be used directly.
      for (final reserved in const [
        'template',
        'archived',
        'remind',
        'reminderLead',
        'cycleCleared',
        'courseId',
        'id',
      ]) {
        final key = notebookCustomFieldKey(reserved, taken: taken);
        expect(notebookReservedFieldKeys.contains(key), isFalse);
        expect(RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,39}$').hasMatch(key), isTrue);
        taken.add(key);
      }

      // Leading digits and >40-char labels stay valid and unique.
      final digits = notebookCustomFieldKey('12345', taken: taken);
      expect(RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,39}$').hasMatch(digits), isTrue);
      final longLabel = 'a' * 60;
      final longKey = notebookCustomFieldKey(longLabel, taken: taken);
      expect(longKey.length, lessThanOrEqualTo(40));
      expect(RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,39}$').hasMatch(longKey), isTrue);
    });

    testWidgets(
      'adding "Field" and "!!!" does not crash reorderable form and keeps ID on rename',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_field_id_');
        addTearDown(harness.dispose);
        final home = nexModulesById['home_care']!;
        final store = NexModuleStore(harness.services, home.id);

        await tester.pumpWidget(
          host(
            home.open(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-housekeeping')),
        );
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-customize')));
        await settleNotebook(tester);

        // Add custom field "Field"
        await tester.tap(find.byKey(const ValueKey('notebook-add-field')));
        await settleNotebook(tester);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-en')),
          'Field',
        );
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-fa')),
          'فیلد اول',
        );
        await tester.tap(find.byKey(const ValueKey('notebook-field-save')));
        await settleNotebook(tester);

        // Add custom field "!!!"
        await tester.tap(find.byKey(const ValueKey('notebook-add-field')));
        await settleNotebook(tester);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-en')),
          '!!!',
        );
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-fa')),
          'علامت',
        );
        await tester.tap(find.byKey(const ValueKey('notebook-field-save')));
        await settleNotebook(tester);

        // Both fields exist without crashing ReorderableListView.
        expect(
          find.byKey(const ValueKey('notebook-customize-field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('notebook-customize-field_2')),
          findsOneWidget,
        );

        // Rename "Field" -> key stays 'field'.
        final editButton = find.byKey(
          const ValueKey('notebook-field-edit-field'),
        );
        await tester.ensureVisible(editButton);
        await tester.tap(editButton);
        await settleNotebook(tester);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('notebook-field-en')),
          'Renamed field',
        );
        await tester.tap(find.byKey(const ValueKey('notebook-field-save')));
        await settleNotebook(tester);

        expect(
          find.byKey(const ValueKey('notebook-customize-field')),
          findsOneWidget,
        );
        expect(find.text('Renamed field'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('notebook-customize-done')));
        await settleNotebook(tester);

        final stored = await tester.runAsync(
          () => store.get(notebookTemplateKind, 'custom:housekeeping'),
        );
        final fields = notebookFieldsFromMaps(stored?['fields']);
        expect(fields, isNotNull);
        final keys = fields!.map((f) => f.key).toList();
        expect(keys.toSet().length, keys.length);
        expect(keys, containsAll(['field', 'field_2']));
        expect(fields.firstWhere((f) => f.key == 'field').en, 'Renamed field');
      },
    );
  });

  group('Bug #2: deliberately cleared Beauty follow-up stays cleared', () {
    testWidgets(
      'first save auto-suggests follow-up; clearing it survives reopen and re-save',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_beauty_clear_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'beauty_services');

        await tester.pumpWidget(
          host(const BeautyServicesModule().screen(store)),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-keratin')),
        );
        await settleNotebook(tester);

        // Save 1: past visitDate without nextVisit -> auto-books +28 days.
        await tester.tap(find.byKey(const ValueKey('notebook-new')));
        await settleNotebook(tester);
        await enterNotebook(tester, 'person', 'Mina');
        await enterNotebook(tester, 'visitDate', '2026-01-10');
        final save1 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save1);
        await tester.tap(save1);
        await settleNotebook(tester);

        final afterFirst = await tester.runAsync(() => store.list('page'));
        expect(afterFirst, hasLength(1));
        final id = afterFirst!.single.id;
        expect(
          notebookDay(afterFirst.single.body['nextVisit']),
          DateTime(2026, 2, 7),
        );

        // Save 2: reopen and deliberately clear nextVisit.
        await tester.tap(find.byKey(ValueKey('notebook-page-$id')));
        await settleNotebook(tester);
        final details = find.byKey(const ValueKey('notebook-details'));
        await scrollNotebook(tester, details);
        await tester.tap(details);
        await settleNotebook(tester);
        await enterNotebook(tester, 'nextVisit', '');
        final save2 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save2);
        await tester.tap(save2);
        await settleNotebook(tester);

        final afterClear = await tester.runAsync(() => store.get('page', id));
        expect(afterClear!.containsKey('nextVisit'), isFalse);
        expect(afterClear['cycleCleared'], isTrue);

        // Save 3: reopen AGAIN, edit result, save without touching nextVisit.
        await tester.tap(find.byKey(ValueKey('notebook-page-$id')));
        await settleNotebook(tester);
        final details3 = find.byKey(const ValueKey('notebook-details'));
        await scrollNotebook(tester, details3);
        await tester.tap(details3);
        await settleNotebook(tester);
        await enterNotebook(tester, 'result', 'Smooth finish');
        final save3 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save3);
        await tester.tap(save3);
        await settleNotebook(tester);

        final afterResave = await tester.runAsync(() => store.get('page', id));
        expect(afterResave!['result'], 'Smooth finish');
        expect(
          afterResave.containsKey('nextVisit'),
          isFalse,
          reason: 'deliberately cleared follow-up must not come back',
        );
      },
    );
  });

  group('Finding A: privacy and exports', () {
    testWidgets(
      'masked amounts stay masked in Semantics and Copy; unsaved edits are labeled and exclude hidden/raw masked amounts',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final harness = await NexTestHarness.create(name: 'p5_privacy_');
        addTearDown(harness.dispose);
        final orders = nexModulesById['orders_projects']!;
        final store = NexModuleStore(harness.services, orders.id);
        final tailoring = (orders as NotebookShelfModule).templates.firstWhere(
          (t) => t.key == 'tailoring',
        );
        // Hide 'materials' via user customization while record holds a secret value.
        await tester.runAsync(() async {
          await putNotebookOverride(store, tailoring, [
            for (final f in tailoring.fields)
              f.key == 'materials'
                  ? NotebookField(
                      f.key,
                      f.en,
                      f.fa,
                      input: f.input,
                      hidden: true,
                    )
                  : f,
          ]);
          await store.put('page', 'o1', {
            'template': 'tailoring',
            'person': 'Ali',
            'measured': '2026-12-08',
            'style': 'Classic coat',
            'materials': 'Secret silk lining',
            'amountRial': 200000,
            'depositRial': 50000,
          });
        });

        final semantics = tester.ensureSemantics();

        await tester.pumpWidget(
          host(
            orders.open(
              services: harness.services,
              preferences: harness.preferences,
            ),
          ),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-tailoring')),
        );
        await settleNotebook(tester);

        // Turn privacy masking ON.
        await tester.tap(find.byKey(const ValueKey('notebook-privacy')));
        await settleNotebook(tester);

        // Verify summary strip Semantics does NOT leak the raw amount or count as raw digits.
        final summaryNode = tester.getSemantics(
          find.byKey(const ValueKey('notebook-summary')),
        );
        expect(summaryNode.label, contains('Amount hidden'));
        expect(summaryNode.label, isNot(contains('15,000')));
        expect(summaryNode.label, isNot(contains('150000')));

        // Open the saved order (masking carries in).
        await tester.tap(find.byKey(const ValueKey('notebook-page-o1')));
        await settleNotebook(tester);

        // Masked money field Semantics announces hidden, not raw value.
        final amountFieldNode = tester.getSemantics(
          find.byKey(const ValueKey('notebook-field-amountRial')),
        );
        expect(amountFieldNode.label, contains('Amount hidden'));
        expect(amountFieldNode.label, isNot(contains('200000')));
        expect(amountFieldNode.label, isNot(contains('20,000')));

        // Copy clean saved summary: masked, no hidden field, no Unsaved label.
        await tester.tap(find.byKey(const ValueKey('notebook-copy')));
        await settleNotebook(tester);
        expect(copied, isNotNull);
        expect(copied, contains('Classic coat'));
        expect(copied, contains('••••'));
        expect(copied, isNot(contains('20,000')));
        expect(copied, isNot(contains('200000')));
        expect(copied, isNot(contains('Secret silk lining')));
        expect(copied, isNot(contains('Unsaved draft')));

        // Make an unsaved edit on the form, then tap Copy.
        await enterNotebook(tester, 'style', 'Updated winter coat');
        await tester.tap(find.byKey(const ValueKey('notebook-copy')));
        await settleNotebook(tester);
        expect(copied, contains('Unsaved draft'));
        expect(copied, contains('Updated winter coat'));
        expect(copied, isNot(contains('Classic coat')));
        expect(copied, contains('••••'));
        expect(copied, isNot(contains('20,000')));
        expect(copied, isNot(contains('200000')));
        expect(copied, isNot(contains('Secret silk lining')));
        semantics.dispose();
      },
    );
  });

  group('Finding B: reminders, Done today, and Jalali/Gregorian recurrence', () {
    test('monthly and yearly recurrence respects both Jalali and Gregorian boundaries', () {
      // Gregorian boundaries
      expect(
        notebookRhythmAdvance(DateTime(2026, 1, 31), 1, 'month', solar: false),
        DateTime(2026, 2, 28),
      );
      expect(
        notebookRhythmAdvance(DateTime(2024, 1, 31), 1, 'month', solar: false),
        DateTime(2024, 2, 29),
      );
      expect(
        notebookRhythmAdvance(DateTime(2024, 2, 29), 1, 'year', solar: false),
        DateTime(2025, 2, 28),
      );

      // Jalali boundaries (solar: true)
      // 31 Farvardin 1405 + 1 month -> 31 Ordibehesht 1405
      final far31 = nexGregorianDate(1405, 1, 31);
      expect(
        notebookRhythmAdvance(far31, 1, 'month', solar: true),
        nexGregorianDate(1405, 2, 31),
      );
      // 1 Ordibehesht 1405 + 1 month -> 1 Khordad 1405 (no Gregorian drift)
      final ord1 = nexGregorianDate(1405, 2, 1);
      expect(
        notebookRhythmAdvance(ord1, 1, 'month', solar: true),
        nexGregorianDate(1405, 3, 1),
      );
      // 31 Shahrivar 1405 + 1 month -> 30 Mehr 1405 (clamped to 30)
      final sha31 = nexGregorianDate(1405, 6, 31);
      expect(
        notebookRhythmAdvance(sha31, 1, 'month', solar: true),
        nexGregorianDate(1405, 7, 30),
      );
      // 30 Bahman 1405 (common year: Esfand has 29 days) + 1 month -> 29 Esfand 1405
      final bah30Common = nexGregorianDate(1405, 11, 30);
      expect(
        notebookRhythmAdvance(bah30Common, 1, 'month', solar: true),
        nexGregorianDate(1405, 12, 29),
      );
      // 30 Bahman 1403 (leap year: Esfand has 30 days) + 1 month -> 30 Esfand 1403
      final bah30Leap = nexGregorianDate(1403, 11, 30);
      expect(
        notebookRhythmAdvance(bah30Leap, 1, 'month', solar: true),
        nexGregorianDate(1403, 12, 30),
      );
      // 30 Esfand 1403 (leap) + 1 year -> 29 Esfand 1404 (common)
      final esf30Leap = nexGregorianDate(1403, 12, 30);
      expect(
        notebookRhythmAdvance(esf30Leap, 1, 'year', solar: true),
        nexGregorianDate(1404, 12, 29),
      );
      // Year rollover: 15 Bahman 1405 + 2 months -> 15 Farvardin 1406
      final bah15 = nexGregorianDate(1405, 11, 15);
      expect(
        notebookRhythmAdvance(bah15, 2, 'month', solar: true),
        nexGregorianDate(1406, 1, 15),
      );
    });

    test('armNotebookReminders clears manual custom alarm to prevent duplicate notifications', () async {
      final harness = await NexTestHarness.create(name: 'p5_rem_dup_');
      addTearDown(harness.dispose);
      final store = _RecordingAlarmStore(harness);
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      const tpl = NotebookTemplate(
        1,
        'test',
        'Test',
        'آزمایش',
        titleKey: 'name',
        dateKey: 'date',
        fields: [
          NotebookField('name', 'Name', 'نام'),
          NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
        ],
      );
      store.existingAlarms = [
        ModuleRecord(
          module: store.module,
          kind: '__reminder',
          id: 'page:r1',
          body: const {'at': '2027-04-01T10:00:00.000'},
          updatedAt: DateTime.now(),
        ),
      ];
      await armNotebookReminders(
        store,
        tpl,
        ModuleRecord(
          module: store.module,
          kind: 'page',
          id: 'r1',
          body: {
            'template': 'test',
            'name': 'Visit',
            'date': '2027-04-01',
            'remind': true,
            'reminderLead': 'at',
          },
          updatedAt: DateTime.now(),
        ),
        en,
        now: DateTime(2027, 3, 1),
      );
      expect(store.armed, ['page:r1:at']);
      expect(store.cleared, contains('page:r1'));
    });

    testWidgets(
      '"Done today" does NOT re-enable a reminder that was deliberately turned off',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_done_off_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'home_care');
        await tester.runAsync(() async {
          await store.put('page', 'filter', {
            'template': 'appliance_care',
            'appliance': 'Water filter',
            'every': '6',
            'unit': 'month',
            'lastDone': '2026-05-01',
            'nextDue': '2026-11-01',
            'remind': true,
            'reminderLead': 'at',
          });
        });

        await tester.pumpWidget(host(const HomeCareModule().screen(store)));
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-appliance_care')),
        );
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-page-filter')));
        await settleNotebook(tester);

        // Both reminder sections are clearly distinguished.
        expect(find.text('Automatic reminder'), findsOneWidget);
        expect(find.text('Custom date & time'), findsOneWidget);

        // Deliberately turn automatic reminder Off and save.
        final offBtn = find.text('Off');
        await scrollNotebook(tester, offBtn);
        await tester.tap(offBtn);
        await settleNotebook(tester);
        final save1 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save1);
        await tester.tap(save1);
        await settleNotebook(tester);

        final afterOff = await tester.runAsync(
          () => store.get('page', 'filter'),
        );
        expect(afterOff!['remind'], isFalse);

        // Reopen and tap "Done today", then Save.
        await tester.tap(find.byKey(const ValueKey('notebook-page-filter')));
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-rhythm-done')));
        await settleNotebook(tester);
        final save2 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save2);
        await tester.tap(save2);
        await settleNotebook(tester);

        final afterDone = await tester.runAsync(
          () => store.get('page', 'filter'),
        );
        expect(
          afterDone!['remind'],
          isFalse,
          reason:
              '"Done today" must not re-enable deliberately disabled reminders',
        );
        expect(notebookRows(afterDone['history']), hasLength(1));
      },
    );
  });

  group('Finding C: customization serialization & older template overrides', () {
    test('older template override preserves order, hidden flags, custom fields, AND includes newly added built-in fields', () {
      const currentBuiltIn = NotebookTemplate(
        1,
        'keratin',
        'Keratin',
        'کراتین',
        titleKey: 'person',
        dateKey: 'visitDate',
        fields: [
          NotebookField('person', 'Client', 'مشتری', required: true),
          NotebookField(
            'visitDate',
            'Visit date',
            'تاریخ مراجعه',
            input: NotebookInput.date,
            required: true,
          ),
          NotebookField('product', 'Product', 'محصول'),
          // Newly added built-in field in a later Nex version:
          NotebookField(
            'beforePhoto',
            'Before photo',
            'عکس قبل',
            input: NotebookInput.photo,
          ),
        ],
      );

      // Older override saved before `beforePhoto` existed: hid `product`,
      // added custom field `allergies`, reordered `allergies` before `product`.
      final oldOverride = ModuleRecord(
        module: 'beauty_services',
        kind: notebookTemplateKind,
        id: 'custom:keratin',
        body: {
          'base': 'keratin',
          'fields': [
            {
              'key': 'person',
              'en': 'Client',
              'fa': 'مشتری',
              'input': 'text',
              'required': true,
            },
            {
              'key': 'allergies',
              'en': 'Allergies',
              'fa': 'حساسیت',
              'input': 'text',
            },
            {
              'key': 'visitDate',
              'en': 'Visit date',
              'fa': 'تاریخ مراجعه',
              'input': 'date',
              'required': true,
            },
            {
              'key': 'product',
              'en': 'Product',
              'fa': 'محصول',
              'input': 'text',
              'hidden': true,
            },
          ],
        },
        updatedAt: DateTime.now(),
      );

      final merged = notebookMergeTemplates([currentBuiltIn], [oldOverride]);
      final fields = merged.single.fields;
      expect(fields.map((f) => f.key), [
        'person',
        'allergies',
        'visitDate',
        'product',
        'beforePhoto',
      ]);
      expect(fields.firstWhere((f) => f.key == 'product').hidden, isTrue);
      expect(fields.firstWhere((f) => f.key == 'beforePhoto').hidden, isFalse);
      // Existing values (hidden product + custom allergies) ride through encode.
      final saved = merged.single.encode(
        {
          'person': 'Sara',
          'visitDate': '2026-12-01',
          'product': 'Old brand',
          'allergies': 'None',
        },
        {
          'person': 'Sara',
          'visitDate': '2026-12-01',
          'allergies': 'Mild',
          'beforePhoto': 'photo_1.jpg',
        },
      );
      expect(saved['product'], 'Old brand');
      expect(saved['allergies'], 'Mild');
      expect(saved['beforePhoto'], 'photo_1.jpg');
    });

    testWidgets('rapid hide actions do not silently drop the second save', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(name: 'p5_rapid_cust_');
      addTearDown(harness.dispose);
      final store = _GatedStore(harness, 'home_care');

      await tester.pumpWidget(host(const HomeCareModule().screen(store)));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-template-cooking')));
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-customize')));
      await settleNotebook(tester);

      // Gate the first override write so the second toggle arrives mid-flight.
      final firstSwitch = find.byKey(
        const ValueKey('notebook-customize-hide-servings'),
      );
      final secondSwitch = find.byKey(
        const ValueKey('notebook-customize-hide-ingredients'),
      );
      await tester.ensureVisible(firstSwitch);
      await tester.pumpAndSettle();
      store.holdNextTemplatePut();
      await tester.tap(firstSwitch);
      await tester.pump();
      expect(
        tester.widget<Switch>(firstSwitch).value,
        isFalse,
        reason: 'first switch should toggle off immediately',
      );
      expect(
        store.templatePutStarted,
        1,
        reason: 'first hide should start persisting immediately',
      );
      await tester.ensureVisible(secondSwitch);
      await tester.pump();
      await tester.tap(secondSwitch);
      await tester.pump();
      expect(
        tester.widget<Switch>(secondSwitch).value,
        isFalse,
        reason:
            'second switch should toggle off while first write is in flight',
      );

      // Release the gated write and pump between real SQLite isolate turns
      // so both the first write and the coalesced second write finish.
      store.releaseTemplatePut();
      for (var i = 0; i < 4; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
      }
      await settleNotebook(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-customize-done')));
      await settleNotebook(tester);

      expect(store.lastError, isNull);
      expect(store.templatePutCount, 2);
      final stored = await tester.runAsync(
        () => store.get(notebookTemplateKind, 'custom:cooking'),
      );
      expect(stored, isNotNull);
      final fields = notebookFieldsFromMaps(stored!['fields'])!;
      expect(fields.firstWhere((f) => f.key == 'servings').hidden, isTrue);
      expect(
        fields.firstWhere((f) => f.key == 'ingredients').hidden,
        isTrue,
        reason: 'second rapid hide toggle must not be silently dropped',
      );
    });
  });

  group('Finding D: courses stay isolated across repeats, same names, and legacy sessions', () {
    final tutoring = const SessionsLearningModule().templates.firstWhere(
      (t) => t.key == 'private_tutoring',
    );

    ModuleRecord rec(String id, Map<String, Object?> body) => ModuleRecord(
      module: 'sessions_learning',
      kind: 'page',
      id: id,
      body: {'template': 'private_tutoring', ...body},
      updatedAt: DateTime.now(),
    );

    test('repeat courses for the same student and courses for different students sharing a name do not share numbering, streaks, or recaps; legacy sessions are not guessed into courses', () {
      final c1s1 = rec('c1s1', {
        'courseId': 'course-1',
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-09-01',
        'attendance': 'present',
      });
      final c1s2 = rec('c1s2', {
        'courseId': 'course-1',
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-09-08',
        'attendance': 'present',
      });
      // Repeat course for the exact same student & subject:
      final c2s1 = rec('c2s1', {
        'courseId': 'course-2',
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-11-01',
      });
      // Different student with the exact same name "Sara":
      final otherSara = rec('other', {
        'courseId': 'course-3',
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-11-05',
      });
      // Legacy session with NO courseId:
      final legacy = rec('legacy', {
        'person': {'id': 'sara-a', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-08-01',
        'attendance': 'present',
      });
      // Two legacy sessions for DIFFERENT students who share the name "Sara":
      final legacyOther = rec('legacy2', {
        'person': {'id': 'sara-b', 'name': 'Sara'},
        'subject': 'Mathematics',
        'date': '2026-08-05',
      });

      final all = [c1s1, c1s2, c2s1, otherSara, legacy, legacyOther];
      final numbers = notebookSessionNumbers(all, tutoring);

      expect(numbers['c1s1'], 1);
      expect(numbers['c1s2'], 2);
      expect(numbers['c2s1'], 1);
      expect(numbers['other'], 1);
      expect(numbers['legacy'], 1);
      expect(numbers['legacy2'], 1);

      // Course 2's first session does NOT follow Course 1 or legacy!
      expect(
        notebookPreviousSession(tutoring, c2s1, all, body: c2s1.body),
        isNull,
      );
      expect(
        notebookPreviousSession(tutoring, otherSara, all, body: otherSara.body),
        isNull,
      );
      expect(
        notebookPreviousSession(tutoring, c1s2, all, body: c1s2.body)?.id,
        'c1s1',
      );
      expect(
        notebookPreviousSession(tutoring, c1s1, all, body: c1s1.body),
        isNull,
        reason: 'must not guess that legacy session belongs to course-1',
      );
    });

    testWidgets(
      'new course via UI gets fresh courseId; Book next session continues that course and carries programSessions',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_courses_ui_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'sessions_learning');

        await tester.pumpWidget(
          host(const SessionsLearningModule().screen(store)),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-private_tutoring')),
        );
        await settleNotebook(tester);

        // Create Course 1 Session 1 for Sara (6-session course)
        await tester.tap(find.byKey(const ValueKey('notebook-new')));
        await settleNotebook(tester);
        await enterNotebook(tester, 'person', 'Sara');
        await enterNotebook(tester, 'subject', 'Math');
        await enterNotebook(tester, 'date', '2026-10-01');
        final details = find.byKey(const ValueKey('notebook-details'));
        await scrollNotebook(tester, details);
        await tester.tap(details);
        await settleNotebook(tester);
        await enterNotebook(tester, 'programSessions', '6');
        final save1 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save1);
        await tester.tap(save1);
        await settleNotebook(tester);

        final after1 = await tester.runAsync(() => store.list('page'));
        final s1 = after1!.single;
        expect(s1.body['courseId'], isA<String>());

        // Open s1 -> Book next session -> save s2 (same course!)
        await tester.tap(find.byKey(ValueKey('notebook-page-${s1.id}')));
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-next-session')));
        await settleNotebook(tester);
        final save2 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save2);
        await tester.tap(save2);
        await settleNotebook(tester);

        // Return to list, start a brand-new repeat course for Sara via FAB!
        Navigator.of(
          tester.element(find.byKey(const ValueKey('notebook-next-session'))),
        ).pop();
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-new')));
        await settleNotebook(tester);
        await enterNotebook(tester, 'person', 'Sara');
        await enterNotebook(tester, 'subject', 'Math');
        await enterNotebook(tester, 'date', '2026-12-01');
        final save3 = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save3);
        await tester.tap(save3);
        await settleNotebook(tester);

        final all = await tester.runAsync(() => store.list('page'));
        expect(all, hasLength(3));
        final s2 = all!.firstWhere(
          (r) => r.id != s1.id && r.body['courseId'] == s1.body['courseId'],
        );
        final repeat = all.firstWhere(
          (r) => r.body['courseId'] != s1.body['courseId'],
        );
        expect(s2.body['programSessions'], 6);
        final numbers = notebookSessionNumbers(all, tutoring);
        expect(numbers[s1.id], 1);
        expect(numbers[s2.id], 2);
        expect(numbers[repeat.id], 1);
      },
    );
  });

  group('Finding E: library and journals safety & custom journals', () {
    testWidgets('opening a missing record does NOT launch a new-record form', (
      tester,
    ) async {
      final harness = await NexTestHarness.create(name: 'p5_missing_rec_');
      addTearDown(harness.dispose);
      final store = NexModuleStore(harness.services, 'my_library');

      await tester.pumpWidget(
        host(
          const MyLibraryModule().pagesScreen(
            store,
            template: 'books',
            record: 'missing-book-id',
          ),
        ),
      );
      await settleNotebook(tester);

      // Must stay on the list and never open a new-record editor.
      expect(find.byKey(const ValueKey('notebook-save')), findsNothing);
      expect(find.byKey(const ValueKey('notebook-new')), findsOneWidget);
      expect(find.text('This page is no longer here.'), findsOneWidget);
    });

    testWidgets(
      'custom journals appear on home, are searchable, appear in review, and reopen cleanly',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_custom_journal_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'personal_journals');
        const module = PersonalJournalsModule();

        final custom = await tester.runAsync(() async {
          final tpl = await putNotebookPersonal(
            store,
            name: 'Dream log',
            nameFa: 'دفتر خواب‌ها',
            titleKey: 'date',
            dateKey: 'date',
            fields: const [
              NotebookField(
                'date',
                'Date',
                'تاریخ',
                input: NotebookInput.date,
                required: true,
              ),
              NotebookField(
                'story',
                'Dream',
                'خواب',
                input: NotebookInput.notes,
                featured: true,
              ),
              NotebookField('tags', 'Tags', 'برچسب‌ها'),
            ],
            base: module.templates.first,
          );
          await store.put('page', 'dream1', {
            'template': tpl.key,
            'date': notebookDateText(DateTime.now()),
            'story': 'Flying over turquoise mountains',
            'tags': 'lucid, sky',
          });
          return tpl;
        });

        // 1. Appears on JournalsHome
        await tester.pumpWidget(host(module.screen(store)));
        await settleNotebook(tester);
        expect(find.text('Dream log'), findsOneWidget);

        // 2. Searchable in JournalsSearchPage and reopens the exact entry
        await tester.pumpWidget(
          host(JournalsSearchPage(module: module, store: store)),
        );
        await settleNotebook(tester);
        expect(find.text('Dream log · lucid · sky'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('journals-search-dream1')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey('journals-search-dream1')));
        await settleNotebook(tester);
        await settleNotebook(tester);
        expect(find.text('Edit entry'), findsOneWidget);
        final storyField = find.byKey(const ValueKey('notebook-field-story'));
        expect(storyField, findsOneWidget);
        final storyInput = find
            .descendant(of: storyField, matching: nexInputs())
            .first;
        expect(
          nexInputController(tester, storyInput).text,
          'Flying over turquoise mountains',
        );

        // 3. Included in JournalsReviewPage with no broken placeholders
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          host(JournalsReviewPage(module: module, store: store)),
        );
        await settleNotebook(tester);
        final highlight = find.byKey(
          const ValueKey('journals-review-highlight-dream1'),
        );
        await tester.dragUntilVisible(
          highlight,
          find.byKey(const ValueKey('journals-review')),
          const Offset(0, -200),
        );
        await tester.pumpAndSettle();
        expect(highlight, findsOneWidget);
        expect(find.textContaining('turquoise mountains'), findsOneWidget);
        expect(find.text('reviewNone'), findsNothing);
        expect(find.textContaining('{period}'), findsNothing);
        expect(custom, isNotNull);
      },
    );

    testWidgets(
      'quick book-progress edit preserves newer fields and refuses to undo an archive',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_book_progress_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'my_library');
        await tester.runAsync(() async {
          await store.put('page', 'b1', {
            'template': 'books',
            'title': 'Dune',
            'state': 'reading',
            'pages': 500,
            'currentPage': 100,
          });
        });

        await tester.pumpWidget(host(const MyLibraryModule().screen(store)));
        await settleNotebook(tester);

        // Open page sheet, then externally add a quote & review before saving.
        await tester.tap(find.byKey(const ValueKey('library-update-b1')));
        await settleNotebook(tester);
        await tester.runAsync(() async {
          final cur = await store.get('page', 'b1');
          await store.put('page', 'b1', {
            ...cur!,
            'opinion': 'Masterpiece',
            'quotes': [
              {'page': 42, 'quote': 'Fear is the mind-killer.'},
            ],
          });
        });
        await tester.tap(find.byKey(const ValueKey('library-page-plus-ten')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('library-page-save')));
        await settleNotebook(tester);

        final afterSave = await tester.runAsync(() => store.get('page', 'b1'));
        expect(afterSave!['currentPage'], 110);
        expect(afterSave['opinion'], 'Masterpiece');
        expect(notebookRows(afterSave['quotes']), hasLength(1));

        // Open page sheet again, then externally archive the book before saving.
        await tester.tap(find.byKey(const ValueKey('library-update-b1')));
        await settleNotebook(tester);
        await tester.runAsync(() async {
          final cur = await store.get('page', 'b1');
          await store.put('page', 'b1', {...cur!, 'archived': true});
        });
        await tester.tap(find.byKey(const ValueKey('library-page-plus-ten')));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('library-page-save')));
        await settleNotebook(tester);

        final afterArchiveAttempt = await tester.runAsync(
          () => store.get('page', 'b1'),
        );
        expect(afterArchiveAttempt!['archived'], isTrue);
        expect(afterArchiveAttempt['currentPage'], 110);
      },
    );

    testWidgets(
      'MyLibrary glance formats counts cleanly and quotes screen formats count placeholder',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p5_lib_glance_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'my_library');
        await tester.runAsync(() async {
          await store.put('page', 'b1', {
            'template': 'books',
            'title': 'Dune',
            'state': 'reading',
            'pages': 500,
            'currentPage': 100,
            'quotes': [
              {'page': 12, 'quote': 'A quote'},
            ],
          });
          await store.put('page', 'b2', {
            'template': 'books',
            'title': 'Done',
            'state': 'finished',
            'ended': notebookDateText(DateTime.now()),
          });
        });
        final en = await AppLocalizations.delegate.load(const Locale('en'));
        final glance = await const MyLibraryModule().glance(
          store,
          en,
          DateTime.now(),
        );
        expect(glance.facts.map((f) => f.value), ['1', '1']);

        await tester.pumpWidget(
          host(
            MyLibraryQuotesPage(module: const MyLibraryModule(), store: store),
          ),
        );
        await settleNotebook(tester);
        expect(find.text('1 quotes'), findsOneWidget);
        expect(find.textContaining('{n}'), findsNothing);
      },
    );

    testWidgets(
      'Journal mood calendar displays Jalali day numbers in solar mode and narrow Persian RTL renders cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final harness = await NexTestHarness.create(name: 'p5_rtl_');
        addTearDown(harness.dispose);
        final jStore = NexModuleStore(harness.services, 'personal_journals');
        final today = DateTime.now();
        final jalaliToday = nexPersianDate(today);
        await tester.runAsync(() async {
          await jStore.put('page', 'e1', {
            'template': 'gratitude',
            'date': notebookDateText(today),
            'mood': 'good',
            'first': 'یک روز آرام و خوب',
            'tags': 'آرامش',
          });
        });

        await tester.pumpWidget(
          host(
            const PersonalJournalsModule().screen(jStore),
            locale: const Locale('fa'),
            solar: true,
            textScale: 1.2,
          ),
        );
        await settleNotebook(tester);
        final todayCell = find.byKey(
          ValueKey('journals-day-${notebookDateText(today)}'),
        );
        await tester.dragUntilVisible(
          todayCell,
          find.byKey(const ValueKey('journals-home')),
          const Offset(0, -250),
        );
        await tester.pumpAndSettle();
        expect(todayCell, findsOneWidget);
        expect(
          find.descendant(
            of: todayCell,
            matching: find.text(nexDigits('${jalaliToday.day}', persian: true)),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          host(
            JournalsReviewPage(
              module: const PersonalJournalsModule(),
              store: jStore,
            ),
            locale: const Locale('fa'),
            solar: true,
            textScale: 1.2,
          ),
        );
        await settleNotebook(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'narrow Persian RTL renders MyLibrary, page sheet, Orders settlement, and Customize field kinds cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final harness = await NexTestHarness.create(name: 'p5_rtl_all_');
        addTearDown(harness.dispose);

        // 1. MyLibraryHome + MyLibraryPageSheet in narrow Persian RTL
        final libStore = NexModuleStore(harness.services, 'my_library');
        await tester.runAsync(() async {
          await libStore.put('page', 'b1', {
            'template': 'books',
            'title': 'شازده کوچولو',
            'author': 'آنتوان دو سنت‌اگزوپری',
            'state': 'reading',
            'pages': 120,
            'currentPage': 45,
          });
        });
        await tester.pumpWidget(
          host(
            const MyLibraryModule().screen(libStore),
            locale: const Locale('fa'),
            solar: true,
            textScale: 1.2,
          ),
        );
        await settleNotebook(tester);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const ValueKey('library-update-b1')));
        await settleNotebook(tester);
        expect(find.text('−۱۰'), findsOneWidget);
        expect(find.text('+۱۰'), findsOneWidget);
        expect(tester.takeException(), isNull);
        Navigator.of(
          tester.element(find.byKey(const ValueKey('library-page-save'))),
        ).pop();
        await settleNotebook(tester);

        // 2. Orders editor with settlement card + Customize Persian input names
        final orders = nexModulesById['orders_projects']!;
        final oStore = NexModuleStore(harness.services, orders.id);
        await tester.runAsync(() async {
          await oStore.put('page', 'o1', {
            'template': 'tailoring',
            'person': 'سارا رضایی',
            'measured': '2026-12-08',
            'amountRial': 2500000,
            'depositRial': 500000,
          });
        });
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          host(
            orders.open(
              services: harness.services,
              preferences: harness.preferences,
            ),
            locale: const Locale('fa'),
            solar: true,
            textScale: 1.2,
          ),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-tailoring')),
        );
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-customize')));
        await settleNotebook(tester);
        expect(find.textContaining('شخص'), findsWidgets);
        expect(find.textContaining('تاریخ'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('notebook-customize-done')));
        await settleNotebook(tester);

        await tester.tap(find.byKey(const ValueKey('notebook-page-o1')));
        await settleNotebook(tester);
        expect(
          find.byKey(const ValueKey('notebook-order-settlement')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    test('Persian unsaved summary and invoice label drafts clearly and keep hidden/masked amounts out', () {
      final intake = (nexModulesById['orders_projects']! as NotebookShelfModule)
          .templates
          .firstWhere((t) => t.key == 'order_intake');
      final withHiddenDeposit = NotebookTemplate.rewrite(
        intake,
        fields: [
          for (final f in intake.fields)
            f.key == 'depositRial'
                ? NotebookField(f.key, f.en, f.fa, input: f.input, hidden: true)
                : f,
        ],
      );
      final body = <String, Object?>{
        'number': '۱۰۴',
        'person': 'سارا',
        'date': '2026-12-06',
        'totalRial': 500000,
        'depositRial': 100000,
      };
      final summaryFa = notebookSummaryText(
        withHiddenDeposit,
        body,
        persian: true,
        solar: true,
        maskAmounts: true,
        unsaved: true,
      );
      expect(summaryFa.split('\n').first, 'پیش‌نویس ذخیره‌نشده');
      expect(summaryFa, contains('••••'));
      expect(summaryFa, isNot(contains('بیعانه')));
      expect(summaryFa, isNot(contains('۵۰')));

      final invoiceFa = notebookInvoiceText(
        withHiddenDeposit,
        body,
        persian: true,
        solar: true,
        maskAmounts: true,
        unsaved: true,
      );
      expect(invoiceFa.split('\n').first, 'پیش‌نویس ذخیره‌نشده');
      expect(invoiceFa, contains('••••'));
      expect(invoiceFa, isNot(contains('بیعانه')));
      expect(invoiceFa, isNot(contains('تومان')));
    });
  });

  group('Phase 1 review regression checks (Items 1, 2, 3, 8)', () {
    test(
      'armNotebookReminders preserves manual and prior automatic alarms when setReminder fails or throws',
      () async {
        final harness = await NexTestHarness.create(name: 'p1_rem_preserve_');
        addTearDown(harness.dispose);
        final store = _RecordingAlarmStore(harness)..nextResult = false;
        final en = await AppLocalizations.delegate.load(const Locale('en'));
        const tpl = NotebookTemplate(
          1,
          'test',
          'Test',
          'آزمایش',
          titleKey: 'name',
          dateKey: 'date',
          fields: [
            NotebookField('name', 'Name', 'نام'),
            NotebookField('date', 'Date', 'تاریخ', input: NotebookInput.date),
          ],
        );
        store.existingAlarms = [
          ModuleRecord(
            module: store.module,
            kind: '__reminder',
            id: 'page:r1',
            body: const {'at': '2027-04-01T10:00:00.000'},
            updatedAt: DateTime.now(),
          ),
          ModuleRecord(
            module: store.module,
            kind: '__reminder',
            id: 'page:r1:1h',
            body: const {'at': '2027-04-01T08:00:00.000'},
            updatedAt: DateTime.now(),
          ),
        ];

        final ok = await armNotebookReminders(
          store,
          tpl,
          ModuleRecord(
            module: store.module,
            kind: 'page',
            id: 'r1',
            body: {
              'template': 'test',
              'name': 'Visit',
              'date': '2027-04-01',
              'remind': true,
              'reminderLead': 'at',
            },
            updatedAt: DateTime.now(),
          ),
          en,
          now: DateTime(2027, 3, 1),
        );
        expect(ok, isFalse);
        expect(store.cleared, isEmpty);
        expect(store.withdrawn, ['page:r1:at']);

        // Also when setReminder throws, existing alarms remain intact.
        store
          ..throwOnSet = true
          ..withdrawn.clear()
          ..cleared.clear();
        final okAfterThrow = await armNotebookReminders(
          store,
          tpl,
          ModuleRecord(
            module: store.module,
            kind: 'page',
            id: 'r1',
            body: {
              'template': 'test',
              'name': 'Visit',
              'date': '2027-04-01',
              'remind': true,
              'reminderLead': 'at',
            },
            updatedAt: DateTime.now(),
          ),
          en,
          now: DateTime(2027, 3, 1),
        );
        expect(okAfterThrow, isFalse);
        expect(store.cleared, isEmpty);
        expect(store.withdrawn, ['page:r1:at']);
      },
    );

    testWidgets(
      'switching manual to automatic in editor preserves manual alarm and reverts remind when scheduling fails',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_ed_rem_fail_');
        addTearDown(harness.dispose);
        final store = _RecordingAlarmStore(
          harness,
          moduleId: 'beauty_services',
        )..nextResult = false;
        final future = DateTime.now().add(const Duration(days: 5));
        final futureDay = notebookDateText(future);
        await tester.runAsync(() async {
          await store.put('page', 'r1', {
            'template': 'nails',
            'person': {'id': 'mina', 'name': 'Mina'},
            'visitDate': futureDay,
          });
        });
        store.existingAlarms = [
          ModuleRecord(
            module: store.module,
            kind: '__reminder',
            id: 'page:r1',
            body: {
              'sourceKind': 'page',
              'sourceId': 'r1',
              'at': future.toUtc().toIso8601String(),
            },
            updatedAt: DateTime.now(),
          ),
        ];

        await tester.pumpWidget(
          host(
            const BeautyServicesModule().pagesScreen(
              store,
              template: 'nails',
              record: 'r1',
            ),
          ),
        );
        await settleNotebook(tester);

        // Select automatic reminder "At its time" and save while setReminder fails.
        final atItsTime = find.text('At its time');
        await scrollNotebook(tester, atItsTime);
        await tester.tap(atItsTime);
        await settleNotebook(tester);

        final save = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save);
        await tester.tap(save);
        await settleNotebook(tester);

        expect(store.cleared, isNot(contains('page:r1')));
        final saved = await tester.runAsync(() => store.get('page', 'r1'));
        expect(
          saved!['remind'],
          isFalse,
          reason:
              'Failed automatic switch must revert remind so upkeep does not schedule a duplicate alongside the preserved manual alarm',
        );
      },
    );

    testWidgets(
      'reminderWillReplaceCustom stays hidden when no future automatic moment exists',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_rem_past_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'beauty_services');
        final future = DateTime.now().add(const Duration(days: 3));
        await tester.runAsync(() async {
          await store.put('page', 'past1', {
            'template': 'nails',
            'person': {'id': 'mina', 'name': 'Mina'},
            'visitDate': '2020-01-01',
          });
          await harness.services.worker.modulePut(
            'beauty_services',
            '__reminder',
            'page:past1',
            {
              'sourceKind': 'page',
              'sourceId': 'past1',
              'at': future.toUtc().toIso8601String(),
            },
          );
        });

        await tester.pumpWidget(
          host(
            const BeautyServicesModule().pagesScreen(
              store,
              template: 'nails',
              record: 'past1',
            ),
          ),
        );
        await settleNotebook(tester);

        final atItsTime = find.text('At its time');
        await scrollNotebook(tester, atItsTime);
        await tester.tap(atItsTime);
        await settleNotebook(tester);

        expect(
          find.byKey(const ValueKey('notebook-reminder-replace-note')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Book next session on a legacy course continues that course and preserves person.id',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_legacy_course_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'sessions_learning');
        final tutoring = (nexModulesById['sessions_learning']!
                as NotebookShelfModule)
            .templates
            .firstWhere((t) => t.key == 'private_tutoring');

        // Seed two legacy courses with the same name but distinct person.id,
        // plus one modern course with the same name and explicit courseId.
        await tester.runAsync(() async {
          await store.put('page', 'leg-a1', {
            'template': 'private_tutoring',
            'person': {'id': 'sara-a', 'name': 'Sara'},
            'subject': 'Math',
            'date': '2026-10-01',
            'programSessions': 6,
          });
          await store.put('page', 'leg-b1', {
            'template': 'private_tutoring',
            'person': {'id': 'sara-b', 'name': 'Sara'},
            'subject': 'Math',
            'date': '2026-10-02',
          });
          await store.put('page', 'mod-1', {
            'template': 'private_tutoring',
            'courseId': 'course-mod-1',
            'person': {'name': 'Sara'},
            'subject': 'Math',
            'date': '2026-10-03',
          });
        });

        await tester.pumpWidget(
          host(const SessionsLearningModule().screen(store)),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-private_tutoring')),
        );
        await settleNotebook(tester);

        await tester.tap(find.byKey(const ValueKey('notebook-page-leg-a1')));
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-next-session')));
        await settleNotebook(tester);
        final save = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save);
        await tester.tap(save);
        await settleNotebook(tester);

        final all = await tester.runAsync(() => store.list('page'));
        final booked = all!.firstWhere(
          (r) => !{'leg-a1', 'leg-b1', 'mod-1'}.contains(r.id),
        );
        expect(booked.body['courseId'], isNull);
        expect(notebookMap(booked.body['person'])['id'], 'sara-a');
        expect(booked.body['programSessions'], 6);
        final numbers = notebookSessionNumbers(all, tutoring);
        expect(numbers['leg-a1'], 1);
        expect(numbers[booked.id], 2);
        expect(numbers['leg-b1'], 1);
        expect(numbers['mod-1'], 1);
      },
    );

    testWidgets(
      'Book next session from a legacy course starts an isolated courseId when student or subject changes',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_legacy_edit_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'sessions_learning');
        final tutoring = (nexModulesById['sessions_learning']!
                as NotebookShelfModule)
            .templates
            .firstWhere((t) => t.key == 'private_tutoring');

        await tester.runAsync(() async {
          await store.put('page', 'leg-1', {
            'template': 'private_tutoring',
            'person': {'name': 'Sara'},
            'subject': 'Math',
            'date': '2026-10-01',
          });
          await store.put('page', 'leg-other', {
            'template': 'private_tutoring',
            'person': {'name': 'Sara'},
            'subject': 'Physics',
            'date': '2026-10-01',
          });
        });

        await tester.pumpWidget(
          host(const SessionsLearningModule().screen(store)),
        );
        await settleNotebook(tester);
        await tester.tap(
          find.byKey(const ValueKey('notebook-template-private_tutoring')),
        );
        await settleNotebook(tester);

        await tester.tap(find.byKey(const ValueKey('notebook-page-leg-1')));
        await settleNotebook(tester);
        await tester.tap(find.byKey(const ValueKey('notebook-next-session')));
        await settleNotebook(tester);
        await enterNotebook(tester, 'subject', 'Physics');
        final save = find.byKey(const ValueKey('notebook-save'));
        await scrollNotebook(tester, save);
        await tester.tap(save);
        await settleNotebook(tester);

        final all = await tester.runAsync(() => store.list('page'));
        final created = all!.firstWhere(
          (r) => r.id != 'leg-1' && r.id != 'leg-other',
        );
        expect(created.body['courseId'], created.id);
        final numbers = notebookSessionNumbers(all, tutoring);
        expect(numbers['leg-other'], 1);
        expect(numbers[created.id], 1);
      },
    );

    testWidgets(
      'masked Notebook money field includes validation error in Semantics without exposing raw amount',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_mask_err_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'orders_projects');
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            host(const OrdersProjectsModule().screen(store)),
          );
          await settleNotebook(tester);
          await tester.tap(
            find.byKey(const ValueKey('notebook-template-order_intake')),
          );
          await settleNotebook(tester);
          await tester.tap(find.byKey(const ValueKey('notebook-new')));
          await settleNotebook(tester);

          await enterNotebook(tester, 'number', '104');
          await enterNotebook(tester, 'date', '2026-12-06');

          // Open optional details, fill totalRial with a secret number, and add
          // a payment row with a note but missing required amountRial.
          final details = find.byKey(const ValueKey('notebook-details'));
          await scrollNotebook(tester, details);
          await tester.drag(
            find.byKey(const ValueKey('notebook-editor-scroll')),
            const Offset(0, -150),
          );
          await settleNotebook(tester);
          await tester.tap(details);
          await settleNotebook(tester);

          await enterNotebook(tester, 'totalRial', '987654');
          final addPayment = find.byKey(const ValueKey('notebook-add-payments'));
          await scrollNotebook(tester, addPayment);
          await tester.drag(
            find.byKey(const ValueKey('notebook-editor-scroll')),
            const Offset(0, -120),
          );
          await settleNotebook(tester);
          await tester.tap(addPayment);
          await settleNotebook(tester);
          await enterNotebook(tester, 'payments.0.note', 'Deposit');

          final save = find.byKey(const ValueKey('notebook-save'));
          await scrollNotebook(tester, save);
          await tester.tap(save);
          await settleNotebook(tester);

          // Hide amounts via AppBar privacy toggle, then scroll to the payment
          // amount field so its Semantics node is built.
          await tester.tap(find.byKey(const ValueKey('notebook-privacy')));
          await settleNotebook(tester);
          await scrollNotebook(
            tester,
            find.byKey(const ValueKey('notebook-field-payments.0.amountRial')),
          );

          expect(
            find.bySemanticsLabel(RegExp(r'Payment.*Amount hidden.*Required')),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel(RegExp('987654')), findsNothing);
        } finally {
          semantics.dispose();
        }
      },
    );

    test('notebookTextInputPolicy restores suggestions on ordinary fields while keeping structured fields off', () {
      const textField = NotebookField('title', 'Title', 'عنوان');
      const notesField = NotebookField(
        'opinion',
        'Notes',
        'یادداشت',
        input: NotebookInput.notes,
      );
      const personField = NotebookField(
        'person',
        'Client',
        'مشتری',
        input: NotebookInput.person,
      );
      const countField = NotebookField(
        'pages',
        'Pages',
        'صفحه‌ها',
        input: NotebookInput.count,
      );
      const moneyField = NotebookField(
        'totalRial',
        'Total',
        'مجموع',
        input: NotebookInput.money,
      );
      const dateField = NotebookField(
        'date',
        'Date',
        'تاریخ',
        input: NotebookInput.date,
      );
      const timeField = NotebookField(
        'time',
        'Time',
        'ساعت',
        input: NotebookInput.time,
      );
      const refField = NotebookField(
        'link',
        'Link',
        'پیوند',
        input: NotebookInput.reference,
      );
      const photoField = NotebookField(
        'photo',
        'Photo',
        'عکس',
        input: NotebookInput.photo,
      );
      const codeField = NotebookField('brandCode', 'Brand code', 'کد برند');
      const orderNoField = NotebookField('number', 'Order no.', 'شماره');

      for (final f in [textField, notesField, personField]) {
        final p = notebookTextInputPolicy(f);
        expect(p.enableSuggestions, isTrue, reason: f.key);
        expect(p.autocorrect, isFalse, reason: f.key);
        expect(p.enableIMEPersonalizedLearning, isFalse, reason: f.key);
      }
      for (final f in [
        countField,
        moneyField,
        dateField,
        timeField,
        refField,
        photoField,
        codeField,
        orderNoField,
      ]) {
        final p = notebookTextInputPolicy(f);
        expect(p.enableSuggestions, isFalse, reason: f.key);
        expect(p.autocorrect, isFalse, reason: f.key);
        expect(p.enableIMEPersonalizedLearning, isFalse, reason: f.key);
      }
    });

    testWidgets(
      'ordinary Notebook fields and Notebook search enable suggestions independently of autocorrect and learning',
      (tester) async {
        final harness = await NexTestHarness.create(name: 'p1_suggestions_');
        addTearDown(harness.dispose);
        final store = NexModuleStore(harness.services, 'my_library');

        await tester.pumpWidget(
          host(
            const MyLibraryModule().pagesScreen(store, template: 'books'),
          ),
        );
        await settleNotebook(tester);

        // Notebook search field enables suggestions while keeping learning & autocorrect off.
        final searchEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.byType(NexSearchField),
            matching: find.byType(EditableText),
          ),
        );
        expect(searchEditable.enableSuggestions, isTrue);
        expect(searchEditable.autocorrect, isFalse);
        expect(searchEditable.enableIMEPersonalizedLearning, isFalse);

        // Open book editor: ordinary single-line title and multiline opinion have suggestions;
        // numeric pages keeps suggestions off.
        await tester.tap(find.byKey(const ValueKey('notebook-new')));
        await settleNotebook(tester);

        final titleEditable = tester.widget<EditableText>(
          find.descendant(
            of: find.byKey(const ValueKey('notebook-field-title')),
            matching: find.byType(EditableText),
          ),
        );
        expect(titleEditable.enableSuggestions, isTrue);
        expect(titleEditable.autocorrect, isFalse);
        expect(titleEditable.enableIMEPersonalizedLearning, isFalse);

        final details = find.byKey(const ValueKey('notebook-details'));
        await scrollNotebook(tester, details);
        await tester.tap(details);
        await settleNotebook(tester);

        final pagesFinder = find.byKey(const ValueKey('notebook-field-pages'));
        await scrollNotebook(tester, pagesFinder);
        final pagesEditable = tester.widget<EditableText>(
          find.descendant(
            of: pagesFinder,
            matching: find.byType(EditableText),
          ),
        );
        expect(pagesEditable.enableSuggestions, isFalse);
        expect(pagesEditable.autocorrect, isFalse);

        final opinionFinder = find.byKey(const ValueKey('notebook-field-opinion'));
        await scrollNotebook(tester, opinionFinder);
        final opinion = tester.widget<NexTextField>(opinionFinder);
        expect(opinion.enableSuggestions, isTrue);
        expect(opinion.autocorrect, isFalse);
        expect(opinion.enableIMEPersonalizedLearning, isFalse);
      },
    );
  });
}

class _RecordingAlarmStore extends NexModuleStore {
  _RecordingAlarmStore(NexTestHarness harness, {String moduleId = 'notebooks'})
    : super(harness.services, moduleId);

  final armed = <String>[];
  final cleared = <String>[];
  final withdrawn = <String>[];
  List<ModuleRecord> existingAlarms = [];
  bool nextResult = true;
  bool throwOnSet = false;

  @override
  Future<List<ModuleRecord>> list(String kind) async =>
      kind == '__reminder' ? existingAlarms : await super.list(kind);

  @override
  Future<Map<String, Object?>?> get(String kind, String id) async {
    if (kind == '__reminder') {
      return existingAlarms.where((a) => a.id == id).firstOrNull?.body;
    }
    return super.get(kind, id);
  }

  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (throwOnSet) throw StateError('schedule failed');
    armed.add(key);
    return nextResult;
  }

  @override
  Future<void> clearReminder(String key) async {
    cleared.add(key);
  }

  @override
  Future<void> withdrawReminder(String key) async {
    withdrawn.add(key);
  }
}

class _GatedStore extends NexModuleStore {
  _GatedStore(NexTestHarness harness, String module)
    : super(harness.services, module);

  Completer<void>? _gate;
  bool _gateUsed = false;
  int templatePutStarted = 0;
  int templatePutCount = 0;
  Object? lastError;

  void holdNextTemplatePut() {
    _gate = Completer<void>();
    _gateUsed = false;
  }

  void releaseTemplatePut() {
    final gate = _gate;
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) async {
    if (kind == notebookTemplateKind) {
      templatePutStarted++;
      try {
        if (_gate != null && !_gateUsed) {
          _gateUsed = true;
          await _gate!.future;
        }
        await super.put(kind, id, body);
        templatePutCount++;
      } catch (e) {
        lastError = e;
        rethrow;
      }
      return;
    }
    await super.put(kind, id, body);
  }
}
