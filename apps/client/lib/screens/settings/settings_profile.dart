part of '../settings_sheet.dart';

/// Reuses the profile's own header and opens the same profile page.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  void _open(BuildContext context, {bool portrait = false}) {
    unawaited(
      Navigator.push(
        context,
        NexPageRoute<void>(
          builder: (_) => ProfileScreen(
            services: services,
            preferences: preferences,
            openPortrait: portrait,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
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
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: ProfileHeader(
            name: preferences.displayName ?? '',
            bio: preferences.profileBio,
            photo: resolveProfilePhoto(
              services.mediaDir,
              preferences.profilePhotoPath,
            ),
            birthdayLine: birthday == null
                ? null
                : profileBirthdayCountdown(
                    l10n,
                    profileBirthdayInfo(
                      birthday,
                      DateTime.now(),
                      solar: preferences.solarCalendar,
                    ).daysUntil,
                  ),
            birthdayColor:
                const {
                  'classic',
                  'graphite',
                }.contains(preferences.effectiveThemePreset)
                ? theme.colorScheme.onSurface
                : null,
            editProfile: true,
            onPhoto: () => _open(context),
            footer: summary.isEmpty
                ? null
                : NexSurface(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(NexRadius.lg),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      key: const ValueKey('settings-portrait-preview'),
                      leading: const Icon(Icons.auto_awesome_outlined),
                      title: Text(l10n.portraitTitle),
                      subtitle: NexTextSurface(summary, maxLines: 2),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(context, portrait: true),
                    ),
                  ),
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
