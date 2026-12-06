import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/editor_drafts.dart';

void main() {
  late Directory root;
  setUp(
    () => root = Directory.systemTemp.createTempSync('nex-draft-reliability-'),
  );
  tearDown(() => root.deleteSync(recursive: true));

  test('failed flush keeps the newest draft available for retry', () {
    final path = '${root.path}/blocked';
    File(path).writeAsStringSync('not a directory');
    final drafts = EditorDrafts(path);
    drafts.writeSoon('note', {'text': 'unsaved فارسی 👩🏽‍💻'});
    drafts.flushPending();
    expect(drafts.read('note'), {'text': 'unsaved فارسی 👩🏽‍💻'});
    File(path).deleteSync();
    drafts.flushPending();
    expect(EditorDrafts(path).read('note'), {'text': 'unsaved فارسی 👩🏽‍💻'});
  });

  test('an immediate write supersedes an older debounced value', () {
    final drafts = EditorDrafts(root.path);
    drafts.writeSoon('note', {'text': 'old'});
    drafts.write('note', {'text': 'new'});
    expect(drafts.read('note'), {'text': 'new'});
    drafts.flushPending();
    expect(EditorDrafts(root.path).read('note'), {'text': 'new'});
  });

  test('discard cancels a failed pending draft', () {
    final path = '${root.path}/blocked';
    File(path).writeAsStringSync('not a directory');
    final drafts = EditorDrafts(path);
    drafts.writeSoon('note', {'text': 'unsaved'});
    drafts.flushPending();
    drafts.clear('note');
    File(path).deleteSync();
    drafts.flushPending();
    expect(drafts.read('note'), isNull);
  });

  test('clear removes abandoned photo staging files by generation', () {
    final drafts = EditorDrafts(root.path);
    drafts.write('note', {'text': 'saved'});
    // A crash between the async bytes write and the atomic rename leaves a
    // generation-numbered staging file behind that nothing else ever removed.
    // The real file name is a SHA-256 of the key; find it by what clear wrote.
    final real = root.listSync().whereType<File>().singleWhere(
      (f) => f.path.endsWith('.json'),
    );
    for (final generation in [3, 7]) {
      File('${real.path}.image.$generation.tmp').writeAsBytesSync([1, 2, 3]);
    }
    File('${real.path}.image.tmp').writeAsBytesSync([4]);

    drafts.clear('note');

    expect(File('${real.path}.image.3.tmp').existsSync(), isFalse);
    expect(File('${real.path}.image.7.tmp').existsSync(), isFalse);
    expect(
      File('${real.path}.image.tmp').existsSync(),
      isFalse,
      reason: 'the old spelling is still swept',
    );
    expect(real.existsSync(), isFalse, reason: 'the draft itself is cleared');
  });
}
