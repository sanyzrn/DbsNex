import 'package:nex_core/nex_core.dart';
import 'package:test/test.dart';

void main() {
  test('all prose formats offered by the menu enable the reading renderer', () {
    for (final format in NexInlineFormat.values) {
      final result = NexTextFormatting.toggleInline('hello', 0, 5, format);
      expect(nexLooksLikeMarkdown(result.text), isTrue, reason: format.name);
      expect(
        NexMarkdownText.preview(result.text),
        'hello',
        reason: format.name,
      );
    }
  });

  test('emphasis detection preserves escaped marks and literal operators', () {
    for (final text in [
      r'\*متن*',
      r'\_متن_',
      r'\~~متن~~',
      '2 * 3 * 4',
      'فایل_پیش_نویس',
      'два_три_четыре',
    ]) {
      expect(nexLooksLikeMarkdown(text), isFalse, reason: text);
      expect(NexMarkdownText.preview(text), text);
    }
    expect(NexMarkdownText.preview('یک *کلمه* و ~~واژه~~'), 'یک کلمه و واژه');
  });

  test('quote treats a selection end as exclusive in both drag directions', () {
    for (final range in [(0, 4), (4, 0)]) {
      final result = NexTextFormatting.toggleQuote(
        'one\ntwo',
        range.$1,
        range.$2,
      );
      expect(result.text, '> one\ntwo');
    }
    expect(NexTextFormatting.toggleQuote('one\ntwo', 4, 4).text, 'one\n> two');
  });

  test(
    'collapsed formatting inside a grapheme does not select that grapheme',
    () {
      for (final text in ['كِتاب', '👩🏽‍💻 code']) {
        for (final format in NexInlineFormat.values) {
          final result = NexTextFormatting.toggleInline(text, 1, 1, format);
          expect(result.text, text);
          expect(result.start, result.end);
        }
        expect(NexTextFormatting.clear(text, 1, 1).text, text);
        expect(
          NexTextFormatting.link(text, 1, 1, 'https://example.com').text,
          text,
        );
      }
    },
  );

  test('a capped preview never publishes half a grapheme', () {
    for (final tail in ['👩🏽‍💻', '🇮🇷', 'كِ', '\r\n']) {
      final source = '${'x' * 4095}$tail trailing';
      expect(NexMarkdownText.preview(source), 'x' * 4095);
      expect(
        NexMarkdownText.preview(NexCodeSnippet(code: source).markdown),
        'x' * 4095,
      );
    }
  });
}
