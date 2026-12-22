part of '../note_detail_sheet.dart';

const _previewHeight = 220.0;

// Bound both dimensions without stretching portrait photos. Width alone
// decodes tall screenshots far beyond the visible preview. The gallery
// still opens the original file.
ImageProvider _previewImage(BuildContext context, String path) {
  final file = FileImage(File(path));
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final width = (MediaQuery.sizeOf(context).width * ratio).round();
  if (width < 1) return file;
  return ResizeImage(
    file,
    width: width,
    height: math.max(1, (_previewHeight * ratio).round()),
    policy: ResizeImagePolicy.fit,
  );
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
  const _ImageFileBody({required this.path, this.exists, this.onTap});

  final String path;

  /// Pre-probed existence from the sheet, avoiding a duplicate `existsSync`
  /// syscall on every build. Null falls back to checking [path].
  final bool? exists;

  /// What tapping the picture does. By default it opens the single-photo
  /// viewer; a note with a gallery passes its own opener here so a broken
  /// picture can never reach it.
  final VoidCallback? onTap;

  @override
  State<_ImageFileBody> createState() => _ImageFileBodyState();
}

class _ImageFileBodyState extends State<_ImageFileBody> {
  /// The file would not decode. Kept so the frame can say so in the same
  /// words a photo note uses, instead of drawing nothing.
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
    Navigator.of(context)
        .push(NexPhotoRoute(builder: (_) => NexPhotoViewer.file(widget.path)));
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.path;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (!(widget.exists ?? File(path).existsSync()) || _failed) {
      // A missing picture and a file named `.png` that is not one are said
      // the same way: a plain message and no tap path into an empty viewer.
      // The row above still names the file.
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: SizedBox(
          height: _previewHeight,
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
      child: GestureDetector(
        key: const ValueKey('image-file-preview'),
        onTap: _openViewer,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(NexRadius.md),
          child: Image(
            image: _previewImage(context, path),
            semanticLabel: l10n.photo,
            fit: BoxFit.contain,
            height: _previewHeight,
            width: double.infinity,
            // A file named `.png` that is not one lands here as a decode
            // failure rather than as a crash.
            errorBuilder: (_, _, _) {
              _onDecodeError();
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
  }
}
