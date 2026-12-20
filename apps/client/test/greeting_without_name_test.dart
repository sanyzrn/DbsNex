import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_greeting_text.dart';

import 'support/nex_harness.dart';

/// 2.1.6: with no name set, "What have you got, {name}?" came out as "What
/// have you got, ?" — only a comma at the very end used to be taken off.
void main() {
  for (final language in ['en', 'fa']) {
    test('$language: every greeting reads whole without a name', () async {
      final l10n = await AppLocalizations.delegate.load(Locale(language));
      final phrases = <String Function(String)>[
        l10n.greetingMorning,
        l10n.greetingMorningB,
        l10n.greetingMorningC,
        l10n.greetingAfternoon,
        l10n.greetingAfternoonB,
        l10n.greetingAfternoonC,
        l10n.greetingEvening,
        l10n.greetingEveningB,
        l10n.greetingEveningC,
        l10n.greetingNight,
        l10n.greetingNightB,
        l10n.greetingNightC,
      ];
      for (final phrase in phrases) {
        final name = language == 'fa' ? 'سعید' : 'Saeed';
        final named = phrase(name);
        expect(named, matches(RegExp('^.+$name[,، ]+.+\$')));
        final text = nexUnnamedGreeting(phrase);
        expect(text, isNot(contains('\u0000')));
        expect(text, isNot(matches(RegExp(r'[,،]\s*[?؟]?$'))), reason: text);
        expect(text, isNot(endsWith(' ')));
        expect(text, isNotEmpty);
      }
    });
  }

  test('the slot and its comma go, the question mark stays', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    final fa = await AppLocalizations.delegate.load(const Locale('fa'));
    expect(
      nexUnnamedGreeting(en.greetingAfternoonB),
      "Hey, how's your day going?",
    );
    // The slot in the middle of a phrase (2.4.0): the space before it goes.
    expect(nexUnnamedGreeting(fa.greetingMorningB), 'صبح بخیر، امروزت روشن');
    expect(nexUnnamedGreeting(en.greetingNight), 'Hey, still up?');
    expect(
      nexUnnamedGreeting(en.greetingMorning),
      'Morning, hope today starts well',
    );
    expect(nexUnnamedGreeting(fa.greetingNight), 'خب، هنوز بیداری؟');
  });

  // 2.4.0: the greeting is in the app's language, whatever script the name
  // is written in — "صبحت بخیر، Saeed", not a whole English line in a
  // Persian app.
  for (final (language, name, script) in [
    ('fa', 'Saeed', r'[\u0600-\u06FF]'),
    ('en', 'سعید', r'[A-Za-z]{3}'),
  ]) {
    testWidgets('$language with the name "$name" greets in $language', (
      tester,
    ) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setLocale(language);
      await h.preferences.setDisplayName(name);
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final line = find.textContaining(name);
      expect(line, findsWidgets);
      final greeting = tester.widget<Text>(line.first);
      expect(
        greeting.style?.fontFamily,
        language == 'fa' ? 'DastkhatBar' : 'Fraunces',
      );
      expect(greeting.style?.fontWeight, FontWeight.w400);
      expect(greeting.style?.fontSize, language == 'fa' ? 23 : 24);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(line.first).style?.fontSize,
        language == 'fa' ? 26 : 28,
      );
      final text = greeting.data!;
      expect(text.replaceAll(name, ''), matches(RegExp(script)), reason: text);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
