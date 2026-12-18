import 'package:flutter/material.dart';

import 'nex_appearance.dart';
import 'nex_contrast.dart';
import 'nex_note_wash.dart';

/// The Kip reference's role-based colors, scoped to the optional Home style.
@immutable
class NexFlatHomePalette extends ThemeExtension<NexFlatHomePalette> {
  const NexFlatHomePalette._(
    this._mode,
    this.background,
    this.surface,
    this.surfaceRaised,
    this.surfaceHighest,
    this.text,
    this.secondaryText,
    this.quietText,
    this.accent,
    this.onAccent,
    this.accentSoft,
    this.accentInk,
    this.focus,
  );

  static const light = NexFlatHomePalette._(
    0,
    Color(0xFFFFFFFF),
    Color(0xFFF5F6FA),
    Color(0xFFECEEF5),
    Color(0xFFE2E5F0),
    Color(0xFF1E1F2A),
    Color(0xFF4B4E60),
    Color(0xFF616578),
    Color(0xFF222133),
    Color(0xFFFFFFFF),
    Color(0xFFEDE9FA),
    Color(0xFF3E3266),
    Color(0xFF4B3D82),
  );
  static const dark = NexFlatHomePalette._(
    1,
    Color(0xFF17181E),
    Color(0xFF21232C),
    Color(0xFF2A2D38),
    Color(0xFF343846),
    Color(0xFFF0F1F6),
    Color(0xFFC2C5D3),
    Color(0xFF999EB2),
    Color(0xFFCEC4F2),
    Color(0xFF1B1829),
    Color(0xFF2A263C),
    Color(0xFFD8D0F7),
    Color(0xFFCEC4F2),
  );
  static const night = NexFlatHomePalette._(
    2,
    Color(0xFF08090B),
    Color(0xFF121318),
    Color(0xFF1A1C22),
    Color(0xFF23262E),
    Color(0xFFD8D5CE),
    Color(0xFFABA79F),
    Color(0xFF89867F),
    Color(0xFFC7B293),
    Color(0xFF120F0A),
    Color(0xFF211D16),
    Color(0xFFDECBAE),
    Color(0xFFDECBAE),
  );

  final int _mode;
  final Color background, surface, surfaceRaised, surfaceHighest;
  final Color text, secondaryText, quietText;
  final Color accent, onAccent, accentSoft, accentInk, focus;

  @override
  NexFlatHomePalette copyWith() => this;

  @override
  NexFlatHomePalette lerp(covariant NexFlatHomePalette? other, double t) =>
      t < 0.5 ? this : other ?? this;

  // Scrolling can rebuild Home even though neither its mode nor its base
  // theme changed. Reuse the derived theme in that case.
  static final _themes = Expando<Map<NexFlatHomePalette, ThemeData>>();

  ThemeData applyTo(ThemeData base) =>
      (_themes[base] ??= {}).putIfAbsent(this, () => _apply(base));

  ThemeData _apply(ThemeData base) {
    final visual = base.extension<NexVisualStyle>();
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: accent,
        onPrimary: onAccent,
        primaryContainer: accentSoft,
        onPrimaryContainer: accentInk,
        surfaceTint: accent,
        surface: background,
        onSurface: text,
        onSurfaceVariant: secondaryText,
        surfaceContainerLowest: surface,
        surfaceContainerLow: surface,
        surfaceContainer: surfaceRaised,
        surfaceContainerHigh: surfaceRaised,
        surfaceContainerHighest: surfaceHighest,
        secondary: secondaryText,
        onSecondary: background,
        secondaryContainer: accentSoft,
        onSecondaryContainer: accentInk,
        inverseSurface: text,
        onInverseSurface: background,
        inversePrimary: onAccent,
        outline: quietText,
        outlineVariant: surfaceHighest,
      ),
      scaffoldBackgroundColor: background,
      canvasColor: background,
      focusColor: focus.withValues(alpha: 0.16),
      textTheme: base.textTheme.apply(bodyColor: text, displayColor: text),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        foregroundColor: text,
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: accent,
        foregroundColor: onAccent,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
      ),
      textSelectionTheme: base.textSelectionTheme.copyWith(
        cursorColor: accent,
        selectionColor: accent.withValues(alpha: 0.24),
        selectionHandleColor: accent,
      ),
      extensions: [
        for (final extension in base.extensions.values)
          if (extension is! NexVisualStyle && extension is! NexFlatHomePalette)
            extension,
        if (visual != null)
          visual.copyWith(
            liquidGlass: false,
            minimal: true,
            baseColor: background,
            glassOpaque: surface,
          ),
        this,
      ],
    );
  }
}

/// One opaque, borderless surface per note kind; no gradient or accent wash.
class NexFlatHomeCard {
  const NexFlatHomeCard._(this.wash, this.ink);

  static const radius = 32.0;
  static const _colors = <String, (int, int, int, int, int, int)>{
    // Light fill/ink, Dark fill/ink, Night fill/ink.
    'text': (
      0xFFF4F5F9,
      0xFF3C4052,
      0xFF22252F,
      0xFFD4D7E3,
      0xFF131419,
      0xFFC6C3BC,
    ),
    'checklist': (
      0xFFECF5F0,
      0xFF224F36,
      0xFF1E2A25,
      0xFFA3DFBD,
      0xFF111915,
      0xFF99C2AA,
    ),
    'link': (
      0xFFEBF3FC,
      0xFF214A70,
      0xFF1E2735,
      0xFFA6CCF2,
      0xFF11161E,
      0xFF9BB8D4,
    ),
    'voice': (
      0xFFFAF1EA,
      0xFF6D3E1C,
      0xFF2D2420,
      0xFFF0C3A0,
      0xFF1A1512,
      0xFFD6B08E,
    ),
    'photo': (
      0xFFF1ECFA,
      0xFF4A3770,
      0xFF272235,
      0xFFD2C0F2,
      0xFF17141F,
      0xFFBEB0D8,
    ),
    'file': (
      0xFFF6F3E8,
      0xFF5A4818,
      0xFF2B281F,
      0xFFE8D29B,
      0xFF191711,
      0xFFD1BE8F,
    ),
    // The reference has no video card; retain a separate muted rose for Nex.
    'video': (
      0xFFF8EAF0,
      0xFF784D65,
      0xFF382832,
      0xFFE2B8D0,
      0xFF1B141A,
      0xFFD3AFC5,
    ),
  };

  final NexNoteWash wash;
  final Color ink;

  static NexFlatHomeCard resolve(
    String wireName,
    Brightness brightness, {
    NexFlatHomePalette? palette,
    bool picked = false,
  }) {
    final active =
        palette ??
        (brightness == Brightness.dark
            ? NexFlatHomePalette.dark
            : NexFlatHomePalette.light);
    final (lightFill, lightInk, darkFill, darkInk, nightFill, nightInk) =
        _colors[wireName] ?? _colors['file']!;
    final (idle, tint) = switch (active._mode) {
      1 => (Color(darkFill), Color(darkInk)),
      2 => (Color(nightFill), Color(nightInk)),
      _ => (Color(lightFill), Color(lightInk)),
    };
    // A selected card remains a solid fill. The separate check mark is kept.
    final fill = picked ? Color.lerp(idle, tint, 0.08)! : idle;
    final muted = nexReadableOn(active.quietText, fill);
    return NexFlatHomeCard._((
      tint: tint,
      from: fill,
      to: fill,
      muted: muted,
      outline: muted,
    ), tint);
  }

  /// Applied inside a card only; semantic colors (errors etc.) are unchanged.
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
