import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  test(
    'Unicode non-strong symbols and combining marks do not choose a side',
    () {
      for (final prefix in ['×', '÷', '、', '\u07EB', '\u0859', '\u0898']) {
        expect(nexDirectionOf(prefix), isNull, reason: prefix.runes.toString());
        expect(nexDirectionOf('$prefix سلام'), TextDirection.rtl);
        expect(nexDirectionOf('$prefix hello'), TextDirection.ltr);
      }
    },
  );

  test(
    'letters outside the old hand-maintained ranges choose their own side',
    () {
      for (final letter in ['\u{10400}', '\u{104B0}', '\u{16E40}']) {
        expect(nexDirectionOf('$letter سلام'), TextDirection.ltr);
      }
      expect(nexDirectionOf('\u{10F70} hello'), TextDirection.rtl);
    },
  );

  test('P2 skips nested directional isolates and tolerates unmatched PDI', () {
    expect(nexDirectionOf('\u2067سلام\u2069 hello'), TextDirection.ltr);
    expect(nexDirectionOf('\u2066hello\u2069 سلام'), TextDirection.rtl);
    expect(
      nexDirectionOf('\u2068a\u2067ب\u2069c\u2069 سلام'),
      TextDirection.rtl,
    );
    expect(nexDirectionOf('\u2069 hello'), TextDirection.ltr);
    expect(nexDirectionOf('\u2067سلام'), isNull);
    expect(nexDirectionOf('\u2067سلام\nhello'), TextDirection.ltr);
    expect(nexDirectionOf('\u2066hello\u2029سلام'), TextDirection.rtl);
  });

  test('flags leave paragraph alignment to the surrounding text', () {
    expect(nexDirectionOf('🇮🇷'), isNull);
    expect(nexDirectionOf('🇮🇷 سلام'), TextDirection.rtl);
    expect(nexDominantDirectionOf('🇮🇷🇮🇷🇮🇷 سلام'), TextDirection.rtl);
    expect(nexCaretDirectionOf('سلام\n🇮🇷', 9), TextDirection.rtl);
  });
}
