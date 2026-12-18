import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/article_store.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/article_reader/reader_typography.dart';
import 'package:nex_client/screens/article_reader_screen.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  late Directory articlesDir;
  late NexArticleStore store;

  setUp(() async {
    articlesDir = await Directory.systemTemp.createTemp('nex_reader_widget_');
    store = NexArticleStore(articlesDir);
  });

  tearDown(() async {
    if (await articlesDir.exists()) {
      await articlesDir.delete(recursive: true);
    }
  });

  test('Persian articles use Vazirmatn in both reading modes', () {
    for (final serif in [false, true]) {
      final typography = NexReaderTypography(
        isRtl: true,
        textScale: 1,
        serif: serif,
        lineSpacingPreset: 1,
        baseTheme: ThemeData.light(),
      );
      expect(typography.mastheadTitle.fontFamily, 'Vazirmatn');
      expect(
        typography.headingStyle(2, blockRtl: true).fontFamily,
        'Vazirmatn',
      );
      expect(typography.bodyStyle(blockRtl: true).fontFamily, 'Vazirmatn');
      expect(
        typography.bodyStyle(blockRtl: true).fontSize,
        serif ? 19.5 : 16.5,
      );
      expect(
        typography.bodyStyle(blockRtl: false).fontFamily,
        serif ? 'Fraunces' : 'Inter',
      );
    }
  });

  const sampleEnglish = NexArticleDocument(
    url: 'https://example.com/calm-reading',
    title: 'Calm Reading in Small Spaces',
    byline: 'Samira K.',
    siteName: 'Example Journal',
    publishedAt: '2026-06-01T10:00:00Z',
    language: 'en',
    blocks: [
      NexArticleBlock(
        kind: NexArticleBlockKind.heading2,
        text: 'Why focus matters',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.paragraph,
        text: 'A clear typographic hierarchy turns a noisy webpage into a calm page you can finish without strain.',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.blockquote,
        text: 'Good typography is invisible until it is missing.',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.listItem,
        text: 'Headings anchor the structure.',
      ),
    ],
  );

  const samplePersian = NexArticleDocument(
    url: 'https://virgool.io/calm-persian-reading',
    title: 'خواندن آرام و بی‌حاشیه در گوشی‌های باریک',
    byline: 'نگار محمدی',
    siteName: 'ویرگول',
    publishedAt: '2026-06-01T10:00:00Z',
    language: 'fa',
    declaredRtl: true,
    blocks: [
      NexArticleBlock(
        kind: NexArticleBlockKind.heading2,
        text: 'اهمیت فاصلهٔ سطرها در فارسی',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.paragraph,
        text: 'در خط فارسی، رعایت فاصلهٔ مناسب میان سطرها و پرهیز از شلوغی صفحه باعث می‌شود مطالعهٔ طولانی روی نمایشگر کوچک بسیار راحت‌تر باشد.',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.blockquote,
        text: 'متن خوب باید نفس بکشد تا خواننده با آرامش تا پایان همراه بماند.',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.listItem,
        ordered: true,
        index: 1,
        text: 'تیترهای روشن و متمایز برای مسیرخوانی سریع.',
      ),
      NexArticleBlock(
        kind: NexArticleBlockKind.listItem,
        ordered: true,
        index: 2,
        text: 'ذخیرهٔ صرفاً متنی برای مطالعهٔ آفلاین بدون اشغال فضا.',
      ),
    ],
  );

  Widget wrapApp({
    required Widget home,
    Locale locale = const Locale('en'),
    ThemeData? theme,
    TextScaler textScaler = TextScaler.noScaling,
  }) => MaterialApp(
    locale: locale,
    theme: theme ?? nexSoftLightTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: textScaler),
      child: child!,
    ),
    home: home,
  );

  for (final (language, label) in [
    ('en', 'Read in Nex'),
    ('fa', 'خواندن در نکس'),
  ]) {
    testWidgets(
      'the link card has a separate compact reader action in $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create();
        addTearDown(h.dispose);
        final note = (await h.services.captureLink(sampleEnglish.url))!;
        await h.services.articles.save(note.id, sampleEnglish);
        await tester.pumpWidget(
          wrapApp(
            locale: Locale(language),
            textScaler: const TextScaler.linear(1.4),
            home: Scaffold(
              body: NoteDetailSheet(
                services: h.services,
                preferences: h.preferences,
                noteId: note.id,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final card = find.byKey(const ValueKey('link-detail-card'));
        final read = find.byKey(const ValueKey('link-detail-read'));
        final open = find.byKey(const ValueKey('link-detail-open'));
        expect(find.descendant(of: card, matching: read), findsOneWidget);
        expect(find.descendant(of: card, matching: open), findsOneWidget);
        expect(find.descendant(of: open, matching: read), findsNothing);
        expect(
          find.descendant(of: read, matching: find.text(label)),
          findsOneWidget,
        );
        expect(
          tester.getSize(read).width,
          lessThan(tester.getSize(card).width),
        );
        expect(
          find.byKey(const ValueKey('link-detail-offline-badge')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Read fetches only on tap, saves offline, survives restart without internet, and removes copy without touching note',
    (tester) async {
      final h = await NexTestHarness.create(name: 'reader_flow_');
      addTearDown(h.dispose);
      final note = (await h.services.captureLink(sampleEnglish.url))!;
      var fetchCount = 0;

      Future<void> pumpDetail({required NexArticleFetcher fetcher}) async {
        await tester.pumpWidget(
          wrapApp(
            home: Scaffold(
              body: NoteDetailSheet(
                services: h.services,
                preferences: h.preferences,
                noteId: note.id,
                articleFetcher: fetcher,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      // Opening link details must NOT fetch the article.
      await pumpDetail(
        fetcher: (url) async {
          fetchCount++;
          return const NexArticleLoaded(sampleEnglish);
        },
      );
      expect(fetchCount, 0);
      expect(find.byKey(const ValueKey('link-detail-read')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('link-detail-offline-badge')),
        findsNothing,
      );

      // Tapping Read fetches on demand and shows hierarchy.
      await tester.tap(find.byKey(const ValueKey('link-detail-read')));
      await tester.pumpAndSettle();
      expect(fetchCount, 1);
      expect(find.text(sampleEnglish.title), findsOneWidget);
      expect(find.text('Why focus matters'), findsOneWidget);
      expect(
        find.textContaining('A clear typographic hierarchy'),
        findsOneWidget,
      );

      // Explicitly save for offline reading.
      await tester.tap(find.byKey(const ValueKey('reader-offline-action')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('reader-offline-badge')),
        findsOneWidget,
      );
      expect(h.services.articles.has(note.id), isTrue);

      // Pop back to link details: offline badge appears on Read action.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('link-detail-offline-badge')),
        findsOneWidget,
      );

      // Simulate cold app restart + airplane mode (fetcher fails & counts calls).
      final reopened = NexArticleStore(h.root)..open();
      expect(reopened.has(note.id), isTrue);
      var offlineFetchCalls = 0;
      await pumpDetail(
        fetcher: (url) async {
          offlineFetchCalls++;
          return const NexArticleFailed(NexArticleFailure.network);
        },
      );
      await tester.tap(find.byKey(const ValueKey('link-detail-read')));
      await tester.pumpAndSettle();

      // Opens saved article immediately with zero network fetches!
      expect(offlineFetchCalls, 0);
      expect(find.text(sampleEnglish.title), findsOneWidget);
      expect(find.text('Why focus matters'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reader-offline-badge')),
        findsOneWidget,
      );

      // Remove offline copy via confirmation dialog.
      await tester.tap(find.byKey(const ValueKey('reader-offline-action')));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ArticleReaderScreen)),
      );
      expect(find.text(l10n.readerRemoveOfflineTitle), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(NexAlertDialog),
          matching: find.text(l10n.readerRemoveOffline),
        ),
      );
      await tester.pumpAndSettle();

      expect(h.services.articles.has(note.id), isFalse);
      expect(find.byKey(const ValueKey('reader-offline-badge')), findsNothing);
      // Note and link remain completely untouched in the database!
      final stillThere = await h.services.getById(note.id);
      expect(stillThere, isNotNull);
      expect(stillThere!.linkUrl, sampleEnglish.url);
      expect(stillThere.rev, note.rev);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Read recovers from a damaged offline copy', (tester) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final note = (await h.services.captureLink(sampleEnglish.url))!;
    await h.services.articles.save(note.id, sampleEnglish);
    File('${h.root.path}/saved_articles/${note.id}.json')
        .writeAsStringSync('{invalid');
    await tester.pumpWidget(
      wrapApp(
        home: Scaffold(
          body: NoteDetailSheet(
            services: h.services,
            preferences: h.preferences,
            noteId: note.id,
            articleFetcher: (_) async => const NexArticleLoaded(sampleEnglish),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final read = find.byKey(const ValueKey('link-detail-read'));
    await tester.tap(read);
    await tester.pumpAndSettle();
    expect(find.text(sampleEnglish.title), findsOneWidget);
    expect(h.services.articles.has(note.id), isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('link-detail-offline-badge')),
      findsNothing,
    );
    expect((await h.services.getById(note.id))?.rev, note.rev);
  });

  testWidgets(
    'unreadable or restricted page leaves note untouched and offers Open in browser',
    (tester) async {
      final h = await NexTestHarness.create(name: 'reader_error_');
      addTearDown(h.dispose);
      final note = (await h.services.captureLink(
        'https://paywall.example.com/story',
      ))!;
      Uri? openedBrowserUri;

      await tester.pumpWidget(
        wrapApp(
          home: Scaffold(
            body: NoteDetailSheet(
              services: h.services,
              preferences: h.preferences,
              noteId: note.id,
              articleFetcher: (_) async =>
                  const NexArticleFailed(NexArticleFailure.accessRestricted),
              articleBrowserOpener: (uri) async {
                openedBrowserUri = uri;
                return true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('link-detail-read')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('reader-error-browser')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('reader-error-browser')));
      await tester.pumpAndSettle();

      expect(openedBrowserUri.toString(), 'https://paywall.example.com/story');
      final after = await h.services.getById(note.id);
      expect(after, isNotNull);
      expect(after!.rev, note.rev);
      expect(after.updatedAt, note.updatedAt);
      expect(after.linkUrl, note.linkUrl);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'renders Persian RTL comfortably on a narrow phone at 1.8x text scale across Light, Dark and Night themes',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final theme in [
        nexSoftLightTheme(fontFamily: 'Vazirmatn'),
        nexSoftDarkTheme(fontFamily: 'Vazirmatn'),
        nexOledNightTheme(fontFamily: 'Vazirmatn'),
      ]) {
        await tester.pumpWidget(
          wrapApp(
            locale: const Locale('fa'),
            theme: theme,
            textScaler: const TextScaler.linear(1.8),
            home: ArticleReaderScreen(
              store: store,
              noteId: 'fa-narrow',
              url: samplePersian.url,
              fetchArticle: (_) async => const NexArticleLoaded(samplePersian),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(samplePersian.title), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('اهمیت فاصلهٔ سطرها در فارسی'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('اهمیت فاصلهٔ سطرها در فارسی'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Open reading style sheet at large scale on narrow Persian phone too.
        await tester.tap(find.byKey(const ValueKey('reader-style-action')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('reader-typeface-serif')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('reader-typeface-serif')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Close style sheet before next theme pass.
        Navigator.of(
          tester.element(find.byKey(const ValueKey('reader-typeface-serif'))),
        ).pop();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a failed write during refresh keeps the saved copy and reports failure',
    (tester) async {
      const id = 'offline';
      expect(await store.save(id, sampleEnglish), isNotNull);
      // A directory at the staging path prevents writing the replacement
      // while leaving the original file readable.
      Directory('${articlesDir.path}/saved_articles/$id.json.part')
          .createSync();
      await tester.pumpWidget(
        wrapApp(
          home: ArticleReaderScreen(
            store: store,
            noteId: id,
            url: sampleEnglish.url,
            fetchArticle: (_) async => NexArticleLoaded(samplePersian),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ArticleReaderScreen)),
      );
      await tester.tap(find.byKey(const ValueKey('reader-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.readerRefreshFromWeb));
      await tester.pumpAndSettle();
      expect(find.text(l10n.readerSaveFailed), findsOneWidget);
      expect(find.text(l10n.readerRefreshedBanner), findsNothing);
      expect(find.text(sampleEnglish.title), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reader-offline-badge')),
        findsOneWidget,
      );
      expect((await store.load(id))?.title, sampleEnglish.title);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('article titles and subheadings expose their heading levels', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        wrapApp(
          locale: const Locale('fa'),
          home: ArticleReaderScreen(
            store: store,
            noteId: 'headings',
            url: samplePersian.url,
            fetchArticle: (_) async => const NexArticleLoaded(samplePersian),
          ),
        ),
      );
      await tester.pumpAndSettle();
      int headingLevel(String text) =>
          tester.getSemantics(find.text(text)).getSemanticsData().headingLevel;
      expect(headingLevel(samplePersian.title), 1);
      expect(headingLevel(samplePersian.blocks.first.text), 2);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'reading style changes persist and failed refresh keeps saved offline copy intact',
    (tester) async {
      final h = await NexTestHarness.create(name: 'reader_prefs_');
      addTearDown(h.dispose);
      await store.save('note-saved', sampleEnglish);

      await tester.pumpWidget(
        wrapApp(
          home: ArticleReaderScreen(
            store: store,
            noteId: 'note-saved',
            url: sampleEnglish.url,
            preferences: h.preferences,
            fetchArticle: (_) async =>
                const NexArticleFailed(NexArticleFailure.network),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open style sheet and adjust size, typeface, and line spacing.
      await tester.tap(find.byKey(const ValueKey('reader-style-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reader-scale-up')));
      await tester.tap(find.byKey(const ValueKey('reader-typeface-serif')));
      await tester.tap(find.byKey(const ValueKey('reader-spacing-2')));
      await tester.pumpAndSettle();

      expect(h.preferences.readerTextScale, greaterThan(1.0));
      expect(h.preferences.readerSerif, isTrue);
      expect(h.preferences.readerLineSpacing, 2);

      Navigator.of(
        tester.element(find.byKey(const ValueKey('reader-typeface-serif'))),
      ).pop();
      await tester.pumpAndSettle();

      // Trigger Refresh from web when offline: saved copy stays intact!
      await tester.tap(find.byKey(const ValueKey('reader-menu')));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ArticleReaderScreen)),
      );
      await tester.tap(find.text(l10n.readerRefreshFromWeb));
      await tester.pumpAndSettle();

      expect(find.text(sampleEnglish.title), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reader-offline-badge')),
        findsOneWidget,
      );
      expect(store.has('note-saved'), isTrue);

      await tester.pumpWidget(const SizedBox());
    },
  );
}
