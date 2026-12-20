import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/words/words_card_page.dart';
import 'package:nex_client/modules/words/words_models.dart';
import 'package:nex_client/modules/words/words_screen.dart';

import '../../support/nex_harness.dart';
import '../../support/text_input.dart';

/// A store whose card list waits on [cardGate], to close a form while its
/// suggested language is still loading.
class _SlowListStore implements NexModuleStore {
  _SlowListStore(this.inner, this.cardGate);
  final NexModuleStore inner;
  final Completer<void> cardGate;

  @override
  Future<void> quarantine(ModuleRecord record) => inner.quarantine(record);
  @override
  Future<void> deleteRecords(List<({String kind, String id})> records) =>
      inner.deleteRecords(records);
  @override
  Stream<void> get draftChanges => inner.draftChanges;
  @override
  bool get remindersEnabled => inner.remindersEnabled;
  @override
  bool get solarCalendar => inner.solarCalendar;
  @override
  Future<bool> setReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => inner.setReminder(
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );
  @override
  Future<bool> setDailyReminder(
    String key, {
    required String sourceKind,
    required String sourceId,
    required DateTime at,
    required String title,
    required String body,
  }) => inner.setDailyReminder(
    key,
    sourceKind: sourceKind,
    sourceId: sourceId,
    at: at,
    title: title,
    body: body,
  );
  @override
  Future<void> clearReminder(String key) => inner.clearReminder(key);
  @override
  Future<void> withdrawReminder(String key) => inner.withdrawReminder(key);
  @override
  String get module => inner.module;
  @override
  Stream<void> get changes => inner.changes;
  @override
  String newId() => inner.newId();
  @override
  Future<List<ModuleRecord>> list(String kind) async {
    if (kind == 'card') await cardGate.future;
    return inner.list(kind);
  }

  @override
  Future<Map<String, Object?>?> get(String kind, String id) =>
      inner.get(kind, id);
  @override
  Future<void> put(String kind, String id, Map<String, Object?> body) =>
      inner.put(kind, id, body);
  @override
  Future<void> delete(String kind, String id) => inner.delete(kind, id);
}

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
    EdgeInsets viewInsets = EdgeInsets.zero,
  }) => MaterialApp(
    locale: locale,
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: textScaler, viewInsets: viewInsets),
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
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('words-hero')), findsNothing);
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('lantern'), findsNothing);
    expect(find.byKey(const ValueKey('words-search-count')), findsOneWidget);
    // The example is on the row itself, so the meaning and its sentence
    // are read without opening the word.
    expect(find.text('Small steps build a resilient routine.'), findsOneWidget);

    // Clearing the search brings the review panel back.
    await tester.enterText(find.byKey(const ValueKey('words-search')), '');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('words-hero')), findsOneWidget);
    expect(find.text('lantern'), findsOneWidget);
  });

  testWidgets('search keeps the keyboard when the review panel changes', (
    tester,
  ) async {
    final store = await seed();
    await tester.pumpWidget(
      host(WordsScreen(store: store), locale: const Locale('fa')),
    );
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('words-search'));
    await tester.tap(search);
    await tester.pumpAndSettle();
    final focus = FocusManager.instance.primaryFocus;
    double fieldY() => tester.getTopLeft(search).dy;
    final expanded = fieldY();
    tester.testTextInput.enterText('ت');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final midway = fieldY();
    expect(midway, lessThan(expanded));
    expect(FocusManager.instance.primaryFocus, same(focus));
    await tester.pumpAndSettle();
    expect(fieldY(), lessThan(midway));
    // Unlike tester.enterText, the keyboard cannot refocus a replaced field.
    for (final query in ['تا', '', 'r', 're']) {
      tester.testTextInput.enterText(query);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(tester.widget<TextField>(search).controller!.text, query);
    }
    expect(find.text('resilient'), findsOneWidget);
    expect(find.text('lantern'), findsNothing);
  });

  testWidgets('reduced motion collapses the review panel immediately', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    final store = await seed();
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('words-search'));
    final panel = find.byKey(const ValueKey('words-hero'));
    expect(panel, findsOneWidget);
    await tester.enterText(search, 'r');
    await tester.pump();
    expect(panel, findsNothing);
    tester.testTextInput.enterText('');
    await tester.pump();
    expect(panel, findsOneWidget);
  });

  testWidgets('a search with no result offers to add that word', (
    tester,
  ) async {
    final store = await seed();
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('words-search')), 'zzz');
    await tester.pumpAndSettle();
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
    await tester.pumpAndSettle();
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

  testWidgets(
    'a word hidden by a filter is shown, not offered as a duplicate',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await seed();
      await tester.pumpWidget(host(WordsScreen(store: store)));
      await tester.pumpAndSettle();

      // The words are new, so the «Due» filter hides them.
      await tester.tap(find.byKey(const ValueKey('words-filter-filterDue')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('words-search')),
        'resilient',
      );
      await tester.pump();
      expect(
        find.textContaining('hidden by the current filter'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('words-no-match-add')), findsNothing);
      expect(find.byKey(const ValueKey('words-no-match-show')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('words-no-match-show')));
      await tester.pump();
      // The search text stays and the saved word is on screen.
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('words-search')))
            .controller!
            .text,
        'resilient',
      );
      expect(find.byKey(const ValueKey('words-card-w1')), findsOneWidget);
      expect(find.byKey(const ValueKey('words-no-match-show')), findsNothing);
    },
  );

  testWidgets('a searched word with another draft asks, and resume keeps it', (
    tester,
  ) async {
    final store = await seed();
    await store.put('draft', 'card:new', {
      'v': 1,
      'base': '{}',
      'fields': {
        'headword': 'draftword',
        'language': 'فارسی',
        'meaning': 'draft meaning',
        'example': '',
        'note': '',
        'tag': '',
        'recordId': 'draft-record',
        'createdAt': '2026-11-02T09:00:00',
        'deckId': '',
      },
    });
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('words-search')), 'zzz');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-no-match-add')));
    await tester.pumpAndSettle();
    expect(find.text('An unsaved draft is waiting'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('words-draft-choice-resume')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-headword')))
          .controller!
          .text,
      'draftword',
    );
    // The draft keeps its own language instead of the suggested one.
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-language')))
          .controller!
          .text,
      'فارسی',
    );
    expect(
      tester
          .widget<NexTextField>(
            find.byKey(const ValueKey('words-field-meaning')),
          )
          .controller
          .text,
      'draft meaning',
    );

    // Back keeps the draft and the search text on the home page.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-search')))
          .controller!
          .text,
      'zzz',
    );
    final draft = await store.get('draft', 'card:new');
    expect((draft!['fields']! as Map)['headword'], 'draftword');
    expect((draft['fields']! as Map)['language'], 'فارسی');
  });

  testWidgets('starting the searched word keeps the old draft until edited', (
    tester,
  ) async {
    final store = await seed();
    await store.put('draft', 'card:new', {
      'v': 1,
      'base': '{}',
      'fields': {
        'headword': 'draftword',
        'language': 'فارسی',
        'meaning': 'draft meaning',
        'example': '',
        'note': '',
        'tag': '',
        'recordId': 'draft-record',
        'createdAt': '2026-11-02T09:00:00',
        'deckId': '',
      },
    });
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('words-search')), 'zzz');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-no-match-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-draft-choice-start')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-headword')))
          .controller!
          .text,
      'zzz',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-language')))
          .controller!
          .text,
      'English',
    );
    expect(
      tester
          .widget<NexTextField>(
            find.byKey(const ValueKey('words-field-meaning')),
          )
          .controller
          .text,
      isEmpty,
    );
    // Nothing was typed yet, so the earlier draft is still in storage.
    final draft = await store.get('draft', 'card:new');
    expect((draft!['fields']! as Map)['headword'], 'draftword');
    expect((draft['fields']! as Map)['language'], 'فارسی');
    expect((draft['fields']! as Map)['meaning'], 'draft meaning');

    // Typing in the new form, then saving it, never rewrites the old draft.
    await enterNexText(
      tester,
      find.byKey(const ValueKey('words-field-meaning')),
      'new meaning',
    );
    await tester.pump(const Duration(milliseconds: 400));
    final typedDraft = await store.get('draft', 'card:new');
    expect((typedDraft!['fields']! as Map)['headword'], 'draftword');
    expect((typedDraft['fields']! as Map)['language'], 'فارسی');
    expect((typedDraft['fields']! as Map)['meaning'], 'draft meaning');

    // Back keeps the second draft reachable without touching the first.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-no-match-add')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NexTextField>(
            find.byKey(const ValueKey('words-field-meaning')),
          )
          .controller
          .text,
      'new meaning',
    );

    // Saving uses the searched word, and the home search text stays.
    await tester.tap(find.byKey(const ValueKey('words-card-save')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-search')))
          .controller!
          .text,
      'zzz',
    );
    final records = await store.list('card');
    final saved = records.where((record) => record.body['headword'] == 'zzz');
    expect(saved, hasLength(1));
    expect(saved.single.body['meaning'], 'new meaning');
    // The earlier draft still has its own text and language after the save.
    final afterSave = await store.get('draft', 'card:new');
    expect((afterSave!['fields']! as Map)['headword'], 'draftword');
    expect((afterSave['fields']! as Map)['language'], 'فارسی');
    expect((afterSave['fields']! as Map)['meaning'], 'draft meaning');

    // And it can still be opened for editing from a fresh «Add a word».
    await tester.tap(find.byKey(const ValueKey('words-add')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-headword')))
          .controller!
          .text,
      'draftword',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-language')))
          .controller!
          .text,
      'فارسی',
    );
  });

  testWidgets('a matching draft keeps its empty language as it was', (
    tester,
  ) async {
    final store = await seed();
    await store.put('draft', 'card:new', {
      'v': 1,
      'base': '{}',
      'fields': {
        'headword': 'zzz',
        'language': '',
        'meaning': 'draft meaning',
        'example': '',
        'note': '',
        'tag': '',
        'recordId': 'draft-record',
        'createdAt': '2026-11-02T09:00:00',
        'deckId': '',
      },
    });
    await tester.pumpWidget(host(WordsScreen(store: store)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('words-search')), 'zzz');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('words-no-match-add')));
    await tester.pumpAndSettle();
    // Same word: the draft opens with no question.
    expect(find.text('An unsaved draft is waiting'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-headword')))
          .controller!
          .text,
      'zzz',
    );
    // Restoring a draft never fills its empty language with «English».
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('words-field-language')))
          .controller!
          .text,
      '',
    );
    expect(
      tester
          .widget<NexTextField>(
            find.byKey(const ValueKey('words-field-meaning')),
          )
          .controller
          .text,
      'draft meaning',
    );
  });

  testWidgets('closing the form while the language loads stays safe', (
    tester,
  ) async {
    final inner = NexModuleStore(harness.services, 'words');
    final gate = Completer<void>();
    final store = _SlowListStore(inner, gate);
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-form'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => WordsCardPage(store: store),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-form')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // The suggested language is still loading; leave the form now.
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WordsCardPage), findsNothing);

    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(await inner.list('draft'), isEmpty);
  });

  testWidgets('save stays reachable with large text and the keyboard open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await seed();
    await tester.pumpWidget(
      host(
        WordsCardPage(store: store),
        textScaler: const TextScaler.linear(2),
        viewInsets: const EdgeInsets.only(bottom: 300),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final save = find.byKey(const ValueKey('words-card-save'));
    expect(save.hitTestable(), findsOneWidget);
    final rect = tester.getRect(save);
    // Above the open keyboard, not behind it.
    expect(rect.bottom, lessThanOrEqualTo(640 - 300));
    expect(rect.top, greaterThanOrEqualTo(0));
  });
}
