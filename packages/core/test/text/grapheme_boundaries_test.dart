import 'package:nex_core/nex_core.dart';
import 'package:test/test.dart';

void main() {
  group('nexSnapGrapheme', () {
    test('leaves a grapheme boundary alone', () {
      expect(nexSnapGrapheme('كِتاب', 0, upstream: false), 0);
      expect(nexSnapGrapheme('كِتاب', 2, upstream: false), 2);
      expect(nexSnapGrapheme('كِتاب', 5, upstream: true), 5);
    });

    test('snaps inside a Persian letter + harakah to the chosen end', () {
      expect(nexSnapGrapheme('كِتاب', 1, upstream: false), 2);
      expect(nexSnapGrapheme('كِتاب', 1, upstream: true), 0);
    });

    test('treats a ZWJ family emoji as one cluster', () {
      const text = '👨‍👩‍👧‍👦سلام';
      expect(nexSnapGrapheme(text, 5, upstream: false), 11);
      expect(nexSnapGrapheme(text, 5, upstream: true), 0);
    });

    test('treats a regional-indicator flag as one cluster', () {
      const text = '🇮🇷سلام';
      expect(nexSnapGrapheme(text, 1, upstream: false), 4);
      expect(nexSnapGrapheme(text, 1, upstream: true), 0);
    });

    test('clamps offsets outside the string', () {
      expect(nexSnapGrapheme('abc', -1, upstream: false), 0);
      expect(nexSnapGrapheme('abc', 99, upstream: true), 3);
    });
  });

  group('nexPreviousGraphemeStart / nexNextGraphemeEnd', () {
    test('returns the cluster before a boundary caret', () {
      expect(nexPreviousGraphemeStart('كِتاب', 2), 0);
      expect(nexNextGraphemeEnd('كِتاب', 2), 3);
    });

    test('returns the whole cluster for a caret inside it', () {
      expect(nexPreviousGraphemeStart('كِتاب', 1), 0);
      expect(nexNextGraphemeEnd('كِتاب', 1), 2);
    });

    test('keeps a surrogate pair intact', () {
      const text = '😀سلام';
      expect(nexPreviousGraphemeStart(text, 2), 0);
      expect(nexNextGraphemeEnd(text, 0), 2);
    });
  });

  test('nexIsGraphemeBoundary agrees with the snap helpers', () {
    expect(nexIsGraphemeBoundary('كِتاب', 1), isFalse);
    expect(nexIsGraphemeBoundary('كِتاب', 2), isTrue);
    expect(nexIsGraphemeBoundary('🇮🇷سلام', 1), isFalse);
    expect(nexIsGraphemeBoundary('🇮🇷سلام', 4), isTrue);
  });

  group('nexLineBreaks', () {
    test('matches every Unicode mandatory line break once', () {
      expect(nexLineBreaks.allMatches('a\u000Bb'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\u000Cb'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\u0085b'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\u2028b'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\u2029b'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\r\nb'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 3),
      ]);
      expect(nexLineBreaks.allMatches('a\rb'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
      expect(nexLineBreaks.allMatches('a\nb'), [
        predicate<RegExpMatch>((m) => m.start == 1 && m.end == 2),
      ]);
    });

    test('matches a CRLF pair as one sequence, not two breaks', () {
      final breaks = nexLineBreaks.allMatches('a\r\n\r\nb').toList();
      expect(breaks, hasLength(2));
      expect(breaks[0].start, 1);
      expect(breaks[0].end, 3);
      expect(breaks[1].start, 3);
      expect(breaks[1].end, 5);
    });

    test('leaves characters that merely look like a break alone', () {
      // Zero-width space, bidi marks and a non-breaking space are not line
      // breaks; treating them as paragraph separators would delete real
      // characters out of a note.
      const notBreaks = 'a\u200Bb\u200E c\u200Fd\u00A0e\u2027f\uFEFFg';
      expect(nexLineBreaks.hasMatch(notBreaks), isFalse);
    });

    test('is the pattern the editor and the importer share', () {
      // The contract the pattern exists for: any of these, pasted or
      // imported, becomes exactly one paragraph separator.
      for (final text in [
        'a\r\nb',
        'a\rb',
        'a\nb',
        'a\u000Bb',
        'a\u000Cb',
        'a\u0085b',
        'a\u2028b',
        'a\u2029b',
      ]) {
        expect(text.replaceAll(nexLineBreaks, '\n'), 'a\nb', reason: text);
      }
    });
  });
}
