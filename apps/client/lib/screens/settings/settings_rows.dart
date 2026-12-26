part of '../settings_sheet.dart';

/// Lightweight descriptor for one category on the Settings front page.
/// Avoids instantiating all ~40 child rows, inline choice cards, and search
/// keywords until a category is opened or a search query is entered.
class _CategoryMeta {
  const _CategoryMeta({
    required this.id,
    required this.icon,
    required this.title,
    this.summary,
    this.badge = false,
    this.onDirectTap,
  });

  final String id;
  final IconData icon;
  final String title;
  final String? summary;
  final bool badge;
  final VoidCallback? onDirectTap;
}

extension _SettingsHome on SettingsSheet {
  Map<String, _CategoryMeta> _homeCategories(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final items = <_CategoryMeta>[
      _CategoryMeta(
        id: 'appearance',
        icon: Icons.palette_outlined,
        title: l10n.appearance,
        summary: nexThemePresetLabel(context, preferences.effectiveThemePreset),
        onDirectTap: () => Navigator.push(
          context,
          NexPageRoute<void>(
            builder: (_) => _ThemeScreen(preferences: preferences),
          ),
        ),
      ),
      if (!NexDesktopScope.isDesktop(context))
        _CategoryMeta(
          id: 'landscape',
          icon: Icons.landscape_outlined,
          title: l10n.settingsLandscape,
          onDirectTap: LandscapeScene.values.length == 1
              ? () => Navigator.push(
                  context,
                  NexPageRoute<void>(
                    builder: (_) =>
                        LandscapeScene.values.single.preview(preferences),
                  ),
                )
              : null,
        ),
      _CategoryMeta(
        id: 'language',
        icon: Icons.translate,
        title: l10n.settingsLanguageAndCalendar,
        summary:
            '${switch (preferences.locale?.languageCode) {
              'en' => 'English',
              'fa' => 'فارسی',
              _ => l10n.languageSystem,
            }} · ${preferences.solarCalendar ? l10n.calendarPersian : l10n.calendarGregorian}',
      ),
      _CategoryMeta(
        id: 'capture',
        icon: Icons.edit_note_outlined,
        title: l10n.capture,
      ),
      _CategoryMeta(
        id: 'gestures',
        icon: Icons.swipe_outlined,
        title: l10n.settingsGesturesAndMenus,
        summary:
            '${nexSwipeActionLabel(l10n, preferences.leadingAction)} · '
            '${nexSwipeActionLabel(l10n, preferences.trailingAction)}',
      ),
      _CategoryMeta(
        id: 'notifications',
        icon: Icons.notifications_outlined,
        title: l10n.settingsRemindersAndNotifications,
        summary: preferences.dailyNudge
            ? '${l10n.nudgeTitle} · ${TimeOfDay(hour: preferences.dailyNudgeMinutes ~/ 60, minute: preferences.dailyNudgeMinutes % 60).format(context)}'
            : null,
      ),
      if (defaultTargetPlatform == TargetPlatform.android)
        _CategoryMeta(
          id: 'widgets',
          icon: Icons.widgets_outlined,
          title: l10n.widgetSettingsTitle,
          summary: _widgetFilterSummary(l10n, preferences),
          onDirectTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => WidgetSettingsScreen(
                preferences: preferences,
                services: services,
              ),
            ),
          ),
        ),
      _CategoryMeta(
        id: 'intelligence',
        icon: Icons.auto_awesome_outlined,
        title: l10n.intelligence,
        summary: preferences.aiEnabled
            ? nexProviderName(l10n, preferences.aiProvider.provider)
            : l10n.intelligenceOff,
      ),
      _CategoryMeta(
        id: 'security',
        icon: Icons.shield_outlined,
        title: l10n.settingsSecurityAndPrivacy,
        summary: preferences.appLockEnabled
            ? preferences.appLockBiometricOnly
                  ? l10n.securityBiometric
                  : l10n.securityDevicePasscode
            : l10n.securityOff,
      ),
      _CategoryMeta(
        id: 'data',
        icon: Icons.import_export,
        title: l10n.dataAndBackup,
      ),
      _CategoryMeta(
        id: 'about',
        icon: Icons.info_outline,
        title: l10n.about,
        summary: l10n.installedVersion(nexAppVersion),
        badge: updates?.hasUpdate ?? false,
      ),
    ];
    return {for (final item in items) item.id: item};
  }

  /// Groups only the links, not the settings inside them. Search and
  /// category navigation still build full section definitions on demand.
  List<Widget> _home(BuildContext context, AppLocalizations l10n) {
    final categories = _homeCategories(context, l10n);

    Widget card(List<String> ids, {String? heading}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: NexSpacing.md,
              end: NexSpacing.md,
              top: NexSpacing.sm,
              bottom: NexSpacing.xs,
            ),
            child: Semantics(
              header: true,
              child: Text(
                heading,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
          ),
        _SettingsCard(
          children: [
            for (final id in ids)
              _CategoryRow(
                category: categories[id]!,
                onTap: () => _openCategory(context, categories[id]!),
              ),
          ],
        ),
      ],
    );

    return [
      card(['intelligence']),
      card([
        'appearance',
        'language',
        if (categories.containsKey('widgets')) 'widgets',
        if (categories.containsKey('landscape')) 'landscape',
      ], heading: l10n.settingsPersonalization),
      card([
        'capture',
        'gestures',
        'notifications',
      ], heading: l10n.settingsUsingNex),
      card(['security', 'data'], heading: l10n.settingsPrivacyAndData),
      card(['about']),
    ];
  }
}

/// Sends the user to the OS screen, and says so when there isn't one.
///
/// A row that silently does nothing is worse than a row that is not there;
/// this one is offered on Android and still has to survive a ROM with no
/// activity behind the intent.
Future<void> _openChannel(BuildContext context, String channelId) async {
  final l10n = AppLocalizations.of(context);
  final opened = await NexNotificationSettings.open(channelId);
  if (opened || !context.mounted) return;
  nexShowBanner(
    context,
    message: l10n.notificationSoundUnavailable,
    kind: NexBannerKind.failed,
  );
}

/// What the widget is currently filtered to, in one line.
///
/// Says the filters rather than the screen's name: the row is worth opening
/// when it does not say "Everything", and worth leaving alone when it does.
String _widgetFilterSummary(AppLocalizations l10n, NexPreferences preferences) {
  final types = preferences.widgetTypes;
  final tags = preferences.widgetTags.values.where((n) => n.isNotEmpty);
  final kinds = types.isEmpty
      ? l10n.widgetSettingsEverything
      : types.map((wire) => nexNoteTypeFilterLabel(l10n, wire)).join(', ');
  return tags.isEmpty ? kinds : '$kinds · ${tags.join(', ')}';
}

/// A setting whose few choices are shown in place, not behind a tap.
///
/// For the settings with two or three options that are each worth seeing
/// (a language in its own script, a calendar), a row that opens a sheet hides
/// the choice behind a tap for no gain. The cards are the same
/// [NexChoiceCards] the sheet would show.
class _InlineChoice<T> extends StatelessWidget {
  const _InlineChoice({
    required this.icon,
    required this.title,
    required this.selected,
    required this.choices,
    required this.onSelected,
  });

  final IconData icon;
  final String title;
  final T selected;
  final List<NexChoice<T>> choices;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      start: NexSpacing.md,
      end: NexSpacing.md,
      top: NexSpacing.sm,
      bottom: NexSpacing.md,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _IconTile(icon),
            const SizedBox(width: NexSpacing.md),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.bodyLarge),
            ),
          ],
        ),
        const SizedBox(height: NexSpacing.sm),
        NexChoiceCards<T>(
          selected: selected,
          choices: choices,
          onSelected: onSelected,
        ),
      ],
    ),
  );
}

/// Both row types in this sheet share it, so the rhythm of the whole screen
/// is set here.
///
/// The vertical half is not decoration. With none, every row sat at
/// `ListTile`'s own minimum and the rows ran together — a stack of settings
/// reads as one dense block rather than as separate things you choose between,
/// and the switches made it worse by filling the height they were given.
const _rowPadding = EdgeInsetsDirectional.only(
  start: NexSpacing.md,
  end: NexSpacing.sm,
  top: NexSpacing.sm,
  bottom: NexSpacing.sm,
);

/// One category of settings: its rows, on one card.
///
/// It used to be an accordion — every category on the one page, each
/// opening and closing in place, the open ones remembered. With fourteen
/// rows spread over seven of them it was still a long page, and nobody could
/// see the shape of Settings without opening everything. The front page is
/// now a list of categories, one line each ([_CategoryRow]), and each one
/// opens on its own page ([_SettingsCategoryScreen]); search still finds any
/// row from anywhere.
///
/// [icon], [summary] and [badge] are how the category reads on the front
/// page; the card itself is what its page shows.
class _Section extends StatelessWidget {
  const _Section({
    required this.id,
    required this.icon,
    required this.title,
    required this.children,
    this.summary,
    this.badge = false,
    this.header,
    this.separateCards = false,
  });

  final String id;
  final IconData icon;
  final String title;
  final String? summary;
  final bool badge;
  final List<Widget> children;
  final Widget? header;
  final bool separateCards;

  @override
  Widget build(BuildContext context) => header == null && !separateCards
      ? _SettingsCard(children: children)
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,
            if (separateCards)
              for (final item in children) _SettingsCard(children: [item])
            else
              _SettingsCard(children: children),
          ],
        );
}

/// Rows on a rounded card, with dividers between them.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: NexSurface(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: _dividerIndent,
                  endIndent: NexSpacing.md,
                  color: theme.colorScheme.outlineVariant,
                ),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// A category on the Settings front page.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.onTap});

  final _CategoryMeta category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey('settings-category-${category.id}'),
    child: _Row(
      icon: category.icon,
      title: category.title,
      value: category.summary,
      badge: category.badge,
      trailing: switch (category.id) {
        'landscape' => const LandscapeBetaBadge(),
        _ => null,
      },
      onTap: onTap,
    ),
  );
}

/// One category's own page.
///
/// It asks the sheet for its rows on every rebuild rather than holding the
/// list it was opened with, so a value changed here — or by a picker opened
/// from here — shows at once.
class _SettingsCategoryScreen extends StatelessWidget {
  const _SettingsCategoryScreen({required this.sheet, required this.id});

  final SettingsSheet sheet;
  final String id;

  _Section _section(BuildContext context) => sheet
      ._groups(context, AppLocalizations.of(context))
      .firstWhere((section) => section.id == id);

  @override
  Widget build(BuildContext context) {
    final updates = sheet.updates;
    return ListenableBuilder(
      listenable: Listenable.merge([sheet.preferences, ?updates]),
      builder: (context, _) {
        final section = _section(context);
        return Scaffold(
          appBar: NexAppBar(title: Text(section.title)),
          body: NexScrollFrame(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [section],
            ),
          ),
        );
      },
    );
  }
}

/// Where a divider starts: past the icon tile, level with the row's title.
const _dividerIndent = NexSpacing.md + _iconTileSize + NexSpacing.md;

const _iconTileSize = 36.0;

/// A row's leading mark, on its own rounded ground.
///
/// A bare icon at the start of a row is the Material default and reads as
/// decoration hanging off the text. Sitting each one on a tile of the same
/// size turns the left edge into a column — which is the single change that
/// makes a long settings list scan as a list rather than as paragraphs.
class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.badge = false});

  final IconData icon;

  /// Draws the same dot the settings gear carries — see [_UpdateRow].
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: _iconTileSize,
          height: _iconTileSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(NexRadius.md),
          ),
          child: Icon(icon, size: 20, color: scheme.onSurfaceVariant),
        ),
        if (badge)
          const PositionedDirectional(top: -2, end: -2, child: NexBadgeDot()),
      ],
    );
  }
}

/// One tappable setting: mark, name, current value, chevron.
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.title,
    this.value,
    this.trailing,
    this.badge = false,
    this.onTap,
    this.keywords = '',
    this.enabled = true,
  });

  final IconData icon;
  final String title;

  /// Words Settings search should find this row by, beyond its own — what
  /// the screen it opens contains, in both languages (W6.6).
  final String keywords;

  /// What the setting is currently set to, under its name. Null for the rows
  /// that only open something and have no state to report.
  final String? value;

  /// Replaces the chevron — the sync row puts a button here.
  final Widget? trailing;
  final bool badge;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tile = ListTile(
      enabled: enabled,
      contentPadding: _rowPadding,
      leading: _IconTile(icon, badge: badge),
      title: Text(title),
      subtitle: value == null ? null : Text(value!),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      // Here rather than at each call site: every row in this screen goes
      // through this widget, and Settings was the one surface the Haptics
      // switch could not be felt on — including on the switch itself.
      onTap: !enabled || onTap == null
          ? null
          : () {
              nexTick();
              onTap!();
            },
    );
    return enabled ? tile : Opacity(opacity: 0.5, child: tile);
  }
}

/// One setting that is simply on or off.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final callback = onChanged;
    final tile = NexSwitchTile(
      contentPadding: _rowPadding,
      secondary: _IconTile(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      value: value,
      // A bump, not a tick: a switch is a thing changing state, not a
      // selection moving across a set of options.
      onChanged: callback == null
          ? null
          : (next) {
              nexBump();
              callback(next);
            },
    );
    return callback == null ? Opacity(opacity: 0.6, child: tile) : tile;
  }
}

/// Reads another app's export into the library.
///
/// Lives beside Backup rather than in a screen of its own: an import is the
/// same kind of act as a restore — a file goes in, notes come out — and a
/// second screen for one button would be furniture.
///
/// Stateful only to hold "a file is being read". The read itself happens in
/// the database isolate, which is why this can be a row rather than a progress
/// screen: a Takeout export of years of notes does not block the frame.
class _ImportRow extends StatefulWidget {
  const _ImportRow({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<_ImportRow> createState() => _ImportRowState();
}

class _ImportRowState extends State<_ImportRow> {
  bool _running = false;

  Future<void> _import() async {
    if (_running) return;
    final picked = await nexPickAttachment(context);
    if (picked == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final host = NexBannerHost.of(context);
    setState(() => _running = true);
    int count;
    var tooManyTags = false;
    try {
      count = await widget.services.importNotes(picked.path);
    } catch (error) {
      // The worker preserves this stable marker in its error description.
      // A valid export with extra tags should never look like corrupt input.
      tooManyTags = error.toString().contains('NEX_IMPORT_TAG_LIMIT');
      count = -1;
    }
    if (mounted) setState(() => _running = false);
    if (count > 0) {
      unawaited(widget.services.refreshTimeline());
      nexBump();
    }
    if (!mounted) return;
    host?.show(
      message: tooManyTags
          ? (Localizations.localeOf(context).languageCode == 'fa'
                ? 'این فایل یادداشتی با بیش از ۳ تگ دارد. هیچ یادداشتی وارد نشد؛ تگ‌های اضافی را در فایل مبدأ اصلاح کنید.'
                : 'An imported note has over 3 tags. Nothing was imported; adjust the source and retry.')
          : count < 0
          ? l10n.foreignImportUnreadable
          : l10n.foreignImportDone(count),
      kind: count < 0 ? NexBannerKind.failed : NexBannerKind.done,
      haptics: widget.preferences.haptics,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Row(
      icon: Icons.download_outlined,
      title: l10n.foreignImportTitle,
      value: _running ? l10n.foreignImportWorking : l10n.foreignImportSubtitle,
      trailing: _running
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
      onTap: _running ? null : () => unawaited(_import()),
    );
  }
}

/// The update row, with the same dot the settings icon carries.
///
/// Two dots for one fact, deliberately: the icon says "there is something in
/// settings", and this says which thing. Without the second one the user opens
/// settings and has to hunt.
class _UpdateRow extends StatelessWidget {
  const _UpdateRow({required this.updates, required this.preferences});

  final UpdateService? updates;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = updates;
    Widget row({required bool waiting, String? version, bool ready = false}) =>
        _Row(
          icon: Icons.system_update_outlined,
          badge: waiting,
          title: l10n.checkForUpdate,
          value: switch ((waiting, version)) {
            // Saying it is already downloaded is the point of downloading it
            // early: the next tap is an install, not a wait.
            (true, final v?) when ready =>
              '${l10n.updateAvailable(v)} · ${l10n.updateReady}',
            (true, final v?) => l10n.updateAvailable(v),
            _ => l10n.installedVersion(nexAppVersion),
          },
          onTap: () => UpdateSheet.show(
            context,
            haptics: preferences.haptics,
            service: service,
          ),
        );

    if (service == null) return row(waiting: false);
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) => row(
        waiting: service.hasUpdate,
        version: service.available?.version.toString(),
        ready: service.downloaded != null,
      ),
    );
  }
}
