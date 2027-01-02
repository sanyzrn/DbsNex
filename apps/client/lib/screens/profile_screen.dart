import '../platform/crash_reporter.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../platform/profile_photo.dart';
import '../platform/photo_encoding.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/draft_guard.dart';
import '../widgets/nex_time_picker.dart';
import '../platform/display_date.dart';
import '../widgets/nex_text_field.dart';
import 'camera_sheet.dart';
import 'profile/profile_photo_editor.dart';
import 'profile/profile_header.dart';
import 'profile/profile_portrait.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.services,
    required this.preferences,
    this.openPortrait = false,
  });

  final NexServices services;
  final NexPreferences preferences;
  final bool openPortrait;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with NexDraftGuard<ProfileScreen> {
  @override
  bool get hasUnsavedChanges =>
      _name.text != (widget.preferences.displayName ?? '') ||
      _bio.text != widget.preferences.profileBio ||
      _birthday != widget.preferences.profileBirthday;
  @override
  void discardDraft() => widget.preferences.editorDrafts?.clear('profile');
  String _lastName = '';
  String _lastBio = '';
  DateTime? _lastBirthday;

  void _snapshot() {
    if (_name.text == _lastName &&
        _bio.text == _lastBio &&
        _birthday == _lastBirthday) {
      return;
    }
    _lastName = _name.text;
    _lastBio = _bio.text;
    _lastBirthday = _birthday;
    widget.preferences.editorDrafts?.writeSoon('profile', {
      'name': _name.text,
      'bio': _bio.text,
      'birthday': _birthday?.toIso8601String(),
    });
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final draft = widget.preferences.editorDrafts?.read('profile');
    if (draft != null) {
      _name.text = draft['name'] as String? ?? _name.text;
      _bio.text = draft['bio'] as String? ?? _bio.text;
      _birthday = DateTime.tryParse(draft['birthday'] as String? ?? '');
    }
    _lastName = _name.text;
    _lastBio = _bio.text;
    _lastBirthday = _birthday;
    _name.addListener(_snapshot);
    _bio.addListener(_snapshot);
    if (widget.openPortrait) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_portraitAnchor.currentContext case final target?) {
          unawaited(Scrollable.ensureVisible(target));
        }
      });
    }
  }

  late final TextEditingController _name = TextEditingController(
    text: widget.preferences.displayName ?? '',
  );
  late final TextEditingController _bio = TextEditingController(
    text: widget.preferences.profileBio,
  );
  late DateTime? _birthday = widget.preferences.profileBirthday;
  bool _saving = false;
  final _portraitAnchor = GlobalKey();

  @override
  void dispose() {
    _name.removeListener(_snapshot);
    _bio.removeListener(_snapshot);
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  /// The choices behind the picture: a new one from the gallery or the
  /// camera, or none. Removing used to be a full-width text button under the
  /// picture, so a tap anywhere along that line took the photo away; it now
  /// sits here, one deliberate step from the page.
  Future<void> _choosePhoto(bool hasPhoto) async {
    final l10n = AppLocalizations.of(context);
    final error = Theme.of(context).colorScheme.error;
    final choice = await nexShowSheet<String>(
      context: context,
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.lg,
                0,
                NexSpacing.lg,
                NexSpacing.sm,
              ),
              child: Text(
                l10n.profilePhotoTitle,
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
            ),
            ListTile(
              key: const ValueKey('profile-photo-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.profilePhotoGallery),
              onTap: () => Navigator.pop(sheet, 'gallery'),
            ),
            ListTile(
              key: const ValueKey('profile-photo-camera'),
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(l10n.profilePhotoCamera),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
            if (hasPhoto)
              ListTile(
                key: const ValueKey('profile-photo-remove'),
                leading: Icon(Icons.delete_outline, color: error),
                title: Text(
                  l10n.profileRemovePhoto,
                  style: TextStyle(color: error),
                ),
                onTap: () => Navigator.pop(sheet, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'remove') return _removePhoto();
    String? target;
    try {
      final picked = await (choice == 'camera'
          ? nexTakePhoto(context)
          : ImagePicker().pickImage(
              source: ImageSource.gallery,
              imageQuality: 90,
              maxWidth: 1600,
            ));
      if (!mounted || picked == null) return;
      final original = await picked.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.of(context).push<Uint8List>(
        NexPageRoute(
          swipeBackEnabled: false,
          builder: (_) => ProfilePhotoEditor(image: original),
        ),
      );
      if (!mounted || cropped == null) return;
      final directory = Directory(p.join(widget.services.mediaDir, 'profile'));
      await directory.create(recursive: true);
      target = nextProfilePhotoPath(
        widget.services.mediaDir,
        photoExtension(cropped),
      );
      await File(target).writeAsBytes(cropped);
      nexInvalidateProfilePhotoCache();
      await widget.preferences.setProfilePhotoPath(target);
      if (mounted) setState(() {});
      // Only a confirmed crop replaces the local avatar.
      _forgetPhotos(except: target);
    } catch (error) {
      final failedTarget = target;
      if (failedTarget != null &&
          widget.preferences.profilePhotoPath != failedTarget) {
        try {
          await File(failedTarget).delete();
        } on FileSystemException {
          // A write that never created a file has nothing to clean up.
        }
      }
      unawaited(NexCrashLog.handled('profile.photo', error));
      if (!mounted) return;
      nexShowBanner(
        context,
        message: AppLocalizations.of(context).profilePhotoFailed,
        kind: NexBannerKind.failed,
      );
    }
  }

  Future<void> _removePhoto() async {
    // Every picture, not only the current one: recovery finds any avatar
    // left in the folder, so one left behind would appear to come back.
    // Synchronously, before the next frame, so the removed picture is gone
    // the moment the button is pressed.
    _forgetPhotos();
    await widget.preferences.setProfilePhotoPath(null);
    if (mounted) setState(() {});
  }

  /// Deletes the kept pictures, but [except], and drops them from the image
  /// cache so nothing on screen can keep drawing one.
  void _forgetPhotos({String? except}) {
    nexInvalidateProfilePhotoCache();
    for (final file in profilePhotoFiles(widget.services.mediaDir)) {
      if (file.path == except) continue;
      unawaited(FileImage(file).evict());
      try {
        file.deleteSync();
      } catch (_) {
        // A file already gone is the outcome wanted.
      }
    }
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await nexPickDate(
      context,
      solar: widget.preferences.solarCalendar,
      initial: _birthday ?? DateTime(now.year - 25),
      first: DateTime(1900),
      last: now,
    );
    if (picked != null && mounted) {
      _birthday = picked;
      _snapshot();
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.preferences.setDisplayName(_name.text);
      await widget.preferences.setProfileBio(_bio.text);
      await widget.preferences.setProfileBirthday(_birthday);
      widget.preferences.editorDrafts?.clear('profile');
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final photoFile = resolveProfilePhoto(
      widget.services.mediaDir,
      widget.preferences.profilePhotoPath,
    );
    final hasPhoto = photoFile != null;
    final persian = l10n.localeName == 'fa';
    final birthday = _birthday == null
        ? null
        : profileBirthdayInfo(
            _birthday!,
            DateTime.now(),
            solar: widget.preferences.solarCalendar,
          );
    return guardDraft(
      Scaffold(
        appBar: NexAppBar(
          title: Text(l10n.profileTitle),
          actions: [
            if (hasUnsavedChanges || _saving)
              TextButton(
                key: const ValueKey('profile-save'),
                onPressed: _saving ? null : _save,
                child: Text(l10n.save),
              ),
          ],
        ),
        body: NexScrollFrame(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.lg + nexBottomInset(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProfileHeader(
                  photo: photoFile,
                  name: _name.text,
                  birthdayColor:
                      const {
                        'classic',
                        'graphite',
                      }.contains(widget.preferences.effectiveThemePreset)
                      ? Theme.of(context).colorScheme.onSurface
                      : null,
                  birthdayLine: birthday == null
                      ? null
                      : profileBirthdayCountdown(l10n, birthday.daysUntil),
                  onPhoto: () => unawaited(_choosePhoto(hasPhoto)),
                ),
                const SizedBox(height: NexSpacing.lg),
                NexAutoDirection(
                  controller: _name,
                  builder: (context, direction) => TextField(
                    controller: _name,
                    selectionWidthStyle: BoxWidthStyle.tight,
                    contextMenuBuilder: nexReadingMenu,
                    maxLength: 40,
                    textDirection: direction,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: l10n.yourName,
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                _BirthdayRow(
                  text: _birthday == null
                      ? l10n.profileBirthdayEmpty
                      : [
                          nexDisplayDate(
                            _birthday!,
                            solar: widget.preferences.solarCalendar,
                            persian: persian,
                          ),
                          l10n.profileAge(
                            nexDigits('${birthday!.age}', persian: persian),
                          ),
                        ].join(' · '),
                  onTap: _pickBirthday,
                  onClear: _birthday == null
                      ? null
                      : () {
                          _birthday = null;
                          _snapshot();
                        },
                ),
                const SizedBox(height: NexSpacing.lg),
                // No icon in front: beside a box several lines tall it either
                // floats in the middle or has to be pushed up by hand, and the
                // label was never where the icon ended up.
                NexTextField(
                  controller: _bio,
                  maxLength: 300,
                  minLines: 3,
                  maxLines: 6,
                  textInputAction: TextInputAction.newline,
                  decoration: InputDecoration(
                    labelText: l10n.profileBio,
                    hintText: l10n.profileBioHint,
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: NexSpacing.xl),
                ProfilePortrait(
                  key: _portraitAnchor,
                  services: widget.services,
                  preferences: widget.preferences,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The birthday as a card of its own: date and age, the whole row opening the
/// picker, and a clear button once one is set.
class _BirthdayRow extends StatelessWidget {
  const _BirthdayRow({required this.text, required this.onTap, this.onClear});

  final String text;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onClear = this.onClear;
    return NexSurface(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('profile-birthday'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            NexSpacing.md,
            NexSpacing.sm,
            NexSpacing.xs,
            NexSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(NexRadius.md),
                ),
                child: Icon(
                  Icons.cake_outlined,
                  size: 20,
                  color: scheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: NexSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.profileBirthday,
                      style: theme.textTheme.bodyLarge,
                    ),
                    Text(
                      text,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  tooltip: l10n.clear,
                  onPressed: onClear,
                  icon: const Icon(Icons.close),
                )
              else
                const Padding(
                  padding: EdgeInsets.all(NexSpacing.sm),
                  child: Icon(Icons.chevron_right),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
