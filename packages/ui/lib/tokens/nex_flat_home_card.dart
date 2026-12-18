import 'package:flutter/material.dart';

import 'nex_note_wash.dart';

/// The optional Home-only style. Each kind has a solid, opaque surface in
/// both modes; it isn't drawn by overlaying the app accent on the page.
class NexFlatHomeCard {
  const NexFlatHomeCard._(this.wash, this.ink);

  static const radius = 32.0;
  static const _colors = <String, (int, int, int, int)>{
    // Light fill, dark fill, light kind ink, dark kind ink.
    'text': (0xFFF1F1F7, 0xFF272936, 0xFF55596C, 0xFFB4B7D1),
    'checklist': (0xFFE7F2EB, 0xFF20342C, 0xFF365D49, 0xFFA8D4BB),
    'voice': (0xFFF8EEE5, 0xFF392D28, 0xFF795639, 0xFFE0BBA1),
    'link': (0xFFE7F0FA, 0xFF223346, 0xFF365F86, 0xFFA6C9ED),
    'photo': (0xFFF0EAF9, 0xFF30283E, 0xFF64507D, 0xFFD1BCE9),
    'video': (0xFFF8EAF0, 0xFF382832, 0xFF784D65, 0xFFE2B8D0),
    'file': (0xFFEAF0F2, 0xFF263236, 0xFF4A616A, 0xFFAECCD6),
  };

  final NexNoteWash wash;
  final Color ink;

  static NexFlatHomeCard resolve(
    String wireName,
    Brightness brightness, {
    bool picked = false,
  }) {
    final (lightFill, darkFill, lightKind, darkKind) =
        _colors[wireName] ?? _colors['file']!;
    final dark = brightness == Brightness.dark;
    final tint = Color(dark ? darkKind : lightKind);
    final idle = Color(dark ? darkFill : lightFill);
    // Keep the fill flat even in selection; the check mark is still present.
    final fill = picked ? Color.lerp(idle, tint, 0.12)! : idle;
    final ink = Color(dark ? 0xFFE0E2EB : 0xFF323541);
    final muted = Color(dark ? 0xFFB7BDCB : 0xFF52596A);
    return NexFlatHomeCard._((
      tint: tint,
      from: fill,
      to: fill,
      muted: muted,
      outline: muted,
    ), ink);
  }

  /// Applied inside a card only: no route, dialog or control outside it gets
  /// these ink roles. Keep semantic colors such as errors and selection.
  ThemeData inkTheme(ThemeData theme) => theme.copyWith(
    colorScheme: theme.colorScheme.copyWith(
      onSurface: ink,
      onSurfaceVariant: wash.muted,
      outline: wash.outline,
    ),
    textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
    iconTheme: theme.iconTheme.copyWith(color: wash.muted),
  );
}
