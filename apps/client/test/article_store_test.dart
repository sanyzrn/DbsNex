import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/article_store.dart';

void main() {
  late Directory tempDir;
  late NexArticleStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nex_article_store_test_');
    store = NexArticleStore(tempDir)..open();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('saves text-only article and survives simulated app restart', () async {
    const sample = NexArticleDocument(
      url: 'https://example.com/persian-essay',
      title: 'یادداشتی دربارهٔ سادگی',
      byline: 'نیما',
      siteName: 'مثال',
      language: 'fa',
      declaredRtl: true,
      blocks: [
        NexArticleBlock(kind: NexArticleBlockKind.heading2, text: 'آغاز'),
        NexArticleBlock(
          kind: NexArticleBlockKind.paragraph,
          text: 'این متن فقط شامل تیترها و بندهای خواندنی است.',
        ),
      ],
    );

    final saved = await store.save('note-123', sample);
    expect(saved, isNotNull);
    expect(saved!.isSavedOffline, isTrue);
    expect(store.has('note-123'), isTrue);

    // Inspect raw file on disk: strictly text-only JSON (no HTML/img/video).
    final file = File('${tempDir.path}/saved_articles/note-123.json');
    expect(await file.exists(), isTrue);
    final raw = await file.readAsString();
    expect(raw, contains('یادداشتی دربارهٔ سادگی'));
    expect(raw, isNot(contains('<html')));
    expect(raw, isNot(contains('<img')));
    expect(raw, isNot(contains('<video')));
    expect(raw, isNot(contains('<script')));

    // Simulate a cold app restart by re-initializing against the same folder.
    store = NexArticleStore(tempDir)..open();
    expect(store.has('note-123'), isTrue);

    final loaded = await store.load('note-123');
    expect(loaded, isNotNull);
    expect(loaded!.title, sample.title);
    expect(loaded.byline, sample.byline);
    expect(loaded.blocks.length, 2);
    expect(loaded.blocks[0].kind, NexArticleBlockKind.heading2);
    expect(loaded.blocks[1].text, sample.blocks[1].text);
    expect(loaded.isSavedOffline, isTrue);
  });

  test('removes offline copy cleanly', () async {
    const sample = NexArticleDocument(
      url: 'https://example.com/a',
      title: 'Title',
      blocks: [
        NexArticleBlock(
          kind: NexArticleBlockKind.paragraph,
          text: 'Readable paragraph content for offline verification.',
        ),
      ],
    );
    await store.save('note-remove', sample);
    expect(store.has('note-remove'), isTrue);

    await store.remove('note-remove');
    expect(store.has('note-remove'), isFalse);
    expect(await store.load('note-remove'), isNull);
    expect(
      await File('${tempDir.path}/saved_articles/note-remove.json').exists(),
      isFalse,
    );
  });

  test('rejects unsafe path-traversal note ids', () async {
    const sample = NexArticleDocument(
      url: 'https://example.com/a',
      title: 'Title',
      blocks: [
        NexArticleBlock(kind: NexArticleBlockKind.paragraph, text: 'Body'),
      ],
    );
    expect(await store.save('../escape', sample), isNull);
    expect(await store.load('../escape'), isNull);
  });
}
