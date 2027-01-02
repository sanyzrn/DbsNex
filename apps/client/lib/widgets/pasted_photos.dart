import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../platform/image_clipboard.dart';
import '../platform/nex_services.dart';
import '../screens/photo_preview_screen.dart';
import 'nex_banner.dart';

typedef PastedPhoto = ({String hash, String mime, Uint8List bytes});

String? _mime(Uint8List data) {
  if (NexFileSignatures.of(data) != NexFileKind.image) return null;
  if (data[0] == 0xff) return 'image/jpeg';
  if (data[0] == 0x89) return 'image/png';
  if (data[0] == 0x47) return 'image/gif';
  if (data[0] == 0x42) return 'image/bmp';
  if (data[0] == 0x52) return 'image/webp';
  return null;
}

Future<PastedPhoto> validatePastedPhoto(KeyboardInsertedContent content) async {
  final bytes = content.data;
  final mime = content.mimeType.toLowerCase();
  if (bytes == null ||
      bytes.isEmpty ||
      bytes.length > maxPasteBytes ||
      !imagePasteTypes.contains(mime) ||
      _mime(bytes) != mime) {
    throw const FormatException();
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 32000000 ||
          descriptor.width > 16384 ||
          descriptor.height > 16384) {
        throw const FormatException();
      }
      final codec = await descriptor.instantiateCodec(
        targetWidth: descriptor.width.clamp(1, 192),
        targetHeight: descriptor.height.clamp(1, 192),
      );
      try {
        (await codec.getNextFrame()).image.dispose();
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
  return (
    hash: bytes.length < 65536
        ? sha256OfBytes(bytes)
        : await compute(sha256OfBytes, bytes),
    mime: mime,
    bytes: bytes,
  );
}

/// A bounded, in-memory queue until Save. Never retain a keyboard URI or
/// attempt to reopen one after Android releases its transient grant.
mixin PastedPhotos<T extends StatefulWidget> on State<T> {
  final _images = <PastedPhoto>[];
  int _reserved = 0;
  int _pending = 0;
  Future<void> _tail = Future.value();
  bool _savingPhotos = false;
  bool get hasPhotos => _images.isNotEmpty || _pending != 0;
  bool get savingPhotos => _savingPhotos;
  bool get acceptingPhotos;
  String? _photoNote;
  final _request = newUuidV7();

  void _reportPhotoError() {
    if (!mounted) return;
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).attachFailed,
      kind: NexBannerKind.failed,
    );
  }

  void pastePhoto(KeyboardInsertedContent content) {
    if (!mounted || !acceptingPhotos || _savingPhotos) return;
    final size = content.data?.length ?? 0;
    if (size == 0 ||
        size > maxPasteBytes ||
        _reserved + size > 32 * 1024 * 1024 ||
        _pending + _images.length >= 12) {
      _reportPhotoError();
      return;
    }
    setState(() {
      _reserved += size;
      _pending++;
    });
    _tail = _tail.then((_) async {
      var kept = false;
      try {
        if (!mounted) return;
        final photo = await validatePastedPhoto(content);
        if (mounted && !_images.any((p) => p.hash == photo.hash)) {
          _images.add(photo);
          kept = true;
        }
      } catch (_) {
        _reportPhotoError();
      } finally {
        if (!kept) _reserved -= size;
        _pending--;
        if (mounted) setState(() {});
      }
    });
  }

  ImageProvider _thumbnail(PastedPhoto photo) =>
      ResizeImage(MemoryImage(photo.bytes), width: 192, height: 128);

  // ResizeImage's cache key holds the full encoded clipboard payload.
  // Evict it on removal, commit and dismissal, even if no file was created.
  void _forget(PastedPhoto photo) {
    _images.remove(photo);
    _reserved -= photo.bytes.length;
    unawaited(_thumbnail(photo).evict());
  }

  @override
  void dispose() {
    for (final image in _images) {
      unawaited(_thumbnail(image).evict());
    }
    super.dispose();
  }

  Widget photoStrip() => TextFieldTapRegion(
    child: SizedBox(
      height: NexSpacing.xl * 2,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final image in _images)
            Stack(
              alignment: AlignmentDirectional.topEnd,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(NexRadius.sm),
                  child: Image(
                    image: _thumbnail(image),
                    width: NexSpacing.xl * 3,
                    height: NexSpacing.xl * 2,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined),
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: AppLocalizations.of(context).attachRemove,
                  icon: const Icon(Icons.close),
                  onPressed: _savingPhotos
                      ? null
                      : () => setState(() => _forget(image)),
                ),
              ],
            ),
          if (_pending > 0) const Center(child: CircularProgressIndicator()),
        ],
      ),
    ),
  );

  Future<bool> savePhotos(
    NexServices services,
    String? id, {
    ValueChanged<String>? committed,
    bool preview = false,
  }) async {
    if (!hasPhotos) return true;
    if (_savingPhotos) return false;
    setState(() => _savingPhotos = true);
    try {
      await _tail;
      if (!mounted || _images.isEmpty) return false;
      id ??= _photoNote;
      final seen = <String?>{};
      if (id != null) {
        seen.add((await services.getById(id))?.mediaHash);
        seen.addAll(
          (await services.attachmentsFor(id)).map((a) => a.mediaHash),
        );
      }
      if (id == null && preview && mounted) {
        final first = _images.first;
        final edited = await Navigator.of(context).push<Uint8List>(
          NexPageRoute(builder: (_) => PhotoPreviewScreen(image: first.bytes)),
        );
        if (edited == null || !mounted) return false;
        if (!identical(edited, first.bytes)) {
          final replacement = await validatePastedPhoto(
            KeyboardInsertedContent(
              mimeType: _mime(edited) ?? '',
              uri: '',
              data: edited,
            ),
          );
          if (_reserved + edited.length - first.bytes.length >
              32 * 1024 * 1024) {
            throw const FormatException('Edited photo exceeds draft limit');
          }
          unawaited(_thumbnail(first).evict());
          _images[0] = replacement;
          _reserved += edited.length - first.bytes.length;
        }
      }
      while (_images.isNotEmpty) {
        final image = _images.first;
        if (seen.add(image.hash)) {
          final ext = image.mime == 'image/jpeg'
              ? 'jpg'
              : image.mime.substring(6);
          final dest = File(
            p.join(
              services.mediaDir,
              '${id == null ? 'photo' : 'attach'}-${newUuidV7()}.$ext',
            ),
          );
          var keep = false;
          try {
            await dest.writeAsBytes(image.bytes, flush: true);
            // Once sent to storage, a failed reply can follow COMMIT. Keep
            // the file until a receipt or attachment lookup resolves this.
            keep = true;
            if (id == null) {
              Note? note;
              try {
                note = await services.worker.captureShared({
                  'requestId': _request,
                  'type': 'shared_photo',
                  'mediaUri': dest.path,
                  'mediaHash': image.hash,
                  'mimeType': image.mime,
                });
              } catch (_) {
                note = await services.worker.capturedFor(_request);
              }
              keep = note?.mediaUri == dest.path;
              if (note == null || note.mediaHash != image.hash) {
                throw StateError('Photo refused');
              }
              id = _photoNote = note.id;
              committed?.call(id);
            } else {
              try {
                final attachment = await services.attachStored(
                  id,
                  mediaUri: dest.path,
                  mediaHash: image.hash,
                  kind: AttachmentKind.photo,
                  mimeType: image.mime,
                  refresh: false,
                );
                keep = attachment?.mediaUri == dest.path;
              } catch (_) {
                keep = (await services.attachmentsFor(id))
                    .any((a) => a.mediaUri == dest.path);
              }
              if (!keep) throw StateError('Attachment refused');
            }
          } finally {
            if (!keep && await dest.exists()) await dest.delete();
          }
        }
        _forget(image);
      }
      try {
        await services.refreshTimeline();
      } catch (_) {}
      return true;
    } catch (_) {
      _reportPhotoError();
      return false;
    } finally {
      _savingPhotos = false;
      if (mounted) setState(() {});
    }
  }
}
