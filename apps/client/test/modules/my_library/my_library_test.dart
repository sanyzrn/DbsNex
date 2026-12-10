import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/my_library/module.dart';
import 'package:nex_client/modules/my_library/progress.dart';
import 'package:nex_client/modules/my_library/shelves.dart';
import 'package:nex_client/modules/my_library/templates.dart';

import '../../support/nex_harness.dart';
import '../../support/notebook_test_flows.dart';
import '../../support/text_input.dart';

void main() {
  testNotebookModule(const MyLibraryModule(), [28]);

  testWidgets('a book marked read is not counted as still being read', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'my_library_reading_');
    addTearDown(harness.dispose);
    await harness.preferences.setModuleOn('my_library', true);
    final store = NexModuleStore(harness.services, 'my_library');
    await store.put('page', 'b1', {
      'template': 'books',
      'title': 'Finished book',
      'state': 'finished',
      'started': '2026-01-01',
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MyLibraryModule().screen(store),
      ),
    );
    await settleNotebook(tester);
    expect(find.textContaining('1 reading'), findsNothing);
  });

  group('reading progress', () {
    test('a book states its place in itself, clamped inside its covers', () {
      final halfway = myLibraryProgress({'pages': 300, 'currentPage': 120});
      expect(halfway!.current, 120);
      expect(halfway.total, 300);
      expect(halfway.percent, closeTo(0.4, 0.001));
      // A page typed past the end is still the book, not an overflowing bar.
      expect(
        myLibraryProgress({'pages': 300, 'currentPage': 400})!.current,
        300,
      );
      expect(myLibraryProgress({'pages': 300, 'currentPage': -5})!.current, 0);
      // A book that never said its pages has no progress to state.
      expect(myLibraryProgress({'currentPage': 50}), isNull);
      expect(myLibraryProgress({'pages': 0, 'currentPage': 50}), isNull);
      expect(myLibraryProgress({}), isNull);
      // Whatever digits the page was written with.
      final persian = myLibraryProgress({'pages': '۲۰۰', 'currentPage': '۵۰'});
      expect(persian!.current, 50);
      expect(persian.percent, closeTo(0.25, 0.001));
    });

    test('stars read a one-to-five rating, hollow to five', () {
      expect(myLibraryStars({'rating': '4'}), '★★★★☆');
      expect(myLibraryStars({'rating': '5'}), '★★★★★');
      expect(myLibraryStars({'rating': '3'}), '★★★☆☆');
      expect(myLibraryStars({'rating': '1'}), '★☆☆☆☆');
      expect(myLibraryStars({}), '');
      expect(myLibraryStars({'rating': '9'}), '');
      expect(myLibraryStars({'rating': 'soon'}), '');
    });

    test('the shelf groups by state in the order the bookshelf reads', () {
      final template = myLibraryTemplates.single;
      double? orderOf(String state) =>
          myLibraryShelfGroup(template, {'state': state})?.order as double?;
      expect(orderOf('reading'), 4.0);
      expect(orderOf('queued'), 3.0);
      expect(orderOf('wishlist'), 2.0);
      expect(orderOf('finished'), 1.0);
      expect(myLibraryShelfGroup(template, {'state': ''}), isNull);
      expect(myLibraryShelfGroup(template, {'state': 'not-a-shelf'}), isNull);
    });

    test('the year counts its finished books, pages and quotes', () {
      final year = DateTime(2026, 6, 15);
      final records = [
        _book('a', {
          'state': 'finished',
          'ended': '2026-03-01',
          'pages': 200,
          'currentPage': 200,
          'quotes': [
            {'page': 20, 'quote': 'A line'},
          ],
        }),
        _book('b', {
          'state': 'finished',
          'ended': '2025-12-31',
          'pages': 100,
          'currentPage': 100,
        }),
        _book('c', {'state': 'reading', 'pages': 400, 'currentPage': 100}),
        _book('d', {'state': 'wishlist'}),
        _book('e', {'state': 'finished', 'ended': '2026-01-05'}),
        _book('arch', {'state': 'reading'}, archived: true),
      ];
      final reading = myLibraryYear(records, year);
      expect(reading.finished, 2);
      // The pages the records themselves say have been read: every active
      // book's own current page, finished or not, whatever year it ended.
      expect(reading.pages, 200 + 100 + 100);
      expect(reading.quotes, 1);
      expect(reading.reading, 1);
      expect(reading.wishlist, 1);
    });

    test('the quote summary carries the book, its stars and its lines', () {
      final text = myLibraryQuoteSummaryText({
        'title': 'The Little Prince',
        'author': 'Saint-Exupéry',
        'rating': '4',
        'quotes': [
          {'page': 27, 'quote': 'What is essential is invisible to the eye.'},
          {'page': 72, 'quote': 'You become responsible for what you tamed.'},
        ],
      }, persian: false);
      expect(text, contains('The Little Prince — Saint-Exupéry'));
      expect(text, contains('★★★★☆'));
      expect(text, contains('(p. 27)'));
      expect(text, contains('invisible to the eye'));
      final persian = myLibraryQuoteSummaryText({
        'title': 'شازده کوچک',
        'rating': '5',
        'quotes': [
          {'page': 27, 'quote': 'با دل بسازیم.'},
        ],
      }, persian: true);
      expect(persian, contains('شازده کوچک'));
      expect(persian, contains('★★★★★'));
      expect(persian, contains('ص. ۲۷'));
    });
  });

  group('the home page', () {
    late NexTestHarness harness;
    late NexModuleStore store;

    setUp(() async {
      harness = await NexTestHarness.create(name: 'my_library_home_');
      await harness.preferences.setModuleOn('my_library', true);
      store = NexModuleStore(harness.services, 'my_library');
    });
    tearDown(() => harness.dispose());

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MyLibraryModule().screen(store),
        ),
      );
      await settleNotebook(tester);
    }

    testWidgets('the books being read show their place in themselves', (
      tester,
    ) async {
      await store.put('page', 'b1', {
        'template': 'books',
        'title': 'The Wall',
        'author': 'Sartre',
        'state': 'reading',
        'started': '2026-06-01',
        'pages': 300,
        'currentPage': 90,
        'rating': '4',
      });
      await pump(tester);
      expect(find.text('The Wall'), findsOneWidget);
      expect(find.byKey(const ValueKey('library-progress-b1')), findsOneWidget);
      expect(find.textContaining('30%'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('library-stat-statFinished')),
        findsOneWidget,
      );
      // The shelf row states every shelf's count.
      expect(
        find.byKey(const ValueKey('library-shelf-shelfReading')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('library-shelf-shelfWishlist')),
        findsOneWidget,
      );
    });

    testWidgets('a quick page update writes the record and nothing else', (
      tester,
    ) async {
      await store.put('page', 'b1', {
        'template': 'books',
        'title': 'The Wall',
        'author': 'Sartre',
        'state': 'reading',
        'pages': 300,
        'currentPage': 90,
        'rating': '4',
        'lent': 'keeps riding along',
      });
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('library-update-b1')));
      await settleNotebook(tester);
      final field = find.byKey(const ValueKey('library-page-field'));
      expect(field, findsOneWidget);
      await enterNexText(tester, field, '150');
      await tester.tap(find.byKey(const ValueKey('library-page-save')));
      await settleNotebook(tester);
      final saved = await tester.runAsync(() => store.get('page', 'b1'));
      expect(saved!['currentPage'], 150);
      expect(saved['rating'], '4');
      expect(saved['lent'], 'keeps riding along');
      expect(saved['state'], 'reading');
      expect(find.byKey(const ValueKey('library-progress-b1')), findsOneWidget);
    });

    testWidgets(
      'a book reaching its last page can be finished from the sheet',
      (tester) async {
        await store.put('page', 'b1', {
          'template': 'books',
          'title': 'The Wall',
          'state': 'reading',
          'pages': 300,
          'currentPage': 295,
        });
        await pump(tester);
        await tester.tap(find.byKey(const ValueKey('library-update-b1')));
        await settleNotebook(tester);
        // The shelf a book has earned shows itself once the page reaches it.
        expect(find.byKey(const ValueKey('library-page-finish')), findsNothing);
        await enterNexText(
          tester,
          find.byKey(const ValueKey('library-page-field')),
          '300',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('library-page-finish')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('library-page-finish')));
        await settleNotebook(tester);
        final saved = await tester.runAsync(() => store.get('page', 'b1'));
        expect(saved!['currentPage'], 300);
        expect(saved['state'], 'finished');
        expect(notebookDay(saved['ended']), isNotNull);
      },
    );

    testWidgets('a card moves its book to the read shelf itself', (
      tester,
    ) async {
      await store.put('page', 'b1', {
        'template': 'books',
        'title': 'The Wall',
        'state': 'reading',
        'pages': 300,
        'currentPage': 300,
      });
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('library-finish-b1')));
      await settleNotebook(tester);
      final saved = await tester.runAsync(() => store.get('page', 'b1'));
      expect(saved!['state'], 'finished');
      expect(saved['currentPage'], 300);
      // Off the reading shelf, onto the read one, and the banner says so.
      expect(find.byKey(const ValueKey('library-progress-b1')), findsNothing);
      expect(find.textContaining('read shelf'), findsOneWidget);
    });

    testWidgets('excerpts kept on books appear with their pages', (
      tester,
    ) async {
      await store.put('page', 'b1', {
        'template': 'books',
        'title': 'The Wall',
        'state': 'reading',
        'quotes': [
          {'page': 27, 'quote': 'A line worth keeping'},
        ],
      });
      await pump(tester);
      await tester.scrollUntilVisible(find.text('A line worth keeping'), 200);
      expect(find.text('A line worth keeping'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('library-all-quotes')));
      await settleNotebook(tester);
      expect(find.byKey(const ValueKey('library-quotes')), findsOneWidget);
      expect(find.text('A line worth keeping'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('library-quotes-copy-b1')));
      await settleNotebook(tester);
      expect(find.text('Copied.'), findsOneWidget);
    });

    testWidgets('the new-book button opens the shared editor at once', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('notebook-new')));
      await settleNotebook(tester);
      expect(
        find.byKey(const ValueKey('notebook-field-title')),
        findsOneWidget,
      );
      await enterNotebook(tester, 'title', 'A book kept in one tap');
      final save = find.byKey(const ValueKey('notebook-save'));
      await scrollNotebook(tester, save);
      await tester.tap(save);
      await settleNotebook(tester);
      final records = await tester.runAsync(() => store.list('page'));
      expect(records, hasLength(1));
      expect(
        find.byKey(ValueKey('notebook-page-${records!.single.id}')),
        findsOneWidget,
      );
    });

    testWidgets('a Persian home reads the shelf right to left', (tester) async {
      await store.put('page', 'b1', {
        'template': 'books',
        'title': 'کتاب فارسی',
        'state': 'reading',
        'pages': 200,
        'currentPage': 50,
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const MyLibraryModule().screen(store),
        ),
      );
      await settleNotebook(tester);
      expect(find.text('کتاب فارسی'), findsOneWidget);
      expect(find.byKey(const ValueKey('library-progress-b1')), findsOneWidget);
      expect(find.textContaining('۲۵'), findsOneWidget);
    });
  });

  test(
    'the glance reads the shelves through the home\'s own readings',
    () async {
      final harness = await NexTestHarness.create(name: 'my_library_glance_');
      addTearDown(harness.dispose);
      await harness.preferences.setModuleOn('my_library', true);
      final store = NexModuleStore(harness.services, 'my_library');
      await store.put('page', 'a', {
        'template': 'books',
        'title': 'Being read',
        'state': 'reading',
        'pages': 100,
        'currentPage': 40,
        'quotes': [
          {'page': 40, 'quote': 'A kept line'},
        ],
      });
      await store.put('page', 'b', {
        'template': 'books',
        'title': 'Wished',
        'state': 'wishlist',
      });
      final l10n = lookupAppLocalizations(const Locale('en'));
      final glance = await const MyLibraryModule().glance(
        store,
        l10n,
        DateTime(2026, 6, 15),
      );
      expect(glance.headline, '1 being read');
      expect(glance.facts, hasLength(1));
      expect(glance.facts.single.label, 'Quotes kept');
    },
  );
}

ModuleRecord _book(
  String id,
  Map<String, Object?> body, {
  bool archived = false,
}) {
  if (archived) body['archived'] = true;
  return ModuleRecord(
    module: 'my_library',
    kind: 'page',
    id: id,
    body: {'template': 'books', ...body},
    updatedAt: DateTime(2026, 6, 10, 12),
  );
}
