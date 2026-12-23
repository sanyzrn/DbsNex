part of 'theme_presets.dart';

// Each palette leaves the OLED page black. Its identity comes from the two
// lifted surfaces and the accents that are visible on those surfaces.
// Order: card, elevated, accent for text, capture button.
const _nightTones = <String, (int, int, int, int)>{
  'still': (0x121714, 0x1D2520, 0xBBD8BE, 0x9CC5AA),
  'paper': (0x191510, 0x272017, 0xEFC891, 0xD4A45C),
  'autumn': (0x1B110E, 0x2B1A13, 0xFFA778, 0xF08555),
  'blossom': (0x1A1018, 0x2A1926, 0xFFABD0, 0xEA87B5),
  'forest': (0x0C1712, 0x15251A, 0x9EDDB4, 0x6AC994),
  'turquoise': (0x091819, 0x102729, 0x8DE4DB, 0x43CDC2),
  'saffron': (0x191409, 0x2A2010, 0xF8CE76, 0xECA93D),
  'midnight': (0x101324, 0x1B2037, 0xBFC7FF, 0xA69CF7),
  'ocean': (0x0A1420, 0x122336, 0x9BCFFF, 0x5EADF4),
  'graphite': (0x141414, 0x222222, 0xCCCCCC, 0xB3B3B3),
  'bauhaus': (0x171314, 0x242025, 0xFFB199, 0xF7945E),
  'porcelain': (0x171611, 0x25231B, 0xE2CF9F, 0xC5AC77),
  'circuit': (0x091719, 0x102423, 0x86F2E9, 0x52D6BA),
  'afterimage': (0x141707, 0x21280F, 0xD2EA86, 0xADD747),
  'lavender': (0x160F1F, 0x251A35, 0xD1BAFF, 0xBF91F9),
  'peach': (0x141418, 0x222229, 0xFFD0B1, 0xFFAC8B),
  'bloom': (0x1C0D13, 0x2F1720, 0xF6CD8C, 0xEFB448),
  'dusk': (0x171025, 0x271A37, 0xF0BAAD, 0xCC9CEF),
  'coral': (0x1C1114, 0x2D1A20, 0xFFB4AB, 0xFA8F90),
  'sunflower': (0x171509, 0x262313, 0xFCE177, 0xF8C839),
};

final _nightRampCache = <String, NexSurfaceRamp>{};

NexSurfaceRamp? _nightRampFor(String id) {
  final cached = _nightRampCache[id];
  if (cached != null) return cached;
  final tones = _nightTones[id];
  final dark = _presetsById[id]?.dark;
  if (tones == null || dark == null) return null;
  final ramp = _makeNightRamp(dark, tones);
  _nightRampCache[id] = ramp;
  return ramp;
}

NexSurfaceRamp _makeNightRamp(NexSurfaceRamp dark, (int, int, int, int) tones) {
  Color opaque(int rgb) => Color(0xFF000000 | rgb);
  final card = opaque(tones.$1);
  final elevated = opaque(tones.$2);
  final accent = nexReadableOn(opaque(tones.$3), elevated, ratio: 7);
  final fab = opaque(tones.$4);
  final container = Color.alphaBlend(accent.withValues(alpha: 0.17), card);
  return NexSurfaceRamp(
    brightness: Brightness.dark,
    page: Colors.black,
    card: card,
    elevated: elevated,
    ink: dark.ink,
    muted: nexReadableOn(dark.muted, elevated, ratio: 7),
    line: Color.lerp(elevated, dark.ink, 0.10)!,
    outline: nexReadableOn(
      Color.lerp(elevated, dark.ink, 0.37)!,
      elevated,
      ratio: 3.25,
    ),
    accent: accent,
    onAccent: Colors.black,
    fill: accent,
    fillInk: Colors.black,
    container: container,
    containerInk: nexReadableOn(accent, container, ratio: 4.8),
    fab: fab,
    fabInk: Colors.black,
    accentOnInverse: dark.resolvedAccentOnInverse,
  );
}
