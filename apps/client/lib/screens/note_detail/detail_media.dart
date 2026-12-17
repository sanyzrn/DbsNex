part of '../note_detail_sheet.dart';

/// An image that arrived as a file rather than through the camera.
///
/// The same picture in the same app looked entirely different depending on
/// which door it came in by: one captured or picked was shown full width and
/// opened into the viewer, and one dropped on the share sheet was a filename
/// and a byte count. Same picture, same gesture, same viewer, either way now.
// Decode to the display width only. Giving both cache dimensions forces an
// exact resize and changes a portrait photo's aspect ratio before BoxFit runs.
// Some widget hosts report zero width while measuring; let Image.file choose
// its own decode size in that case.
int? _imageCacheWidth(BuildContext context) {
  final pixels =
      MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context);
  return pixels >= 1 ? pixels.round() : null;
}

/// Whether [path] starts with a recognized raster image header.
///
/// Checked synchronously on a small prefix before opening the gallery so a
/// corrupt or non-image file is rejected immediately without allocating
/// full-resolution decoded bitmaps for every photo in the gallery.
bool _looksLikeImageFile(String path) {
  RandomAccessFile? file;
  try {
    file = File(path).openSync();
    final header = file.readSync(16);
    if (header.length < 4) return false;
    // JPEG: FF D8 FF
    if (header[0] == 0xFF && header[1] == 0xD8 && header[2] == 0xFF) {
      return true;
    }
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (header.length >= 8 &&
        header[0] == 0x89 &&
        header[1] == 0x50 &&
        header[2] == 0x4E &&
        header[3] == 0x47 &&
        header[4] == 0x0D &&
        header[5] == 0x0A &&
        header[6] == 0x1A &&
        header[7] == 0x0A) {
      return true;
    }
    // GIF: GIF87a / GIF89a
    if (header.length >= 6 &&
        header[0] == 0x47 &&
        header[1] == 0x49 &&
        header[2] == 0x46 &&
        header[3] == 0x38 &&
        (header[4] == 0x37 || header[4] == 0x39) &&
        header[5] == 0x61) {
      return true;
    }
    // WebP: RIFF....WEBP
    if (header.length >= 12 &&
        header[0] == 0x52 &&
        header[1] == 0x49 &&
        header[2] == 0x46 &&
        header[3] == 0x46 &&
        header[8] == 0x57 &&
        header[9] == 0x45 &&
        header[10] == 0x42 &&
        header[11] == 0x50) {
      return true;
    }
    // BMP: BM
    if (header[0] == 0x42 && header[1] == 0x4D) return true;
    // ISO BMFF (HEIC / HEIF / AVIF): ....ftyp
    if (header.length >= 12 &&
        header[4] == 0x66 &&
        header[5] == 0x74 &&
        header[6] == 0x79 &&
        header[7] == 0x70) {
      return true;
    }
    // ICO / CUR
    if (header[0] == 0x00 &&
        header[1] == 0x00 &&
        (header[2] == 0x01 || header[2] == 0x02) &&
        header[3] == 0x00) {
      return true;
    }
    // TIFF (little-endian II*\0 or big-endian MM\0*)
    if ((header[0] == 0x49 &&
            header[1] == 0x49 &&
            header[2] == 0x2A &&
            header[3] == 0x00) ||
        (header[0] == 0x4D &&
            header[1] == 0x4D &&
            header[2] == 0x00 &&
            header[3] == 0x2A)) {
      return true;
    }
    return false;
  } catch (_) {
    return false;
  } finally {
    try {
      file?.closeSync();
    } catch (_) {}
  }
}

/// Decodes a single tiny frame (16px) of [path] to catch files with a valid
/// header but truncated or corrupt image data, without allocating a full-size
/// bitmap or probing sibling photos in the gallery.
Future<bool> _canDecodeImageFile(String path) async {
  if (!_looksLikeImageFile(path)) return false;
  ui.Codec? codec;
  ui.FrameInfo? frame;
  try {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    codec = await ui.instantiateImageCodecFromBuffer(buffer, targetWidth: 16);
    frame = await codec.getNextFrame();
    return frame.image.width > 0 && frame.image.height > 0;
  } catch (_) {
    return false;
  } finally {
    frame?.image.dispose();
    codec?.dispose();
  }
}

class _ImageFileBody extends StatefulWidget {
  const _ImageFileBody({required this.path, this.onTap});

  final String path;

  /// What tapping the picture does. By default it opens the single-photo
  /// viewer; a note with a gallery passes its own opener here so a broken
  /// picture can never reach it.
  final VoidCallback? onTap;

  @override
  State<_ImageFileBody> createState() => _ImageFileBodyState();
}

class _ImageFileBodyState extends State<_ImageFileBody> {
  /// The file would not decode. Kept so the frame can say so in the same
  /// words a photo note uses, instead of drawing nothing and leaving the
  /// "tap to expand" hint over a picture that is not there.
  bool _failed = false;

  @override
  void didUpdateWidget(_ImageFileBody old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) _failed = false;
  }

  void _onDecodeError() {
    if (_failed) return;
    // Reported from the image's own build, so the flag changes after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_failed) setState(() => _failed = true);
    });
  }

  void _openViewer() {
    final onTap = widget.onTap;
    if (onTap != null) {
      onTap();
      return;
    }
    Navigator.of(context).push(
      NexPageRoute<void>(
        builder: (_) => NexPhotoViewer.file(widget.path),
        swipeBackEnabled: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (!File(path).existsSync() || _failed) {
      // A missing picture and a file named `.png` that is not one are said
      // the same way: a plain message, with no zoom hint over nothing and no
      // tap path into an empty viewer. The row above still names the file.
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: SizedBox(
          height: 220,
          child: Center(
            child: Text(
              l10n.mediaUnavailable,
              key: const ValueKey('image-file-unavailable'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: NexSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            key: const ValueKey('image-file-preview'),
            onTap: _openViewer,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(NexRadius.md),
              child: Image.file(
                File(path),
                semanticLabel: l10n.photo,
                fit: BoxFit.contain,
                height: 220,
                width: double.infinity,
                cacheWidth: _imageCacheWidth(context),
                // A file named `.png` that is not one lands here as a decode
                // failure rather than as a crash.
                errorBuilder: (_, _, _) {
                  _onDecodeError();
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(
            l10n.tapToExpand,
            key: const ValueKey('image-file-hint'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
