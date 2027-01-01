part of '../settings_sheet.dart';

/// A card preview that shows the size rather than naming it — the same
/// "Aa" at a different scale every text-size control uses, since a number
/// of points means nothing next to actually seeing it.
/// One seed colour, recolouring the caret, focus rings and every other
/// accent-tinted control — see [NexAccentPalette] for how the other three
/// shades a theme actually needs follow from it.
class _AccentColorRow extends StatelessWidget {
  const _AccentColorRow({required this.preferences});

  final NexPreferences preferences;

  Future<void> _pickColor(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final defaultColor = _themeAccent(context);
    final result = await TagColorPicker.show(
      context,
      // The picker's own fallback when nothing is passed is an arbitrary
      // starter blue meant for a brand-new tag — here it has to be today's
      // actual accent, seed or default, so editing starts from what is
      // already on screen rather than jumping to an unrelated hue.
      initial: preferences.accentSeed ?? _hex(defaultColor),
      title: l10n.accentColorPickerTitle,
      preferences: preferences,
      // The app always has an accent — something is drawing the caret right
      // now — so "no colour" was never one of the answers here. The picker
      // was offering it anyway, as a crossed-out empty dot, for what is
      // actually "back to the one Nex ships with". Naming the colour lets the
      // swatch show it.
      defaultColor: defaultColor,
    );
    if (result == null) return;
    await preferences.setAccentSeed(result.color);
  }

  /// The accent the chosen palette brings, or the shipped one for Classic.
  Color _themeAccent(BuildContext context) => nexThemeForAppearance(
    preferences.appearanceMode.resolve(
      MediaQuery.platformBrightnessOf(context),
    ),
    preset: preferences.effectiveThemePreset,
    comfortMode: preferences.comfortMode,
  ).colorScheme.primary;

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // What is actually on screen: a palette's own accent when nothing custom
    // was picked. Showing the shipped blue here after choosing Forest made
    // the row disagree with every control around it.
    final swatch =
        nexParseTagColor(preferences.accentSeed) ?? theme.colorScheme.primary;
    return _Row(
      icon: Icons.color_lens_outlined,
      title: l10n.accentColorSetting,
      // The swatch says which colour better than any name would, so the row
      // spends its subtitle on what the colour actually reaches instead.
      value: l10n.accentColorSettingSubtitle,
      trailing: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: swatch,
          border: Border.all(color: theme.colorScheme.outline),
        ),
      ),
      onTap: () => unawaited(_pickColor(context)),
    );
  }
}

class _TextSizePreview extends StatelessWidget {
  const _TextSizePreview({required this.fontSize});

  final double fontSize;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    height: 40,
    child: Center(
      child: Text(
        'Aa',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}

class _ThemeScreen extends StatelessWidget {
  const _ThemeScreen({required this.preferences});
  final NexPreferences preferences;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.appearance)),
      body: ListenableBuilder(
        listenable: preferences,
        builder: (context, _) => NexScrollFrame(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.md,
              NexSpacing.lg + nexBottomInset(context),
            ),
            children: [
              // The mode choices here used to be rows that each opened a
              // sheet to pick from — a tap to see the choices, a tap to make
              // one, and the result only visible once the sheet was gone. They
              // are the choices themselves now, in place, the way Language and
              // calendar shows its own.
              NexPanel(
                title: l10n.appearanceModeSetting,
                icon: Icons.contrast,
                child: NexChoiceCards<NexAppearanceMode>(
                  compact: true,
                  selected: preferences.appearanceMode,
                  onSelected: preferences.setAppearanceMode,
                  choices: [
                    for (final (mode, label) in [
                      (NexAppearanceMode.light, l10n.themeLight),
                      (NexAppearanceMode.dark, l10n.themeDark),
                      (NexAppearanceMode.night, l10n.themeNight),
                      (NexAppearanceMode.system, l10n.themeSystem),
                    ])
                      NexChoice(
                        value: mode,
                        label: label,
                        preview: NexThemeSwatch(
                          mode: mode,
                          comfort: preferences.comfortMode,
                          preset: preferences.effectiveThemePreset,
                          accent: nexParseTagColor(preferences.accentSeed),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              _ThemeQuickChoices(preferences: preferences),
              const SizedBox(height: NexSpacing.md),
              _SettingsCard(
                children: [_AccentColorRow(preferences: preferences)],
              ),
              const SizedBox(height: NexSpacing.md),
              NexPanel(
                title: l10n.uiScale,
                icon: Icons.format_size,
                // The four steps are unchanged, but the type ramp underneath
                // them came down a step — so "Large" is roughly what "Default"
                // used to be, which is where anyone who liked the old size
                // should land.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NexChoiceCards<double>(
                      compact: true,
                      selected: preferences.uiScale,
                      onSelected: preferences.setUiScale,
                      choices: [
                        for (final (scale, label, size) in [
                          (0.9, l10n.uiScaleSmall, 13.0),
                          (1.0, l10n.uiScaleDefault, 17.0),
                          (1.15, l10n.uiScaleLarge, 21.0),
                          (1.3, l10n.uiScaleLarger, 25.0),
                        ])
                          NexChoice(
                            value: scale,
                            label: label,
                            preview: _TextSizePreview(fontSize: size),
                          ),
                      ],
                    ),
                    // The wide window's own factor, said out loud: it is
                    // applied on top of this choice to everything — including
                    // the notes' own text — and a size that quietly changes
                    // with the window deserved a word where it is chosen.
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        top: NexSpacing.xs,
                        start: NexSpacing.md,
                        end: NexSpacing.md,
                      ),
                      child: Text(
                        l10n.uiScaleWideNote,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              NexTimelineViewPanel(preferences: preferences),
              const SizedBox(height: NexSpacing.md),
              NexTimelineArrangementPanel(preferences: preferences),
              const SizedBox(height: NexSpacing.md),
              NexPanel(
                title: l10n.cardDensity,
                icon: Icons.view_agenda_outlined,
                child: NexChoiceCards<NexCardDensity>(
                  selected: preferences.cardDensity,
                  onSelected: preferences.setCardDensity,
                  choices: [
                    for (final (density, label) in [
                      (NexCardDensity.compact, l10n.cardDensityCompact),
                      (NexCardDensity.standard, l10n.cardDensityStandard),
                      (NexCardDensity.readable, l10n.cardDensityReadable),
                    ])
                      NexChoice(
                        value: density,
                        label: label,
                        preview: NexDensityPreview(density: density),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              _SettingsCard(
                children: [
                  _Row(
                    key: const ValueKey('appearance-control-center'),
                    icon: Icons.dashboard_customize_outlined,
                    title: l10n.homeMenuLayout,
                    onTap: () => Navigator.push(
                      context,
                      NexPageRoute<void>(
                        builder: (_) =>
                            HomeControlCenterSettings(preferences: preferences),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: NexSpacing.md),
              _SettingsCard(
                children: [
                  _Row(
                    key: const ValueKey('appearance-advanced'),
                    icon: Icons.tune,
                    title: nexLabel(context, 'Advanced', 'پیشرفته'),
                    onTap: () => Navigator.push(
                      context,
                      NexPageRoute<void>(
                        builder: (_) =>
                            _AdvancedAppearanceScreen(preferences: preferences),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Advanced visual customization, away from the everyday appearance settings.
class _AdvancedAppearanceScreen extends StatelessWidget {
  const _AdvancedAppearanceScreen({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: NexAppBar(title: Text(nexLabel(context, 'Advanced', 'پیشرفته'))),
    body: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => NexScrollFrame(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.lg + nexBottomInset(context),
          ),
          children: [
            _SettingsCard(
              children: [
                _Row(
                  key: const ValueKey('appearance-motion'),
                  icon: Icons.animation,
                  title: AppLocalizations.of(context).motionAppearanceTitle,
                  value: AppLocalizations.of(context).motionAppearanceSubtitle,
                  onTap: () => Navigator.push(
                    context,
                    NexPageRoute<void>(
                      builder: (_) =>
                          MotionAppearanceScreen(preferences: preferences),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: NexSpacing.md),
            _SettingsCard(
              children: [
                _Row(
                  key: const ValueKey('appearance-card-options'),
                  icon: Icons.style_outlined,
                  title: AppLocalizations.of(context).cardLabTitle,
                  value: AppLocalizations.of(context).cardLabDescription,
                  onTap: () => Navigator.push(
                    context,
                    NexPageRoute<void>(
                      builder: (_) =>
                          _CardAppearanceScreen(preferences: preferences),
                    ),
                  ),
                ),
              ],
            ),
            if (NexAppIcons.supported) ...[
              const SizedBox(height: NexSpacing.md),
              _SettingsCard(
                children: [
                  _Row(
                    key: const ValueKey('appearance-app-icon'),
                    icon: Icons.apps_outlined,
                    title: nexLabel(context, 'App icon', 'آیکون برنامه'),
                    onTap: () => Navigator.push(
                      context,
                      NexPageRoute<void>(
                        builder: (_) => const _AppIconScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Keep three palette shortcuts, with the active palette always represented.
class _ThemeQuickChoices extends StatelessWidget {
  const _ThemeQuickChoices({required this.preferences});

  final NexPreferences preferences;

  static const _all = 'view-all';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!nexThemePresetsAvailable) {
      return _SettingsCard(
        children: [
          _Row(
            key: const ValueKey('appearance-themes'),
            enabled: false,
            icon: Icons.palette_outlined,
            title: l10n.theme,
            value: l10n.themePresetsPaused,
          ),
        ],
      );
    }
    final active = preferences.effectiveThemePreset;
    final ids = nexThemePresets.take(3).map((preset) => preset.id).toList();
    if (!ids.contains(active)) ids[ids.length - 1] = active;
    final mode = preferences.appearanceMode.resolve(
      MediaQuery.platformBrightnessOf(context),
    );
    return NexPanel(
      title: l10n.theme,
      icon: Icons.palette_outlined,
      child: NexChoiceCards<String>(
        compact: true,
        selected: active,
        onSelected: (id) {
          if (id == _all) {
            Navigator.push(
              context,
              NexPageRoute<void>(
                builder: (_) => _ThemeGalleryScreen(preferences: preferences),
              ),
            );
            return;
          }
          // Mirror the full theme gallery: a chosen palette brings its own
          // accent rather than leaving an unrelated custom seed on it.
          unawaited(preferences.setThemePreset(id, resetAccent: true));
        },
        choices: [
          for (final id in ids)
            NexChoice(
              value: id,
              label: nexThemePresetLabel(context, id),
              preview: NexThemeSwatch(
                key: ValueKey('appearance-theme-$id'),
                mode: mode,
                comfort: preferences.comfortMode,
                preset: id,
                accent: id == active
                    ? nexParseTagColor(preferences.accentSeed)
                    : null,
              ),
            ),
          NexChoice(
            value: _all,
            label: l10n.themeViewAll,
            preview: SizedBox(
              key: const ValueKey('appearance-themes'),
              width: 46,
              height: 34,
              child: Icon(
                Icons.grid_view_rounded,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeGalleryScreen extends StatelessWidget {
  const _ThemeGalleryScreen({required this.preferences});
  final NexPreferences preferences;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: NexAppBar(title: Text(AppLocalizations.of(context).theme)),
    body: ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => NexScrollFrame(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.md,
            NexSpacing.lg + nexBottomInset(context),
          ),
          child: _PaletteGallery(preferences: preferences),
        ),
      ),
    ),
  );
}

class _AppIconScreen extends StatelessWidget {
  const _AppIconScreen();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: NexAppBar(
      title: Text(nexLabel(context, 'App icon', 'آیکون برنامه')),
    ),
    body: NexScrollFrame(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.md,
          NexSpacing.lg + nexBottomInset(context),
        ),
        child: const _AppIconPicker(),
      ),
    ),
  );
}

/// Launcher icons shown on their own page.
class _AppIconPicker extends StatefulWidget {
  const _AppIconPicker();

  @override
  State<_AppIconPicker> createState() => _AppIconPickerState();
}

class _AppIconPickerState extends State<_AppIconPicker> {
  String? _current;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      NexAppIcons.current().then((id) {
        if (mounted) setState(() => _current = id);
      }),
    );
  }

  Future<void> _choose(String id) async {
    if (_busy || id == _current) return;
    setState(() => _busy = true);
    final ok = await NexAppIcons.set(id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _current = id;
    });
    nexShowBanner(
      context,
      kind: ok ? NexBannerKind.done : NexBannerKind.failed,
      message: ok
          ? nexLabel(
              context,
              'Icon changed. Your launcher may take a moment to show it.',
              'آیکون عوض شد. ممکن است چند لحظه طول بکشد تا لانچر نشانش دهد.',
            )
          : nexLabel(
              context,
              'The icon could not be changed.',
              'تغییر آیکون انجام نشد.',
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          nexLabel(
            context,
            'Changes the icon on your home screen and app drawer. A shortcut '
                'you placed on the home screen may need adding again.',
            'آیکون صفحهٔ اصلی و فهرست برنامه‌ها را عوض می‌کند. ممکن است لازم '
                'باشد میان‌بری را که روی صفحهٔ اصلی گذاشته‌اید دوباره اضافه کنید.',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final (index, id) in NexAppIcons.ids.indexed)
              _AppIconTile(
                id: id,
                label: index == 0
                    ? nexLabel(context, 'Nex', 'نکس')
                    : nexLabel(
                        context,
                        'Icon ${index + 1}',
                        'آیکون ${nexDigits('${index + 1}', persian: true)}',
                      ),
                selected: _current == id,
                onTap: _busy ? null : () => unawaited(_choose(id)),
              ),
          ],
        ),
        const SizedBox(height: NexSpacing.md),
      ],
    );
  }
}

class _AppIconTile extends StatelessWidget {
  const _AppIconTile({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: ValueKey('app-icon-$id'),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: onTap,
        child: AnimatedContainer(
          duration: NexMotion.of(context, NexMotion.standard),
          padding: const EdgeInsets.all(NexSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NexRadius.lg),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                // A little inside the tile: a preview the full width of a
                // third of the screen read as a poster, not an icon.
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.sm),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipOval(
                      child: Image.asset(
                        NexAppIcons.preview(id),
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (context, _, _) =>
                            ColoredBox(color: scheme.surfaceContainerHigh),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    Icon(Icons.check_circle, size: 16, color: scheme.primary),
                    const SizedBox(width: NexSpacing.xs),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
