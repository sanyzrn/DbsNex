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
}
