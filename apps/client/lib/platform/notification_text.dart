import 'dart:io';
import 'dart:ui' show TextDirection;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nex_ui/nex_ui.dart' show nexDominantDirectionOf;

final _spaces = RegExp(r'\s+');
final _breaks = RegExp(r'[\r\n\u2028\u2029]+');

/// The shade has just one preview line. Keep separate lines for BigText.
String? nexNotificationText(String? text) => Platform.isAndroid && text != null
    ? nexAndroidNotificationText(text, compact: true)
    : text;

/// Give Android plain text. The plugin uses Html.FROM_HTML_MODE_LEGACY for
/// HTML fields, which adds two newlines after every alignment div, including
/// the title. Direction marks keep punctuation and numbers with their line
/// without adding any height or interpreting the user's markup.
String nexAndroidNotificationText(String text, {bool compact = false}) {
  final clean = nexNotificationBody(text);
  if (clean == null) return '';
  final lines = compact ? [clean.replaceAll('\n', ' ')] : clean.split('\n');
  return lines
      .map(
        (line) => switch (nexDominantDirectionOf(line)) {
          TextDirection.rtl => '\u200f$line',
          TextDirection.ltr => '\u200e$line',
          null => line,
        },
      )
      .join('\n');
}

DefaultStyleInformation nexNotificationStyle(String? body) {
  final expanded = nexAndroidNotificationText(body ?? '');
  return expanded.isEmpty
      ? const DefaultStyleInformation(false, false)
      : BigTextStyleInformation(expanded);
}

({String title, String? body}) nexNotificationWords(
  String title,
  String? body,
) {
  final cleanTitle = title.trim().replaceAll(_spaces, ' ');
  final text = nexNotificationBody(body);
  return (
    title: cleanTitle,
    body: text?.replaceAll('\n', ' ') == cleanTitle ? null : text,
  );
}

/// Preserve meaningful line breaks in lists and recaps without spending a
/// row on empty paragraphs, indentation or pasted whitespace.
String? nexNotificationBody(String? text) {
  if (text == null) return null;
  final lines = text
      .split(_breaks)
      .map((line) => line.trim().replaceAll(_spaces, ' '))
      .where((line) => line.isNotEmpty)
      .join('\n');
  return lines.isEmpty ? null : lines;
}
