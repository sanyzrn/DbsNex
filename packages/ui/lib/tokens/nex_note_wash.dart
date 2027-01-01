import 'package:flutter/material.dart';

import 'nex_contrast.dart';
import 'nex_tokens.dart';

/// Card appearance preferences; null values preserve the shipped defaults.
@immutable
class NexCardAppearance {
  const NexCardAppearance({
    this.border = true,
    this.gradient = true,
    this.tintPercent,
    this.cornerRadius,
  });

  static const maxTintPercent = 100;
  static const maxCornerRadius = 40;
  final bool border;
  final bool gradient;
  final int? tintPercent;
  final int? cornerRadius;

  bool get isDefault =>
      border && gradient && tintPercent == null && cornerRadius == null;

  double radiusFor(double fallback) =>
      cornerRadius?.clamp(0, maxCornerRadius).toDouble() ?? fallback;

  double strengthFor(Brightness brightness) =>
      (tintPercent?.clamp(0, maxTintPercent) ??
          (brightness == Brightness.dark ? 9 : 7)) /
      100;

  static NexCardAppearance of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NexCardAppearanceScope>()
          ?.appearance ??
      const NexCardAppearance();

  @override
  bool operator ==(Object other) =>
      other is NexCardAppearance &&
      other.border == border &&
      other.gradient == gradient &&
      other.tintPercent == tintPercent &&
      other.cornerRadius == cornerRadius;

  @override
  int get hashCode => Object.hash(border, gradient, tintPercent, cornerRadius);
}

class NexCardAppearanceScope extends InheritedWidget {
  const NexCardAppearanceScope({
    super.key,
    required this.appearance,
    required super.child,
  });

  final NexCardAppearance appearance;

  @override
  bool updateShouldNotify(NexCardAppearanceScope oldWidget) =>
      appearance != oldWidget.appearance;
}

/// The passive highlight shared by the last-viewed card and Control Center.
const nexLastViewedOutlineAlpha = 0.35;

BorderSide nexLastViewedEdge(
  ColorScheme scheme, {
  double alpha = nexLastViewedOutlineAlpha,
}) => BorderSide(color: scheme.primary.withValues(alpha: alpha));

/// Respect selection and accessible outlines even when decorative borders are
/// disabled. A transparent ordinary edge reserves the same space as before.
BorderSide nexNoteCardEdge(
  ColorScheme scheme,
  Color tint,
  NexCardAppearance appearance, {
  required bool picked,
  required bool highContrast,
  Color? ground,
}) => picked
    ? BorderSide(
        color: appearance.tintPercent == null || ground == null
            ? scheme.primary
            : nexReadableOn(scheme.primary, ground, ratio: 3),
        width: 2,
      )
    : highContrast
    ? BorderSide(
        color: appearance.tintPercent == null || ground == null
            ? scheme.outline
            : nexReadableOn(scheme.outline, ground, ratio: 3),
        width: 1.5,
      )
    : BorderSide(
        color: appearance.border
            ? tint.withValues(
                alpha: scheme.brightness == Brightness.dark ? .16 : .10,
              )
            : Colors.transparent,
      );

/// The soft wash of a note kind's own colour that a note sits on, in the list
/// and in the grid alike (2.7.0).
///
/// The colour gathers in the starting corner and thins out across the card,
/// the way light falls on paper, so a screen of notes reads as colour without
/// shouting it. Kept low on purpose: a hint of the kind, never a fill. While
/// several notes are being picked, a picked one takes a stronger wash.
///
/// [muted] and [outline] are the page's secondary tones walked against the
/// wash's own start: the page's muted grey can fall under 4.5:1 on a
/// coloured card, and a card's quiet words should stay as readable as they
/// were on the plain one.
typedef NexNoteWash = ({
  Color tint,
  Color from,
  Color to,
  Color muted,
  Color outline,
  Color primaryInk,
  Color kindInk,
});

NexNoteWash nexNoteWash(
  String? wireName,
  ColorScheme scheme, {
  bool picked = false,
  NexCardAppearance appearance = const NexCardAppearance(),
}) {
  // Remembered: every card and tile asks this on every build, and the two
  // readable tones are each a contrast search — on a scrolling grid of
  // tiles that was the same few answers worked out again for every tile
  // that came into view (2.7.2). The answer depends on nothing but the kind,
  // the colours it is read from and the picked state.
  final key = (
    wireName,
    picked,
    appearance.tintPercent,
    appearance.gradient,
    scheme.brightness,
    scheme.primary.toARGB32(),
    scheme.surfaceContainerLowest.toARGB32(),
    scheme.surfaceContainerHighest.toARGB32(),
    scheme.onSurface.toARGB32(),
    scheme.onSurfaceVariant.toARGB32(),
    scheme.outline.toARGB32(),
  );
  final cached = _washes[key];
  if (cached != null) return cached;
  if (_washes.length > 96) _washes.clear();
  return _washes[key] = _wash(wireName, scheme, picked, appearance);
}

final _washes = <Object, NexNoteWash>{};

NexNoteWash _wash(
  String? wireName,
  ColorScheme scheme,
  bool picked,
  NexCardAppearance appearance,
) {
  final dark = scheme.brightness == Brightness.dark;
  final tint = nexNoteTypeTint(wireName, scheme);
  Color wash(double alpha) => Color.alphaBlend(
    tint.withValues(alpha: alpha),
    scheme.surfaceContainerLowest,
  );
  final custom = appearance.tintPercent != null;
  final base = appearance.strengthFor(scheme.brightness);
  final startAlpha = picked
      ? (custom ? (base + .17).clamp(0.0, 1.0) : .24)
      : base;
  final endAlpha = !appearance.gradient
      ? startAlpha
      : picked
      ? (custom ? startAlpha * (2 / 3) : .16)
      : custom
      ? startAlpha * (dark ? 1 / 3 : 1.5 / 7)
      : (dark ? .03 : .015);
  final from = wash(startAlpha);
  var to = wash(endAlpha);
  // A strong custom shade can cross the light/dark contrast boundary.
  // Keep the requested starting strength, but shorten the fade only if
  // neither black nor white can read over both ends.
  bool readable(Color ink) =>
      nexContrast(ink, from) >= 4.5 && nexContrast(ink, to) >= 4.5;
  if (custom) {
    final ink = from.computeLuminance() > .179 ? Colors.black : Colors.white;
    for (var step = 0; step < 30 && !readable(ink); step++) {
      to = Color.lerp(to, from, .25)!;
    }
    if (!readable(ink)) to = from;
  }
  Color readableInk(Color ink) {
    final onStart = nexReadableOn(ink, from);
    if (!custom || readable(onStart)) return onStart;
    final onEnd = nexReadableOn(ink, to);
    if (readable(onEnd)) return onEnd;
    return readable(Colors.black) ? Colors.black : Colors.white;
  }

  return (
    tint: tint,
    from: from,
    to: to,
    muted: readableInk(scheme.onSurfaceVariant),
    outline: readableInk(scheme.outline),
    primaryInk: custom ? readableInk(scheme.onSurface) : scheme.onSurface,
    kindInk: readableInk(tint),
  );
}
