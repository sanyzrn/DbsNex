import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import 'profile_constellation.dart';

/// How old someone born on [birthday] is on [today], and how many days until
/// they turn a year older.
///
/// By the calendar they read dates in: a Persian birthday comes round on its
/// Persian day, which drifts a day either way against the Gregorian one. A
/// birthday on a day the year does not have — 29 February, 30 Esfand — falls
/// on the month's last day instead.
({int age, int daysUntil}) profileBirthdayInfo(
  DateTime birthday,
  DateTime today, {
  required bool solar,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final ({int year, int month, int day}) born;
  final int thisYear;
  final DateTime Function(int year) on;
  if (solar && birthday.year >= 561 && day.year <= 3797) {
    born = nexPersianDate(birthday);
    thisYear = nexPersianDate(day).year;
    on = (year) => nexGregorianDate(
      year,
      born.month,
      math.min(born.day, nexPersianMonthDays(year, born.month)),
    );
  } else {
    born = (year: birthday.year, month: birthday.month, day: birthday.day);
    thisYear = day.year;
    on = (year) => DateTime(
      year,
      born.month,
      math.min(born.day, DateTime(year, born.month + 1, 0).day),
    );
  }
  var year = thisYear;
  var next = on(year);
  if (next.isBefore(day)) next = on(++year);
  // Counted between UTC dates, so a clock change on the way does not lose a
  // day to a 23-hour difference.
  final days = DateTime.utc(
    next.year,
    next.month,
    next.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  return (age: year - born.year - (days == 0 ? 0 : 1), daysUntil: days);
}

/// "Birthday in 23 days", "tomorrow", or a happy birthday on the day.
String profileBirthdayCountdown(AppLocalizations l10n, int days) =>
    switch (days) {
      0 => l10n.profileBirthdayToday,
      1 => l10n.profileBirthdayTomorrow,
      _ => l10n.profileBirthdayIn(
        nexDigits('$days', persian: l10n.localeName == 'fa'),
      ),
    };

/// The top of the profile: the person as the app sees them.
///
/// The name and bio are drawn from what is being typed below, so the page
/// shows the result while it is being written. Behind them sits a living
/// constellation drawn from the name — see [ProfileConstellation].
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.photo,
    required this.name,
    required this.bio,
    required this.birthdayLine,
    required this.onPhoto,
    this.birthdayColor,
    this.editProfile = false,
    this.footer,
  });

  final File? photo;
  final String name;
  final String bio;

  /// The countdown to the next birthday, or null when none is set.
  final String? birthdayLine;

  final Color? birthdayColor;

  /// Opens the photo choices.
  final VoidCallback onPhoto;

  /// In Settings, the avatar opens the existing profile rather than
  /// opening the photo chooser on the wrong screen.
  final bool editProfile;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ink = scheme.onPrimaryContainer;
    final trimmed = name.trim();
    final nameLabel = Text(
      trimmed.isEmpty ? l10n.yourName : trimmed,
      textAlign: TextAlign.center,
      textDirection: nexDirectionOf(trimmed),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.headlineSmall?.copyWith(
        color: editProfile
            ? scheme.onSurface
            : trimmed.isEmpty
            ? ink.withValues(alpha: 0.6)
            : ink,
        fontWeight: FontWeight.w600,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(NexRadius.xl),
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
                child: ProfileConstellation(name: trimmed, color: ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.lg,
                NexSpacing.xl,
                NexSpacing.lg,
                NexSpacing.lg,
              ),
              child: Column(
                children: [
                  ProfileAvatar(
                    photo: photo,
                    name: trimmed,
                    tooltip: editProfile
                        ? l10n.profileOpenHint
                        : l10n.profileChangePhoto,
                    badge: editProfile
                        ? Icons.edit_outlined
                        : Icons.photo_camera_outlined,
                    onTap: onPhoto,
                  ),
                  const SizedBox(height: NexSpacing.md),
                  if (editProfile)
                    DecoratedBox(
                      // The moving constellation stays behind the card, not
                      // behind the name, where it can lower text contrast.
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(NexRadius.xl),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.md,
                          vertical: NexSpacing.sm,
                        ),
                        child: nameLabel,
                      ),
                    )
                  else
                    nameLabel,
                  if (bio.trim().isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.xs),
                    Text(
                      bio.trim(),
                      textAlign: TextAlign.center,
                      textDirection: nexDominantDirectionOf(bio),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: ink.withValues(alpha: 0.85),
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (birthdayLine case final line?) ...[
                    const SizedBox(height: NexSpacing.sm),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(NexRadius.xl),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.md,
                          vertical: NexSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cake_outlined,
                              size: 16,
                              color: birthdayColor ?? ink,
                            ),
                            const SizedBox(width: NexSpacing.xs),
                            Flexible(
                              child: Text(
                                line,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: birthdayColor ?? ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (footer case final content?) ...[
                    const SizedBox(height: NexSpacing.md),
                    content,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture, or the name's initials, on a ring the colour of the page —
/// with a camera badge saying it can be changed. The whole of it is the
/// button, and nothing outside it is.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.photo,
    required this.name,
    this.tooltip,
    this.badge,
    this.onTap,
    this.size = 112,
    this.ring,
  });

  final File? photo;
  final String name;
  final String? tooltip;
  final IconData? badge;
  final VoidCallback? onTap;
  final double size;
  final BorderSide? ring;

  String get _initials {
    final words = name
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';
    final first = words.first.characters.first;
    return words.length == 1 ? first : '$first‌${words.last.characters.first}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photo = this.photo;
    final initials = _initials;
    final avatar = SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: Material(
              shape: CircleBorder(
                side: ring ?? BorderSide(color: scheme.surface, width: 4),
              ),
              color: scheme.secondaryContainer,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: photo != null
                    ? Image.file(
                        photo,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        // The picture is picked at up to 1600px square;
                        // decoded at the circle's own size it is a
                        // texture of this box rather than ~10MB of
                        // memory for a 112px circle.
                        cacheWidth:
                            (size * MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      )
                    : Center(
                        child: initials.isEmpty
                            ? Icon(
                                Icons.person_outline,
                                size: size < 64 ? 24 : 48,
                                color: scheme.onSecondaryContainer,
                              )
                            : Text(
                                initials,
                                style:
                                    (size < 64
                                            ? theme.textTheme.labelLarge
                                            : theme.textTheme.headlineMedium)
                                        ?.copyWith(
                                          color: scheme.onSecondaryContainer,
                                          fontWeight: FontWeight.w600,
                                        ),
                              ),
                      ),
              ),
            ),
          ),
          if (badge != null)
            PositionedDirectional(
              end: 2,
              bottom: 2,
              child: IgnorePointer(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.primary,
                    border: Border.all(color: scheme.surface, width: 3),
                  ),
                  child: Icon(badge, size: 16, color: scheme.onPrimary),
                ),
              ),
            ),
        ],
      ),
    );
    if (tooltip case final label?) {
      return Tooltip(
        message: label,
        child: Semantics(button: true, label: label, child: avatar),
      );
    }
    return avatar;
  }
}
