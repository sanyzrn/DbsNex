import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// Typography and spacing scale tailored for comfortable long-form reading in
/// both Persian (RTL) and English (LTR), across all Nex themes and text sizes.
class NexReaderTypography {
  const NexReaderTypography({
    required this.isRtl,
    required this.textScale,
    required this.serif,
    required this.lineSpacingPreset,
    required this.baseTheme,
  });

  final bool isRtl;
  final double textScale;
  final bool serif;
  final int lineSpacingPreset;
  final ThemeData baseTheme;

  /// Bundled editorial display & book serif fonts shipped with Nex.
  static const _persianSerif = 'MarkaziText';
  static const _latinSerif = 'Fraunces';
  static const _persianSans = 'Vazirmatn';
  static const _latinSans = 'Inter';

  List<String> get _headlineFallback => isRtl
      ? const [_persianSerif, _persianSans, _latinSerif, _latinSans]
      : const [_latinSerif, _persianSerif, _latinSans, _persianSans];

  List<String> get _bodyFallback => serif
      ? (isRtl
            ? const [_persianSerif, _persianSans, _latinSerif, _latinSans]
            : const [_latinSerif, _persianSerif, _latinSans, _persianSans])
      : (isRtl
            ? const [_persianSans, _latinSans]
            : const [_latinSans, _persianSans]);

  String get _headlineFamily => isRtl ? _persianSerif : _latinSerif;

  /// Persian script carries tall ascenders/descenders and diacritic dots that
  /// breathe best with taller line-height and zero letter spacing.
  double get bodyLineHeight => switch (lineSpacingPreset) {
    0 => isRtl ? 1.72 : 1.50,
    2 => isRtl ? 2.08 : 1.86,
    _ => isRtl ? 1.90 : 1.68,
  };

  /// `MarkaziText` has a smaller optical x-height than `Vazirmatn`, so book
  /// mode nudges Persian body size up slightly for equal perceived legibility.
  double get _baseBodySize => (serif && isRtl ? 19.5 : 16.5) * textScale;

  TextStyle get mastheadTitle {
    final base = baseTheme.textTheme.headlineMedium ?? const TextStyle();
    final size = (isRtl ? 26.0 : 24.0) * textScale;
    return base.copyWith(
      fontFamily: _headlineFamily,
      fontFamilyFallback: _headlineFallback,
      fontSize: size,
      height: isRtl ? 1.32 : 1.22,
      fontWeight: FontWeight.w600,
      letterSpacing: isRtl ? 0 : -0.25,
      color: baseTheme.colorScheme.onSurface,
    );
  }

  TextStyle headingStyle(int level, {required bool blockRtl}) {
    final usePersian = blockRtl;
    final family = usePersian
        ? (serif ? _persianSerif : _persianSans)
        : (serif ? _latinSerif : _latinSans);
    final fallback = usePersian
        ? _bodyFallback
        : const [_latinSans, _persianSans];
    final (
      double size,
      FontWeight weight,
      double height,
      Color color,
    ) = switch (level) {
      1 => (
        (usePersian ? 23.0 : 22.0) * textScale,
        FontWeight.w600,
        usePersian ? 1.45 : 1.28,
        baseTheme.colorScheme.onSurface,
      ),
      2 => (
        (usePersian ? 20.5 : 20.0) * textScale,
        FontWeight.w600,
        usePersian ? 1.48 : 1.30,
        baseTheme.colorScheme.onSurface,
      ),
      3 => (
        (usePersian ? 18.0 : 17.5) * textScale,
        FontWeight.w600,
        usePersian ? 1.52 : 1.34,
        baseTheme.colorScheme.onSurface,
      ),
      _ => (
        (usePersian ? 16.5 : 16.0) * textScale,
        FontWeight.w600,
        usePersian ? 1.54 : 1.36,
        baseTheme.colorScheme.onSurfaceVariant,
      ),
    };
    return (baseTheme.textTheme.titleLarge ?? const TextStyle()).copyWith(
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: usePersian ? 0 : -0.15,
      color: color,
    );
  }

  TextStyle bodyStyle({required bool blockRtl}) {
    final family = serif
        ? (blockRtl ? _persianSerif : _latinSerif)
        : (blockRtl ? _persianSans : _latinSans);
    final size = (serif && blockRtl ? 19.5 : 16.5) * textScale;
    final height = switch (lineSpacingPreset) {
      0 => blockRtl ? 1.72 : 1.50,
      2 => blockRtl ? 2.08 : 1.86,
      _ => blockRtl ? 1.90 : 1.68,
    };
    return (baseTheme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
      fontFamily: family,
      fontFamilyFallback: _bodyFallback,
      fontSize: size,
      height: height,
      fontWeight: FontWeight.w400,
      letterSpacing: blockRtl ? 0 : 0.05,
      color: baseTheme.colorScheme.onSurface,
    );
  }

  TextStyle quoteStyle({required bool blockRtl}) =>
      bodyStyle(blockRtl: blockRtl).copyWith(
        // Slanted Persian glyphs look distorted; keep Persian upright and use
        // subtle ink + the directional accent bar for distinction.
        fontStyle: blockRtl ? FontStyle.normal : FontStyle.italic,
        color: baseTheme.colorScheme.onSurface.withValues(alpha: 0.88),
      );

  TextStyle get codeStyle =>
      (baseTheme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
        fontFamily: 'monospace',
        fontSize: (13.5 * textScale).clamp(12.0, 22.0),
        height: 1.55,
        letterSpacing: 0,
        color: baseTheme.colorScheme.onSurface,
      );

  /// Comfortable horizontal margin that breathes on narrow phones and adapts
  /// gracefully when system or reader text scaling is large.
  static double horizontalPaddingFor(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final systemScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    if (width < 360 || systemScale >= 1.35) return NexSpacing.md;
    return NexSpacing.lg;
  }

  /// Ideal book-like reading measure on wide screens and tablets.
  static const double maxReadingWidth = 660;

  double get paragraphGap =>
      lineSpacingPreset == 0 ? NexSpacing.md : NexSpacing.md + NexSpacing.xs;

  double get baseBodySize => _baseBodySize;
}
