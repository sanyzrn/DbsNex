part of '../nex_preferences.dart';

/// Normalize a shipped palette seed to the stored accent format.
String nexThemeSeedHex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// The accent pool for Home's shuffle. All shipped theme seeds stay in the
/// pool automatically, alongside named, curated design colors. The existing
/// contrast-aware theme engine derives the actual shades for each appearance.
final nexRandomThemeAccentSeeds = Set<String>.unmodifiable({
  for (final preset in nexThemePresets) nexThemeSeedHex(preset.seed),
  '#E53935', // vermilion
  '#D81B60', // raspberry
  '#C2185B', // rose
  '#FF7043', // coral
  '#F17FA0', // blush
  '#AD1457', // mulberry
  '#8E24AA', // orchid
  '#7E57C2', // amethyst
  '#B49AE0', // lavender
  '#5E35B1', // violet
  '#3949AB', // indigo
  '#1976D2', // royal blue
  '#5B9BF0', // sky blue
  '#0288D1', // azure
  '#0097A7', // cyan
  '#00897B', // teal
  '#2FBF8F', // mint
  '#00875A', // emerald
  '#43A047', // leaf green
  '#7CB342', // apple green
  '#8DAB43', // olive
  '#C0CA33', // citron
  '#F9A825', // gold
  '#F0A93B', // amber
  '#EF6C00', // pumpkin
  '#D2691E', // cinnamon
  '#A0522D', // sienna
  '#607D8B', // slate
  '#546E7A', // steel
});

List<Object?> _homeAppearance(SharedPreferences prefs) => [
  for (final key in const [
    'appearance.locale',
    'appearance.timeline_grid',
    'appearance.card_density',
    _SmoothnessLabPreferences._cardBorder,
    _SmoothnessLabPreferences._cardGradient,
    _SmoothnessLabPreferences._cardTint,
    _SmoothnessLabPreferences._cardRadius,
    'appearance.timeline_arrange',
    _homeControlCenterKey,
    'appearance.ui_scale',
    'home.damavand',
    'home.landscape.v1',
    'home.greeting',
    'home.day_summary',
    'home.search',
    'home.tags',
    'home.tips',
    'home.tool_dates',
  ])
    prefs.get(key),
];

enum NexHomeControl { theme, view, arrange, sections, randomTheme }

typedef NexHomeControlEntry = ({NexHomeControl control, bool visible});

const _homeControlCenterKey = 'appearance.home_control_center.v1';

List<NexHomeControlEntry> _decodeHomeControls(Object? stored) {
  final seen = <NexHomeControl>{};
  final result = <NexHomeControlEntry>[];
  if (stored is String) {
    for (final token in stored.split(',')) {
      final hidden = token.startsWith('-');
      final name = hidden ? token.substring(1) : token;
      final control = NexHomeControl.values
          .where((c) => c.name == name)
          .firstOrNull;
      if (control != null && seen.add(control)) {
        result.add((control: control, visible: !hidden));
      }
    }
  }
  // Old installations and newly introduced controls get the shipped order.
  for (final control in NexHomeControl.values) {
    if (seen.add(control)) result.add((control: control, visible: true));
  }
  return List.unmodifiable(result);
}

/// How the app looks and reads: theme, palette, language, calendar, scale.
mixin _AppearancePreferences on _PreferencesStore {
  /// The version whose opening sequence has been played in full. Any other
  /// value — a fresh install, an update — plays it once more.
  String? get introSeen => _prefs.getString('app.intro_seen');

  Future<void> setIntroSeen(String version) =>
      _prefs.setString('app.intro_seen', version);

  // Comfort Mode left Settings in 1.30.0 and nothing can turn it off any
  // more, so a stored `true` is no longer honoured. The whole-app palettes are
  // where a warmer look lives now.
  bool get comfortMode => false;

  // Legacy stored preference. Liquid Glass has been retired from the app.
  // Leave all generations' keys intact: an old install or backup is safe to
  // read, but its choice never affects the current UI or theme configuration.
  bool get liquidGlass => _prefs.getBool('appearance.liquid_glass_v3') ?? false;

  /// Compatibility query for callers checking a legacy choice.
  bool get effectiveLiquidGlass => false;

  bool get editPhotoBeforeCapture =>
      _prefs.getBool('capture.edit_photo_before_save') ?? false;

  Future<void> setEditPhotoBeforeCapture(bool value) =>
      _setBool('capture.edit_photo_before_save', value);

  String get themePreset =>
      _prefs.getString('appearance.theme_preset') ?? 'classic';

  /// The stored palette when it names one of the shipped ones — anything
  /// else (a name retired from an older backup, or corruption) falls back
  /// to the classic look rather than inventing one.
  String get effectiveThemePreset {
    if (!nexThemePresetsAvailable) return 'classic';
    final id = themePreset;
    return nexHasThemePreset(id) ? id : 'classic';
  }

  Future<void> setThemePreset(String value, {bool resetAccent = false}) async {
    final clear = resetAccent && accentSeed != null;
    if (value == themePreset && !clear) return;
    // The gallery chooses a palette and its own accent as a single look.
    // Do both writes before notifying the app, avoiding a second reveal.
    await Future.wait([
      if (clear) _prefs.remove('appearance.accent_seed'),
      _prefs.setString('appearance.theme_preset', value),
    ]);
    _notifyNow();
  }

  // Keep the remaining shuffle on disk so reopening Home (or the app) does
  // not restart the cycle. This is local interaction history, not a setting
  // that needs to be restored to another device.
  static const _randomThemeBagKey = 'appearance.random_theme_bag';
  bool _randomizingTheme = false;

  static final _randomThemeChoices = <String>{
    for (final preset in nexThemePresets)
      if (nexThemePresetsAvailable || preset.id == 'classic')
        for (final mode in const [
          NexAppearanceMode.light,
          NexAppearanceMode.dark,
          NexAppearanceMode.night,
        ])
          if (nexThemePresetSupportsMode(preset, mode))
            for (final accent in nexRandomThemeAccentSeeds)
              '${preset.id}:${mode.wireName}:$accent',
  };

  /// Shuffle all valid theme, explicit appearance and accent combinations
  /// without replacement, and independently choose the Home display. Publish
  /// all four together so the normal card reflow preserves the reading anchor.
  Future<void> randomizeTheme(
    Brightness platformBrightness, {
    Random? random,
  }) async {
    if (_randomizingTheme) return;
    _randomizingTheme = true;
    final rng = random ?? Random();
    try {
      final currentPair =
          '$effectiveThemePreset:${appearanceMode.resolve(platformBrightness).wireName}';
      final currentAccent =
          accentSeed?.toUpperCase() ??
          nexThemeSeedHex(
            nexThemePresets
                .firstWhere((p) => p.id == effectiveThemePreset)
                .seed,
          );
      final current = '$currentPair:$currentAccent';
      final saved = _prefs.get(_randomThemeBagKey);
      final bag = <String>[
        if (saved is List<Object?>)
          ...saved.whereType<String>().toSet().where(
            _randomThemeChoices.contains,
          ),
      ];
      // Old two-part entries are intentionally discarded on upgrade. If the
      // last remaining combination was selected manually, it is already visible.
      if (bag.length == 1 && bag.single == current) bag.clear();
      if (bag.isEmpty) {
        bag.addAll(_randomThemeChoices.toList()..shuffle(rng));
      }

      // Prefer changing both the theme/mode pair and the accent; never repeat
      // a complete combination even when the remaining deck is very small.
      var index = bag.indexWhere(
        (choice) =>
            !choice.startsWith('$currentPair:') &&
            !choice.endsWith(':$currentAccent'),
      );
      if (index < 0) {
        index = bag.indexWhere((choice) => !choice.endsWith(':$currentAccent'));
      }
      if (index < 0) index = bag.indexWhere((choice) => choice != current);
      final next = bag.removeAt(index < 0 ? 0 : index).split(':');
      final seed = next[2];
      final nativeSeed = nexThemeSeedHex(
        nexThemePresets.firstWhere((p) => p.id == next[0]).seed,
      );
      await Future.wait([
        _prefs.setString('appearance.theme_preset', next[0]),
        _prefs.setString('appearance.theme', next[1]),
        _prefs.setBool('appearance.timeline_grid', rng.nextBool()),
        if (seed == nativeSeed)
          _prefs.remove('appearance.accent_seed')
        else
          _prefs.setString('appearance.accent_seed', seed),
        _prefs.setStringList(_randomThemeBagKey, bag),
      ]);
      _notifyNow();
    } finally {
      _randomizingTheme = false;
    }
  }

  // Background-only styles are retired in favour of whole-app themes.
  NexBackgroundPattern get backgroundPattern => NexBackgroundPattern.plain;

  /// The one accent colour a user actually picks — `#RRGGBB`, or null for
  /// the shipped default. The other three accent roles follow from it; see
  /// [NexAccentPalette].
  String? get accentSeed => _prefs.getString('appearance.accent_seed');

  /// The `#RRGGBB` colours most recently chosen in a colour picker, newest
  /// first.
  ///
  /// Tag colours are how a user encodes their own meaning (ADR-021), and
  /// meaning repeats: the second "urgent" tag wants the first one's red. The
  /// shipped swatches cannot carry that, because the colour someone settles
  /// on is by definition one the five did not anticipate — so the picker
  /// remembers what was actually picked.
  List<String> get recentColors =>
      _prefs.getStringList('appearance.recent_colors') ?? const [];

  /// A multiplier on top of the system's own text scale, not a replacement
  /// for it — someone who already runs a larger system font can still make
  /// Nex itself a little bigger or smaller on top of that. 1.0 is "as the
  /// device already asks for."
  double get uiScale => _prefs.getDouble('appearance.ui_scale') ?? 1.0;

  /// A single persisted value keeps order and visibility in sync across edits.
  /// Hiding a group never changes its actual Home or appearance preferences.
  List<NexHomeControlEntry> get homeControlCenter =>
      _decodeHomeControls(_prefs.get(_homeControlCenterKey));

  Future<void> setHomeControlCenter(List<NexHomeControlEntry> entries) async {
    final encoded = entries
        .map((entry) => '${entry.visible ? '' : '-'}${entry.control.name}')
        .join(',');
    final next = _decodeHomeControls(encoded);
    final normalized = next
        .map((entry) => '${entry.visible ? '' : '-'}${entry.control.name}')
        .join(',');
    if (_prefs.get(_homeControlCenterKey) == normalized) return;
    await _prefs.setString(_homeControlCenterKey, normalized);
    _notifyNow();
  }

  Future<void> resetHomeControlCenter() => setHomeControlCenter([
    for (final control in NexHomeControl.values)
      (control: control, visible: true),
  ]);

  /// How much a timeline card holds (W7.2).
  NexCardDensity get cardDensity =>
      NexCardDensity.fromWire(_prefs.getString('appearance.card_density'));

  Future<void> setCardDensity(NexCardDensity value) async {
    await _prefs.setString('appearance.card_density', value.name);
    _notifyNow();
  }

  /// Whether the timeline shows its notes as a grid of cards, two to a row,
  /// instead of the list (2.6.27). A way of looking, not of ordering: the
  /// days, the pins and the folds are the same in both.
  bool get timelineGrid => _prefs.getBool('appearance.timeline_grid') ?? false;

  Future<void> setTimelineGrid(bool value) async {
    await _prefs.setBool('appearance.timeline_grid', value);
    _notifyNow();
  }

  /// What the home screen's headings are: days, kinds or tags (2.7.0). The
  /// list and the grid both follow it.
  NexTimelineArrangement get timelineArrangement =>
      NexTimelineArrangement.fromWire(
        _prefs.getString('appearance.timeline_arrange'),
      );

  Future<void> setTimelineArrangement(NexTimelineArrangement value) async {
    await _prefs.setString('appearance.timeline_arrange', value.name);
    _notifyNow();
  }

  /// Whether Enter submits the note being typed on first capture, rather
  /// than starting a new line. Scoped to that one field on purpose — editing
  /// an existing note is a different moment, where a stray Enter should
  /// never end the session.
  bool get enterSubmitsCapture =>
      _prefs.getBool('capture.enter_submits') ?? true;

  bool get haptics => _prefs.getBool('accessibility.haptics') ?? true;

  Locale? get locale {
    final code = _prefs.getString('appearance.locale');
    return code == null || code == 'system' ? null : Locale(code);
  }

  /// The solar (Jalali) calendar for someone using Nex in Persian, until
  /// they choose otherwise (LOC-11): it is the calendar they live by, and it
  /// used to be one setting away that most never found.
  bool get solarCalendar =>
      _prefs.getBool('appearance.solar_calendar') ??
      ((locale ?? PlatformDispatcher.instance.locale).languageCode == 'fa');
  Future<void> setSolarCalendar(bool enabled) async {
    await _prefs.setBool('appearance.solar_calendar', enabled);
    _notifyNow();
  }

  // Private to the month sheet. Changing visibility must not invalidate
  // the Plan loader, Home or any notification schedules.
  Set<String> get hiddenMonthSources =>
      _prefs.getStringList('plan.month.hiddenSources')?.toSet() ?? {};

  Future<bool> setHiddenMonthSources(Set<String> hidden) =>
      _prefs.setStringList('plan.month.hiddenSources', hidden.toList()..sort());

  /// Subtle secondary calendar hint (e.g. Gregorian beside Jalali in Plan).
  /// Enabled by default so people switching between both calendars see both.
  bool get showSecondaryCalendar =>
      _prefs.getBool('appearance.secondary_calendar') ?? true;
  Future<void> setSecondaryCalendar(bool enabled) async {
    await _prefs.setBool('appearance.secondary_calendar', enabled);
    _notifyNow();
  }

  NexAppearanceMode get appearanceMode =>
      NexAppearanceMode.fromWire(_prefs.getString('appearance.theme'));

  /// Flutter still consumes three brightness modes. Both Dark and Night are
  /// dark, but the root observes [appearanceMode] to rebuild between them.
  ThemeMode get themeMode => appearanceMode.materialMode;

  Future<void> setAppearanceMode(NexAppearanceMode value) async {
    await _prefs.setString('appearance.theme', value.wireName);
    _notifyNow();
  }

  Future<void> setComfortMode(bool value) =>
      _setBool('appearance.comfort', value);

  Future<void> setLiquidGlass(bool value) =>
      _setBool('appearance.liquid_glass_v3', value);

  Future<void> setBackgroundPattern(NexBackgroundPattern value) async {
    await _prefs.setString('appearance.background_pattern', value.wireName);
    _notifyNow();
  }

  /// Moves [color] to the front of [recentColors], keeping the list to
  /// [nexRecentColorLimit].
  ///
  /// Re-picking a colour already in the list promotes it rather than
  /// duplicating it, so the row stays eight *distinct* colours instead of
  /// filling up with the one being used most.
  Future<void> rememberColor(String color) async {
    final normalised = color.toUpperCase();
    final next = [
      normalised,
      ...recentColors.where((c) => c.toUpperCase() != normalised),
    ].take(nexRecentColorLimit).toList();
    await _prefs.setStringList('appearance.recent_colors', next);
    _notifyNow();
  }

  /// Null clears the setting back to the shipped default rather than storing
  /// an empty string — [accentSeed] only ever has to check for null.
  Future<void> setAccentSeed(String? value) async {
    if (value == null) {
      await _prefs.remove('appearance.accent_seed');
    } else {
      await _prefs.setString('appearance.accent_seed', value);
    }
    _notifyNow();
  }

  Future<void> setUiScale(double value) async {
    await _prefs.setDouble('appearance.ui_scale', value);
    _notifyNow();
  }

  /// Reader-specific typography scale multiplier on top of system/app scale.
  double get readerTextScale =>
      (_prefs.getDouble('reader.text_scale') ?? 1.0).clamp(0.85, 1.45);

  Future<void> setReaderTextScale(double value) async {
    await _prefs.setDouble('reader.text_scale', value.clamp(0.85, 1.45));
    _notifyNow();
  }

  /// Whether the article reader uses Bookish mode: larger Persian prose
  /// and the Fraunces serif face for English prose.
  bool get readerSerif => _prefs.getBool('reader.serif') ?? false;

  Future<void> setReaderSerif(bool value) => _setBool('reader.serif', value);

  /// Line spacing comfort preset for the article reader: 0 = compact,
  /// 1 = balanced (default), 2 = airy.
  int get readerLineSpacing =>
      (_prefs.getInt('reader.line_spacing') ?? 1).clamp(0, 2);

  Future<void> setReaderLineSpacing(int value) async {
    await _prefs.setInt('reader.line_spacing', value.clamp(0, 2));
    _notifyNow();
  }

  Future<void> setEnterSubmitsCapture(bool value) =>
      _setBool('capture.enter_submits', value);

  Future<void> setHaptics(bool value) =>
      _setBool('accessibility.haptics', value);

  Future<void> setLocale(String value) async {
    await _prefs.setString('appearance.locale', value);
    _notifyNow();
  }

  Future<void> setThemeMode(ThemeMode value) =>
      setAppearanceMode(switch (value) {
        ThemeMode.light => NexAppearanceMode.light,
        ThemeMode.dark => NexAppearanceMode.dark,
        ThemeMode.system => NexAppearanceMode.system,
      });
}
