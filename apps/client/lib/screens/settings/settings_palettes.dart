part of '../settings_sheet.dart';

/// The palettes as they look in the selected preview mode.
class _PaletteGallery extends StatefulWidget {
  const _PaletteGallery({required this.preferences});

  final NexPreferences preferences;

  @override
  State<_PaletteGallery> createState() => _PaletteGalleryState();
}

class _PaletteGalleryState extends State<_PaletteGallery> {
  NexAppearanceMode? _preview;

  @override
  Widget build(BuildContext context) {
    final preferences = widget.preferences;
    final l10n = AppLocalizations.of(context);
    final current = preferences.appearanceMode.resolve(
      MediaQuery.platformBrightnessOf(context),
    );
    final mode = _preview ?? current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.themePreviewAppearance,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: NexSpacing.sm),
        NexChoiceCards<NexAppearanceMode>(
          selected: mode,
          onSelected: (mode) => setState(() => _preview = mode),
          choices: [
            for (final (mode, label) in [
              (NexAppearanceMode.light, l10n.themeLight),
              (NexAppearanceMode.dark, l10n.themeDark),
              (NexAppearanceMode.night, l10n.themeNight),
            ])
              NexChoice(
                value: mode,
                label: label,
                preview: NexThemeSwatch(
                  mode: mode,
                  comfort: preferences.comfortMode,
                  preset: preferences.effectiveThemePreset,
                ),
              ),
          ],
        ),
        const SizedBox(height: NexSpacing.lg),
        _paletteGrid(preferences, mode),
      ],
    );
  }

  Widget _paletteGrid(NexPreferences preferences, NexAppearanceMode mode) =>
      LayoutBuilder(
        builder: (context, constraints) {
          const gap = NexSpacing.sm;
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = textScale > 1.4 && constraints.maxWidth < 560
              ? 1
              : constraints.maxWidth >= 560
              ? 3
              : 2;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final preset in nexThemePresets)
                SizedBox(
                  width: width,
                  child: _PaletteTile(
                    preset: preset,
                    mode: mode,
                    selected: preferences.themePreset == preset.id,
                    // A palette arrives with its own accent. A custom accent
                    // picked earlier would otherwise keep overriding it, and
                    // choosing "Forest" would leave a blue caret behind.
                    onTap: () => preferences.setThemePreset(
                      preset.id,
                      resetAccent: true,
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    required this.preset,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final NexThemePreset preset;
  final NexAppearanceMode mode;
  final bool selected;
  final VoidCallback onTap;

  static final _schemes = <(String, NexAppearanceMode), ColorScheme>{};

  /// The palette's colours as the app would draw them now — built once per
  /// palette and appearance, since a whole theme is not cheap to make. The
  /// bases are the ones the app itself composes presets over, so the tile
  /// shows the look the tap will actually get.
  static ColorScheme _schemeOf(String id, NexAppearanceMode mode) =>
      _schemes.putIfAbsent((
        id,
        mode,
      ), () => nexColorSchemeForAppearance(mode, preset: id));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = _schemeOf(preset.id, mode);
    final night = mode == NexAppearanceMode.night;
    final texture = nexThemeTexture(preset.id);
    final name = nexThemePresetLabel(context, preset.id);
    final ink = scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: NexMotion.of(context, NexMotion.fast),
        curve: NexMotion.curve,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(NexRadius.lg),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : MediaQuery.highContrastOf(context)
                ? theme.colorScheme.outline
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Material(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(NexRadius.lg - 1),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('palette-${preset.id}'),
            onTap: () {
              nexTick();
              onTap();
            },
            child: AspectRatio(
              aspectRatio: MediaQuery.textScalerOf(context).scale(14) > 20
                  ? 1.15
                  : 0.92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (texture != NexThemeTexture.none)
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: NexTexturePainter(
                          texture: texture,
                          // A little stronger than on the full screen: the
                          // tile is small, and the motif is what it shows.
                          ink:
                              (nexTextureUsesAccent(texture)
                                      ? scheme.primary
                                      : ink)
                                  .withValues(alpha: night ? 0.12 : 0.2),
                          extent: 0.7,
                          pixelRatio: MediaQuery.devicePixelRatioOf(context),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.sm + 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: scheme.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                preset.icon,
                                size: 16,
                                color: scheme.onPrimary,
                              ),
                            ),
                            const Spacer(),
                            AnimatedScale(
                              scale: selected ? 1 : 0,
                              duration: NexMotion.of(context, NexMotion.fast),
                              curve: NexMotion.popCurve,
                              child: Icon(
                                Icons.check_circle,
                                size: 22,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        // A note as this palette draws one. Every palette
                        // rides the Soft UI structure now, so every mini
                        // card is flat and borderless like the real thing.
                        _MiniCard(scheme: scheme, minimal: true),
                        const Spacer(),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          nexThemePresetDescription(context, preset.id),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A note card in miniature: two lines of "text" and a tag in the
/// palette's accent.
class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.scheme, this.minimal = false});

  final ColorScheme scheme;
  final bool minimal;

  @override
  Widget build(BuildContext context) {
    Widget line(double factor, Color color) => FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: factor,
      child: Container(
        height: 5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(NexRadius.xs),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(NexSpacing.sm),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(NexRadius.md),
        border: minimal
            ? null
            : Border.all(color: scheme.outlineVariant, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(0.9, scheme.onSurface.withValues(alpha: 0.55)),
          const SizedBox(height: 5),
          line(0.6, scheme.onSurface.withValues(alpha: 0.3)),
          const SizedBox(height: 7),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              width: 30,
              height: 9,
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(NexRadius.sm),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
