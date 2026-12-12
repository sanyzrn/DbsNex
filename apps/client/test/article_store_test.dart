import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/article_document.dart';
import 'package:nex_client/platform/article_store.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nex_article_store_test_');
    NexArticleStore.instance.debugUse(tempDir);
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

    final saved = await NexArticleStore.instance.save('note-123', sample);
    expect(saved, isNotNull);
    expect(saved!.isSavedOffline, isTrue);
    expect(NexArticleStore.instance.has('note-123'), isTrue);

    // Inspect raw file on disk: strictly text-only JSON (no HTML/img/video).
    final file = File('${tempDir.path}/note-123.json');
    expect(await file.exists(), isTrue);
    final raw = await file.readAsString();
    expect(raw, contains('یادداشتی دربارهٔ سادگی'));
    expect(raw, isNot(contains('<html')));
    expect(raw, isNot(contains('<img')));
    expect(raw, isNot(contains('<video')));
    expect(raw, isNot(contains('<script')));

    // Simulate a cold app restart by re-initializing against the same folder.
    NexArticleStore.instance.debugUse(tempDir);
    expect(NexArticleStore.instance.has('note-123'), isTrue);

    final loaded = await NexArticleStore.instance.load('note-123');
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
    await NexArticleStore.instance.save('note-remove', sample);
    expect(NexArticleStore.instance.has('note-remove'), isTrue);

    await NexArticleStore.instance.remove('note-remove');
    expect(NexArticleStore.instance.has('note-remove'), isFalse);
    expect(await NexArticleStore.instance.load('note-remove'), isNull);
    expect(await File('${tempDir.path}/note-remove.json').exists(), isFalse);
  });

  test('rejects unsafe path-traversal note ids', () async {
    const sample = NexArticleDocument(
      url: 'https://example.com/a',
      title: 'Title',
      blocks: [
        NexArticleBlock(kind: NexArticleBlockKind.paragraph, text: 'Body'),
      ],
    );
    expect(await NexArticleStore.instance.save('../escape', sample), isNull);
    expect(await NexArticleStore.instance.load('../escape'), isNull);
  });
}
