import 'dart:convert';

import 'package:characters/characters.dart';

/// Local presentation metadata. Not the note's title, content or privacy
/// boundary; other views and portable note exports ignore it.
class NoteCardCover {
  factory NoteCardCover({
    required String background,
    required String foreground,
    String text = '',
  }) {
    if (background.length != 7 ||
        foreground.length != 7 ||
        !_rgb.hasMatch(background) ||
        !_rgb.hasMatch(foreground)) {
      throw ArgumentError('Card cover colors must be opaque RGB hex values');
    }
    if (text.characters.length > maxCharacters) {
      throw ArgumentError('Card cover text exceeds its character limit');
    }
    return NoteCardCover._(
      background.toUpperCase(),
      foreground.toUpperCase(),
      text,
    );
  }

  const NoteCardCover._(this.background, this.foreground, this.text);

  static const maxCharacters = 24;
  static final _rgb = RegExp(r'^#[a-fA-F0-9]{6}$');

  final String background;
  final String foreground;
  final String text;

  String encode() => jsonEncode({
    'background': background,
    'foreground': foreground,
    'text': text,
  });

  /// Old rows, absent values and malformed metadata render ordinary cards.
  static NoteCardCover? decode(Object? value) {
    if (value is! String) return null;
    try {
      final json = jsonDecode(value);
      if (json is! Map ||
          json['background'] is! String ||
          json['foreground'] is! String ||
          json['text'] is! String) {
        return null;
      }
      return NoteCardCover(
        background: json['background'] as String,
        foreground: json['foreground'] as String,
        text: json['text'] as String,
      );
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is NoteCardCover &&
      background == other.background &&
      foreground == other.foreground &&
      text == other.text;

  @override
  int get hashCode => Object.hash(background, foreground, text);
}
