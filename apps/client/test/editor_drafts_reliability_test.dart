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
}
