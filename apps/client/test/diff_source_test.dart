import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/documents/text_import.dart';
import 'package:nex_client/widgets/code_language_button.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  const source =
      '--- a/foo\r\n+++ b/foo\r\n@@ -1 +1 @@\r\n-before  \r\n+بعد\r\n\r\n';
  test(
    'shared files, capture, and import agree on Diff and retain whitespace',
    () {
      for (final mime in [
        'text/x-patch',
        'application/x-diff; charset=UTF-8',
        'text/diff',
        'application/patch',
      ]) {
        expect(NexFileKinds.of(mimeType: mime), NexFileKind.code);
        expect(NexCodeLanguage.fromMime(mime), NexCodeLanguage.diff);
        final block = NexTextImport.extractSync(
          utf8.encode(source),
          'file',
          mimeType: mime,
        )!;
        expect(NexCodeSnippet.parse(block)!.code, source);
      }
      expect(nexSuggestCodeLanguage(source), NexCodeLanguage.diff);
      expect(
        nexSuggestCodeLanguage('diff --git a/a b/a'),
        NexCodeLanguage.diff,
      );
      expect(nexSuggestCodeLanguage('---\nname: test'), NexCodeLanguage.yaml);
      expect(NexCodeLanguage.fromId('PATCH'), NexCodeLanguage.diff);
    },
  );
  test('diff highlights keep the complete text in both themes', () {
    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      final spans = nexHighlightCode(
        source,
        NexCodeLanguage.diff,
        style: const TextStyle(),
        scheme: theme.colorScheme,
      );
      expect(spans.map((s) => s.text).join(), source);
      expect(spans[2].style!.fontWeight, FontWeight.bold);
      expect(spans[3].style!.color, isNot(spans[4].style!.color));
    }
  });
}
