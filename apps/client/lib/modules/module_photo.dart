import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:nex_ui/nex_ui.dart';
import 'package:path_provider/path_provider.dart' show getTemporaryDirectory;

import '../l10n/app_localizations.dart';
import '../platform/export_cache.dart' show discardPickedCopy;
import '../screens/camera_sheet.dart' show nexTakePhoto;
import '../widgets/photo_viewer.dart' show NexPhotoViewer;
import 'nex_module_store.dart';

/// The shared photo path for stored modules: camera or gallery through the
/// module's own media lifecycle, a thumbnail of the real picture behind the
/// reference, and the full-screen viewer. A module only hands it its store,
/// the reference string it keeps, and where to put a new reference back.
@visibleForTesting
Future<XFile?> Function(BuildContext)? nexModuleCameraOverride;

/// The photo behind [reference], or a small placeholder when the file is
/// not on this phone. [size] is its square edge.
class NexModulePhotoThumb extends StatelessWidget {
  const NexModulePhotoThumb({
    super.key,
    required this.store,
    required this.reference,
    this.size = 44,
    this.radius = NexRadius.sm,
  });

  final NexModuleStore store;
  final String reference;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = reference.trim().isEmpty
        ? null
        : store.modulePhotoPath(reference.trim());
    if (path == null) {
      return SizedBox.square(
        dimension: size,
        child: Icon(Icons.broken_image_outlined, color: scheme.outline),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.file(
        File(path),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox.square(
          dimension: size,
          child: Icon(Icons.broken_image_outlined, color: scheme.outline),
        ),
      ),
    );
  }
}

/// Picks a photo (gallery or camera) through [store], or shows and removes
/// the one already attached. Each action carries [fieldKey] in its key so a
/// form with more than one photo field can tell them apart.
class NexModulePhotoField extends StatelessWidget {
  const NexModulePhotoField({
    super.key,
    required this.store,
    required this.reference,
    required this.onChanged,
    this.fieldKey = 'photo',
    this.galleryLabel,
    this.cameraLabel,
    this.removeLabel,
    this.openLabel,
    this.missingLabel,
  });

  final NexModuleStore store;
  final String reference;
  final ValueChanged<String> onChanged;
  final String fieldKey;
  final String? galleryLabel;
  final String? cameraLabel;
  final String? removeLabel;
  final String? openLabel;
  final String? missingLabel;

  Future<void> _pick(BuildContext context, {required bool camera}) async {
    String? picked;
    if (!camera) {
      picked = await store.pickModulePhoto(camera: false);
    } else {
      final shot = await (nexModuleCameraOverride ?? nexTakePhoto)(context);
      if (shot == null) return;
      try {
        picked = await store.saveModulePhoto(shot.path);
      } finally {
        try {
          await discardPickedCopy(shot.path, await getTemporaryDirectory());
        } catch (_) {}
      }
    }
    if (picked != null && context.mounted) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = reference.trim();
    final path = text.isEmpty ? null : store.modulePhotoPath(text);
    if (path != null) {
      return Row(
        key: ValueKey('nex-photo-attached-$fieldKey'),
        children: [
          NexModulePhotoThumb(
            key: ValueKey('nex-photo-thumb-$fieldKey'),
            store: store,
            reference: text,
            size: 48,
          ),
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          IconButton(
            key: ValueKey('nex-photo-open-$fieldKey'),
            tooltip: openLabel ?? l10n.photo,
            onPressed: () => Navigator.of(context).push(
              NexPageRoute<void>(builder: (_) => NexPhotoViewer.file(path)),
            ),
            icon: const Icon(Icons.open_in_new_outlined),
          ),
          IconButton(
            key: ValueKey('nex-photo-remove-$fieldKey'),
            tooltip: removeLabel ?? l10n.delete,
            onPressed: () => onChanged(''),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: NexSpacing.sm,
          runSpacing: NexSpacing.xs,
          children: [
            ActionChip(
              key: ValueKey('nex-photo-gallery-$fieldKey'),
              avatar: const Icon(Icons.photo_library_outlined, size: 18),
              label: Text(galleryLabel ?? l10n.gallery),
              onPressed: () => _pick(context, camera: false),
            ),
            if (store.hasCamera)
              ActionChip(
                key: ValueKey('nex-photo-camera-$fieldKey'),
                avatar: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(cameraLabel ?? l10n.camera),
                onPressed: () => _pick(context, camera: true),
              ),
          ],
        ),
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    missingLabel ?? text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                TextButton(
                  key: ValueKey('nex-photo-remove-$fieldKey'),
                  onPressed: () => onChanged(''),
                  child: Text(removeLabel ?? l10n.delete),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
