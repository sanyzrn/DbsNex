import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/feed_reader.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/vault_store.dart';
import 'package:nex_client/screens/article_reader_screen.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets(
    'Library to Following, related notes, single save, saved reader and removal',
    (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setOnlineLinkPreviews(false);
      tester.view.physicalSize = const Size(480, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);

      const sourceUrl = 'https://design.example/feed.xml';
      const articleUrl = 'https://design.example/story?b=2&a=1';
      const existingUrl = 'https://design.example/other';
      const article = NexFeedItem(
        url: articleUrl,
        title: 'Typography for accessible forms',
        excerpt: 'Designing labels and contrast for accessible forms.',
      );
      const existing = NexFeedItem(
        url: existingUrl,
        title: 'Already saved',
        excerpt: 'Unrelated mountain weather',
      );
      const unrelated = NexFeedItem(
        url: 'https://design.example/tides',
        title: 'Mountain tide report',
      );
      var requests = 0;
      NexServices.debugFeedFetcher = (url) async {
        expect(url, sourceUrl);
        if (++requests > 1) return null;
        return (
          title: 'Design Journal',
          items: const [article, existing, unrelated],
        );
      };
      addTearDown(() => NexServices.debugFeedFetcher = null);

      final related = (await h.services.captureText(
        'Accessible forms typography checklist',
      ))!;
      final trash = (await h.services.captureText(
        'Trashed typography accessible forms',
      ))!;
      await h.services.deleteNote(trash.id);
      FlutterSecureStorage.setMockInitialValues({});
      await VaultStore().save(
        VaultEntry(
          id: 'private-fixture',
          kind: VaultKind.message,
          fields: {'title': 'Private typography accessible forms'},
          updatedAt: DateTime.utc(2026),
        ),
      );
      final existingNote = (await h.services.captureLink(existingUrl))!;
      await h.services.setTitle(existingNote.id, 'My original title');
      await h.services.refreshTimeline();

      Future<void> waitFor(Finder target) async {
        for (var i = 0; target.evaluate().isEmpty && i < 60; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(target, findsOneWidget);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-following')));
      await waitFor(find.text('Follow a feed'));
      expect(requests, 0);

      await tester.tap(find.text('Follow a feed'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('following-feed-url')),
        sourceUrl,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(NexAlertDialog),
          matching: find.widgetWithText(FilledButton, 'Follow a feed'),
        ),
      );
      await waitFor(find.text(article.title));
      expect(requests, 1);
      expect(
        (await h.services.timeline(limit: 10))
            .where((n) => n.type == NoteType.link),
        hasLength(1),
      );
      final source = h.services.following.sources.single;

      await tester.tap(find.byKey(ValueKey('following-menu-${source.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Refresh feed'));
      await waitFor(
        find.text('Could not refresh. Showing the last articles received.'),
      );
      expect(find.text(article.title), findsOneWidget);
      expect(requests, 2);

      await tester.tap(find.text(article.title));
      await waitFor(find.byKey(ValueKey('related-note-${related.id}')));
      expect(find.byKey(ValueKey('related-note-${trash.id}')), findsNothing);
      expect(find.text('Private typography accessible forms'), findsNothing);
      await tester.tap(find.byKey(ValueKey('related-note-${related.id}')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
        related.id,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text(unrelated.title));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('related-archive')), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // The already-saved row opens the actual note and leaves its title alone.
      await tester.tap(find.text(existing.title));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
        existingNote.id,
      );
      expect(
        (await h.services.getById(existingNote.id))?.title,
        'My original title',
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      final row = find.byKey(ValueKey((source.id, articleUrl)));
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Save article')),
      );
      await tester.pumpAndSettle();
      final saved = (await h.services.timeline(limit: 10))
          .singleWhere((n) => n.linkUrl == articleUrl);
      expect(saved.title, article.title);
      expect(saved.linkExcerpt, article.excerpt);
      expect(h.services.articles.has(saved.id), isFalse);
      expect(
        find.descendant(of: row, matching: find.byTooltip('Open saved note')),
        findsOneWidget,
      );

      // A saved copy opens in the same reader without contacting the article.
      expect(
        await h.services.articles.save(
          saved.id,
          const NexArticleDocument(
            url: articleUrl,
            title: 'Typography for accessible forms',
            blocks: [
              NexArticleBlock(
                kind: NexArticleBlockKind.paragraph,
                text: 'Accessible forms typography.',
              ),
            ],
          ),
        ),
        isNotNull,
      );
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Open saved note')),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
        saved.id,
      );
      await tester.tap(find.byKey(const ValueKey('link-detail-read')));
      await tester.pumpAndSettle();
      expect(find.byType(ArticleReaderScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(ValueKey('related-note-${related.id}')),
        150,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('reader-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.byKey(const ValueKey('related-archive')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('following-menu-${source.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove feed'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Remove feed'));
      await waitFor(find.text('Follow a feed'));
      expect(await h.services.getById(saved.id), isNotNull);
      expect(await h.services.getById(existingNote.id), isNotNull);
      expect(requests, 2);
    },
  );
  testWidgets(
    'Following keeps Persian headlines and actions readable on a narrow screen',
    (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      await h.preferences.setLocale('fa');
      tester.view.physicalSize = const Size(340, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const headline = 'راهنمای تایپوگرافی فارسی برای فرم‌های دسترس‌پذیر';
      NexServices.debugFeedFetcher = (_) async => (
        title: 'مجلهٔ طراحی',
        items: const [
          NexFeedItem(url: 'https://example.org/fa', title: headline),
        ],
      );
      addTearDown(() => NexServices.debugFeedFetcher = null);
      final seeded = await tester.runAsync(
        () => h.services.following.add('https://example.org/feed'),
      );
      expect(seeded?.items.single.title, headline);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      final following = find.byKey(const ValueKey('library-following'));
      await tester.ensureVisible(following);
      await tester.tap(following);
      await tester.pumpAndSettle();
      final story = find.text(headline);
      expect(story, findsOneWidget);
      expect(tester.widget<Text>(story).textDirection, TextDirection.rtl);
      final save = find.byTooltip('ذخیرهٔ مقاله');
      expect(save, findsOneWidget);
      expect(tester.getCenter(save).dx, lessThan(tester.getCenter(story).dx));
      expect(tester.takeException(), isNull);
    },
  );
}
