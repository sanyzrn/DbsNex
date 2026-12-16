import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/l10n/app_localizations_en.dart';
import 'package:nex_client/modules/module_registry.dart';
import 'package:nex_client/modules/module_shared.dart';
import 'package:nex_client/modules/nex_module_store.dart';
import 'package:nex_client/modules/nex_stored_module.dart';
import 'package:nex_client/modules/parking/parking_models.dart';
import 'package:nex_client/modules/words/words_models.dart';
import 'package:nex_client/modules/words/words_review_page.dart';
import 'package:nex_client/widgets/module_peek.dart';

import 'modules/installments/fixtures.dart';
import 'support/nex_harness.dart';

/// 2.8.5: every module says what it holds at a glance, and a tap on its
/// pinned tile opens a quick view before the module.
void main() {
  final l10n = AppLocalizationsEn();
  late NexTestHarness h;
  setUp(() async => h = await NexTestHarness.create(name: 'glance_'));
  tearDown(() => h.dispose());

  NexStoredModule module(String id) => nexModulesById[id]! as NexStoredModule;
  NexModuleStore store(String id) => NexModuleStore(h.services, id);

  test('every folder module has a glance, empty or not', () async {
    for (final m in nexModules.whereType<NexStoredModule>()) {
      final glance = await m.glance(store(m.id), l10n, DateTime.now());
      expect(glance, isNotNull, reason: m.id);
      expect(glance!.headline.trim(), isNotEmpty, reason: m.id);
    }
  });

  test('a parked car is on its tile: where it is and the time left', () async {
    final now = DateTime(2026, 11, 18, 10);
    await store('parking').put(
      ParkingModels.session,
      's1',
      ParkingModels.sessionBody(
        vehicle: 'Pride',
        place: 'Tirajeh mall',
        floor: '-2',
        spot: 'B14',
        landmark: 'by the lifts',
        startedAt: now.subtract(const Duration(minutes: 40)),
        expiresAt: now.add(const Duration(minutes: 80)),
      ),
    );
    final glance = (await module('parking')
        .glance(store('parking'), l10n, now))!;
    expect(glance.headline, 'Tirajeh mall · -2 · B14');
    expect(glance.detail, '1 h 20 min left');
    expect(glance.facts.map((f) => f.value), contains('by the lifts'));
  });

  test('the asset book stays covered on the home screen', () async {
    final glance = (await module('assets')
        .glance(store('assets'), l10n, DateTime.now()))!;
    expect(glance.facts, isEmpty);
    expect(glance.headline, 'Your book is covered');
  });

  test(
    'Expenses keeps amounts in Peek and honors the hide-amounts preference',
    () async {
      final now = DateTime.now();
      final expenses = store('expenses');
      await expenses.put('tx', 'private-payment', {
        'type': 'expense',
        'amountRial': 125000,
        'date': now.toIso8601String(),
        'note': 'Private purchase',
      });
      Future<ModuleGlance> load() async =>
          (await module('expenses').glance(expenses, l10n, now))!;
      final visibleAmounts = await load();
      expect(visibleAmounts.headline, '1 payment this month');
      expect(visibleAmounts.detail, isNull);
      expect(
        visibleAmounts.facts.map((fact) => fact.value),
        contains('12,500 toman'),
      );

      await expenses.put('settings', 'main', {'hideAmounts': true});
      final hiddenAmounts = await load();
      expect(hiddenAmounts.headline, visibleAmounts.headline);
      expect(
        hiddenAmounts.facts.map((fact) => fact.value),
        isNot(contains('12,500 toman')),
      );
      expect(hiddenAmounts.facts.first.value, '••••');
    },
  );

  test('habits left today are one line on the dates card, said in the '
      'page\'s language', () async {
    for (final name in ['Read', 'Walk']) {
      await store('habits').put('habit', name, {
        'name': name,
        'note': '',
        'schedule': 'daily',
        'target': 1,
        'archived': false,
        'createdAt': DateTime.now()
            .subtract(const Duration(days: 4))
            .toIso8601String(),
      });
    }
    final today = DateTime.now();
    final dues = await module('habits').dues(
      store('habits'),
      today.subtract(const Duration(days: 60)),
      today.add(const Duration(days: 8)),
    );
    expect(dues, hasLength(1));
    expect(dues.single.title, isEmpty);
    expect(
      module('habits').dueLabel(l10n, dues.single.kind),
      '2 habits left for today',
    );
  });

  testWidgets('the quick view shows the glance and opens the module', (
    tester,
  ) async {
    await h.preferences.setModuleOn('parking', true);
    final now = DateTime.now();
    await tester.runAsync(
      () => store('parking').put(
        ParkingModels.session,
        's1',
        ParkingModels.sessionBody(
          vehicle: '',
          place: 'Office',
          floor: '',
          spot: '',
          landmark: '',
          startedAt: now.subtract(const Duration(minutes: 5)),
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => nexShowModulePeek(
                context,
                module: module('parking'),
                services: h.services,
                preferences: h.preferences,
              ),
              child: const Text('tile'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('tile'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ModulePeek), findsOneWidget);
    expect(find.text('Office'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('peek-open')));
    await tester.pumpAndSettle();
    expect(find.byType(ModulePeek), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a review due in Peek opens the review session', (tester) async {
    await h.preferences.setModuleOn('words', true);
    await store('words').put(
      'card',
      'word',
      const WordCard(
        id: 'word',
        headword: 'tree',
        language: 'en',
        createdAtIso: '2026-01-01',
        reps: 1,
        due: '2026-01-02',
      ).toRecord(),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => nexShowModulePeek(
              context,
              module: module('words'),
              services: h.services,
              preferences: h.preferences,
            ),
            child: const Text('Open preview'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
    final action = find.descendant(
      of: find.byType(ModulePeek),
      matching: find.widgetWithIcon(InkWell, Icons.school_outlined),
    );
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byType(WordsReviewPage), findsOneWidget);
  });

  testWidgets('Peek groups private dates without revealing the purchase', (
    tester,
  ) async {
    await h.preferences.setModuleOn('installments', true);
    await store('installments').put(
      'purchase',
      'private-installment',
      purchaseBody(
        title: 'Private purchase',
        rows: [rowBody('due', 723450, due: '2026-02-15')],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ModulePeek(
            module: module('installments'),
            services: h.services,
            preferences: h.preferences,
            clock: () => DateTime(2026, 2, 13),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 private date'), findsOneWidget);
    expect(find.textContaining('Private purchase'), findsNothing);
    expect(find.textContaining('72,345'), findsNothing);
    expect(
      find.byKey(const ValueKey('peek-open')).hitTestable(),
      findsOneWidget,
    );
  });

  test('a dose not taken before today is not left to do', () async {
    final medicine = module('medicine');
    final today = DateTime.now();
    final dues = await medicine.dues(
      store('medicine'),
      today.subtract(const Duration(days: 60)),
      today.add(const Duration(days: 8)),
    );
    expect(
      dues.where(
        (d) =>
            d.kind == 'dose' &&
            d.at.isBefore(DateTime(today.year, today.month, today.day)),
      ),
      isEmpty,
    );
  });

  test('nexTomanText groups whole tomans and keeps a tenth', () {
    expect(nexTomanText(BigInt.from(125000), l10n), '12,500 toman');
    expect(nexTomanText(BigInt.from(125005), l10n), '12,500.5 toman');
  });
}
