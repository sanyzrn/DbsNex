import 'package:nex_core/nex_core.dart';
import 'package:test/test.dart';

void main() {
  test('cover colors are opaque, arbitrary and may be the same', () {
    final cover = NoteCardCover(background: '#aabbcc', foreground: '#aabbcc');
    expect(cover.background, '#AABBCC');
    expect(cover.foreground, '#AABBCC');
    expect(cover.text, isEmpty);
    expect(NoteCardCover.decode(cover.encode()), cover);
    expect(
      () => NoteCardCover(background: '#99AABBCC', foreground: '#AABBCC'),
      throwsArgumentError,
    );
    expect(NoteCardCover.decode('invalid'), isNull);
    expect(NoteCardCover.decode(null), isNull);
    expect(NoteCardCover.decode('{"background":"#FFFFFF"}'), isNull);
  });

  test('24 graphemes, not UTF-16 code units', () {
    final family = '👨‍👩‍👧‍👦';
    final full = family * NoteCardCover.maxCharacters;
    expect(
      NoteCardCover(
        background: '#FFFFFF',
        foreground: '#000000',
        text: full,
      ).text,
      full,
    );
    expect(
      () => NoteCardCover(
        background: '#FFFFFF',
        foreground: '#000000',
        text: '$full$family',
      ),
      throwsArgumentError,
    );
  });
}
