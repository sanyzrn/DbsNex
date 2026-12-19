import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/words/words_card_page.dart';
import 'package:nex_client/modules/words/words_models.dart';
import 'package:nex_client/modules/words/words_screen.dart';

import '../../support/nex_harness.dart';

/// The path a person walks most often: finding a word, reading its meaning
/// and example, and going straight into adding or correcting it.
void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'words_flow_');
  });
  tearDown(() => harness.dispose());

  Widget host(
    Widget home, {
    Locale locale = const Locale('en'),
    ThemeData? theme,
    TextScaler textScaler = TextScaler.noScaling,
  }) => MaterialApp(
    locale: locale,
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child!,
    ),
    home: home,
  );

  Future<NexModuleStore> seed() async {
    final store = NexModuleStore(harness.services, 'words');
    await store.put('card', 'w1', {
      'schema': 2,
      'headword': 'resilient',
      'language': 'English',
      'meaning': 'تاب‌آور؛ کسی که پس از دشواری دوباره توان پیدا می‌کند',
      'example': 'Small steps build a resilient routine.',
      'createdAt': '2026-11-02T09:00:00',
    });
    await store.put('card', 'w2', {
      'schema': 2,
      'headword': 'lantern',
      'language': 'English',
      'meaning': 'a light to carry',
      'createdAt': '2026-11-03T09:00:00',
    });
    return store;
  }

  testWidgets('search lifts results above the review panel, in either script', (
    tester,
  ) async {
    final store = await seed();
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('words-hero')), findsOneWidget);

    // A Persian query with a plain space finds the half-space in the meaning.
    await tester.enterText(
      find.byKey(const ValueKey('words-search')),
      'تاب آور',
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('words-hero')), findsNothing);
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('lantern'), findsNothing);
    expect(find.byKey(const ValueKey('words-search-count')), findsOneWidget);
    // The example is on the row itself, so the meaning and its sentence
    // are read without opening the word.
    expect(find.text('Small steps build a resilient routine.'), findsOneWidget);

    // Clearing the search brings the review panel back.
    await tester.enterText(find.byKey(const ValueKey('words-search')), '');
    await tester.pump();
    expect(find.byKey(const ValueKey('words-hero')), findsOneWidget);
    expect(find.text('lantern'), findsOneWidget);
  });

  testWidgets('a search with no result offers to add that word', (
    tester,
  ) async {
    final store = await seed();
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('words-search')), 'zzz');
    await tester.pump();
    expect(find.text('No words match these filters.'), findsOneWidget);
    expect(find.byKey(const ValueKey('words-no-match-clear')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('words-no-match-add')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-headword')))
          .controller!
          .text,
      'zzz',
    );
    // The save is on screen without scrolling to the end of the form.
    final save = find.byKey(const ValueKey('words-card-save'));
    expect(save.hitTestable(), findsOneWidget);
    // Going back without saving keeps the search; clearing it goes back
    // to the whole list.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-no-match-clear')));
    await tester.pump();
    expect(find.byKey(const ValueKey('words-hero')), findsOneWidget);
    expect(find.text('resilient'), findsOneWidget);
  });

  for (final entry in [
    ('Light', nexSoftLightTheme()),
    ('Dark', nexSoftDarkTheme()),
    ('Night', nexNightTheme()),
  ]) {
    testWidgets('narrow, large text and mixed scripts hold in ${entry.$1}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await seed();
      await tester.pumpWidget(
        host(
          WordsScreen(store: store),
          theme: entry.$2,
          locale: const Locale('fa'),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final card = WordCard.fromRecord('w1', (await store.get('card', 'w1'))!);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        host(
          WordsCardPage(store: store, card: card),
          theme: entry.$2,
          locale: const Locale('fa'),
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The word being edited names the page, and save stays in reach.
      expect(
        find.descendant(
          of: find.byType(NexAppBar),
          matching: find.text('resilient'),
        ),
        findsOneWidget,
      );
      final save = find.byKey(const ValueKey('words-card-save'));
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(640));
    });
  }
}
