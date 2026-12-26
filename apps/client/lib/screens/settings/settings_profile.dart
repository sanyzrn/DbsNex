part of '../settings_sheet.dart';

const _settingsAvatarSize = 72.0;
const _settingsPinnedAvatarSize = 48.0;
const _settingsCardInset = NexSpacing.md;

class _SettingsLanding extends StatefulWidget {
  const _SettingsLanding({
    required this.sheet,
    required this.query,
    required this.field,
  });

  final SettingsSheet sheet;
  final String query;
  final Widget field;

  @override
  State<_SettingsLanding> createState() => _SettingsLandingState();
}

class _SettingsLandingState extends State<_SettingsLanding> {
  final _homeScroll = ScrollController(keepScrollOffset: false);
  late Listenable _listenable = _buildListenable();

  Listenable _buildListenable() =>
      Listenable.merge([widget.sheet.preferences, ?widget.sheet.updates]);

  @override
  void didUpdateWidget(covariant _SettingsLanding oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.sheet.preferences, widget.sheet.preferences) ||
        !identical(oldWidget.sheet.updates, widget.sheet.updates)) {
      _listenable = _buildListenable();
    }
  }

  @override
  void dispose() {
    _homeScroll.dispose();
    super.dispose();
  }

  void _openProfile({bool portrait = false}) {
    unawaited(
      Navigator.push(
        context,
        NexPageRoute<void>(
          builder: (_) => ProfileScreen(
            services: widget.sheet.services,
            preferences: widget.sheet.preferences,
            openPortrait: portrait,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sheet = widget.sheet;
    final preferences = sheet.preferences;
    final home = widget.query.isEmpty;
    return Stack(
      children: [
        Scaffold(
          appBar: NexAppBar(title: Text(l10n.settings)),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: _listenable,
                  builder: (context, _) => NexScrollFrame(
                    cardInset: _settingsCardInset,
                    child: ListView(
                      key: ValueKey(
                        home ? 'settings-home' : 'settings-results',
                      ),
                      controller: home ? _homeScroll : null,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(
                        _settingsCardInset,
                        NexSpacing.sm,
                        _settingsCardInset,
                        NexSpacing.sm,
                      ),
                      children: home
                          ? [
                              _ProfileCard(
                                preferences: preferences,
                                onOpen: _openProfile,
                                onPortrait: () => _openProfile(portrait: true),
                              ),
                              ...sheet._home(context, l10n),
                            ]
                          : sheet._matching(context, l10n, widget.query),
                    ),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                minimum: EdgeInsets.only(
                  bottom: math.max(
                    0.0,
                    nexBottomGestureStrip(context) -
                        MediaQuery.viewInsetsOf(context).bottom,
                  ),
                ),
                child: widget.field,
              ),
            ],
          ),
        ),
        if (home)
          ListenableBuilder(
            listenable: preferences,
            builder: (context, _) => _SettingsAvatar(
              scroll: _homeScroll,
              child: ProfileAvatar(
                key: const ValueKey('settings-profile-avatar'),
                photo: resolveProfilePhoto(
                  sheet.services.mediaDir,
                  preferences.profilePhotoPath,
                ),
                name: preferences.displayName?.trim() ?? '',
                size: _settingsAvatarSize,
                tooltip: l10n.profileOpenHint,
                onTap: _openProfile,
              ),
            ),
          ),
      ],
    );
  }
}

/// One avatar throughout the scroll: it leaves its reserved spot in the card
/// and comes to rest at the trailing edge of the existing app bar.
class _SettingsAvatar extends StatelessWidget {
  const _SettingsAvatar({required this.scroll, required this.child});

  final ScrollController scroll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final toolbar =
        Theme.of(context).appBarTheme.toolbarHeight ?? kToolbarHeight;
    final safeTop = MediaQuery.paddingOf(context).top;
    final reduced = MediaQuery.disableAnimationsOf(context);
    const expandedEnd = NexSpacing.md * 2;
    final expandedTop = toolbar + NexSpacing.sm + NexSpacing.md;
    final pinnedTop = (toolbar - _settingsPinnedAvatarSize) / 2;
    return ListenableBuilder(
      listenable: scroll,
      child: child,
      builder: (context, avatar) {
        final offset = scroll.hasClients ? scroll.offset : 0.0;
        final fraction = (offset / (expandedTop - pinnedTop)).clamp(0.0, 1.0);
        final t = reduced ? (fraction >= 1 ? 1.0 : 0.0) : fraction;
        // In reduced motion the photo scrolls out with the card; it snaps
        // to toolbar size instead of continuously moving and resizing.
        final top = reduced && t == 0
            ? expandedTop - offset.clamp(0.0, expandedTop - pinnedTop)
            : expandedTop + (pinnedTop - expandedTop) * t;
        return PositionedDirectional(
          top: safeTop + top,
          end: expandedEnd + (_settingsCardInset - expandedEnd) * t,
          width:
              _settingsAvatarSize +
              (_settingsPinnedAvatarSize - _settingsAvatarSize) * t,
          child: FittedBox(child: avatar),
        );
      },
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.preferences,
    required this.onOpen,
    required this.onPortrait,
  });

  final NexPreferences preferences;
  final VoidCallback onOpen;
  final VoidCallback onPortrait;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = scheme.onPrimaryContainer;
    final name = preferences.displayName?.trim() ?? '';
    final bio = preferences.profileBio.trim();
    final birthday = preferences.profileBirthday;
    final portrait = preferences.profilePortrait;
    final headline = portrait?.headline.trim() ?? '';
    final summary = headline.isNotEmpty
        ? headline
        : portrait?.portrait.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.md),
      child: NexSurface(
        key: const ValueKey('settings-profile-surface'),
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [scheme.primaryContainer, scheme.tertiaryContainer],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: ProfileConstellation(name: name, color: ink),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onOpen,
                  child: Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    name.isEmpty ? l10n.yourName : name,
                                    textDirection: nexDirectionOf(name),
                                    textAlign:
                                        Directionality.of(context) ==
                                            TextDirection.rtl
                                        ? TextAlign.right
                                        : TextAlign.left,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (bio.isNotEmpty) ...[
                                    const SizedBox(height: NexSpacing.xs),
                                    NexTextSurface(
                                      bio,
                                      maxLines: 2,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: ink),
                                    ),
                                  ],
                                  if (birthday != null) ...[
                                    const SizedBox(height: NexSpacing.xs),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.cake_outlined,
                                          size: NexSpacing.md,
                                          color: ink,
                                        ),
                                        const SizedBox(width: NexSpacing.xs),
                                        Flexible(
                                          child: Text(
                                            profileBirthdayCountdown(
                                              l10n,
                                              profileBirthdayInfo(
                                                birthday,
                                                DateTime.now(),
                                                solar:
                                                    preferences.solarCalendar,
                                              ).daysUntil,
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: ink),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(
                              width: _settingsAvatarSize + NexSpacing.md,
                              height: _settingsAvatarSize,
                            ),
                          ],
                        ),
                        if (summary.isNotEmpty) ...[
                          const SizedBox(height: NexSpacing.xs),
                          InkWell(
                            key: const ValueKey('settings-portrait-preview'),
                            onTap: onPortrait,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: NexTextSurface(
                                  summary,
                                  maxLines: 2,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for the name the app greets you by, and stores it.
///
/// Returns whether anything was saved, so a caller that draws the name can
/// repaint. Shared rather than private to the profile card: onboarding asks
/// the same question, and asking it twice in two different dialogs is how the
/// two drift apart.
Future<bool> editDisplayName(
  BuildContext context,
  NexPreferences preferences,
) async {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(text: preferences.displayName ?? '');
  final saved = await nexShowDialog<String>(
    context: context,
    builder: (context) => NexAlertDialog(
      title: Text(l10n.yourName),
      content: NexDialogBody(
        child: NexAutoDirection(
          controller: controller,
          builder: (context, direction) => TextField(
            controller: controller,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: nexReadingMenu,
            textDirection: direction,
            textAlign: TextAlign.start,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: l10n.yourNamePlaceholder),
            onSubmitted: (value) => Navigator.pop(context, value),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(l10n.save),
        ),
      ],
    ),
  );
  controller.dispose();
  if (saved == null) return false;
  await preferences.setDisplayName(saved);
  return true;
}
