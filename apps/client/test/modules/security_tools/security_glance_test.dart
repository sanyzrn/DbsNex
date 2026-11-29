import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/security_tools/security_glance.dart';

import '../../support/nex_harness.dart';

/// The quick view's counts (2.8.5): what a person can still act on, never a
/// check the service does not offer.
void main() {
  late NexTestHarness h;
  late NexModuleStore store;
  setUp(() async {
    h = await NexTestHarness.create(name: 'security_glance_');
    store = NexModuleStore(h.services, 'security_tools');
  });
  tearDown(() => h.dispose());
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('counts follow the checks an account can still act on', () async {
    await store.put('account', 'a', {
      'v': 1,
      'label': 'Personal email',
      'checks': {
        'unique': 'done',
        'mfa': 'todo',
        'recovery': 'unavailable',
        'sessions': 'unknown',
        'phone': 'done',
      },
    });
    final glance = (await securityGlance(store, l10n, DateTime(2026, 11, 29)))!;
    expect(glance.headline, '1 account has actions to review');
    expect(glance.detail, '1 account');
    // unique and phone are done; recovery is offered away and leaves the sum.
    expect(glance.progress, 2 / 4);
    expect(glance.facts.single.label, 'Personal email');
    expect(glance.facts.single.value, '2 of 4');
    expect(glance.facts.single.strong, isTrue);
  });

  test(
    'a checklist with nothing offered away and nothing done draws a bar',
    () async {
      await store.put('account', 'a', {
        'v': 1,
        'label': 'Personal email',
        'checks': const {},
      });
      final glance = (await securityGlance(
        store,
        l10n,
        DateTime(2026, 11, 29),
      ))!;
      expect(glance.headline, '1 account has actions to review');
      expect(glance.detail, '1 account');
      expect(glance.progress, 0);
      expect(glance.facts.single.value, '0 of 5');
    },
  );

  test(
    'an account whose checks are all offered away shows no bar to finish',
    () async {
      await store.put('account', 'a', {
        'v': 1,
        'label': 'Old service',
        'checks': {
          'unique': 'unavailable',
          'mfa': 'unavailable',
          'recovery': 'unavailable',
          'sessions': 'unavailable',
          'phone': 'unavailable',
        },
      });
      final glance = (await securityGlance(
        store,
        l10n,
        DateTime(2026, 11, 29),
      ))!;
      expect(glance.headline, 'No checklist actions left');
      expect(glance.progress, isNull);
      expect(glance.facts.single.value, 'Nothing left to review');
      expect(glance.facts.single.strong, isFalse);
    },
  );

  test('a done check against offered-away ones fills the bar it can', () async {
    await store.put('account', 'a', {
      'v': 1,
      'label': 'Old service',
      'checks': {
        'unique': 'done',
        'mfa': 'unavailable',
        'recovery': 'unavailable',
        'sessions': 'unavailable',
        'phone': 'unavailable',
      },
    });
    final glance = (await securityGlance(store, l10n, DateTime(2026, 11, 29)))!;
    expect(glance.headline, 'No checklist actions left');
    expect(glance.progress, 1);
    expect(glance.facts.single.value, '1 of 1');
  });

  test(
    'an unreadable record is not a checklist and says the empty line',
    () async {
      await store.put('account', 'a', {'v': 2, 'label': ''});
      final glance = (await securityGlance(
        store,
        l10n,
        DateTime(2026, 11, 29),
      ))!;
      expect(glance.headline, 'Check your first account');
      expect(glance.facts, isEmpty);
    },
  );
}
