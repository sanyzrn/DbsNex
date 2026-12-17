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

/// Whether [path] really decodes as a picture. Used before opening a gallery:
/// a file that exists but is not an image would otherwise open an empty
/// viewer page or an empty frame beside real photos.
Future<bool> _imageFileDecodes(String path) async {
  try {
    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    frame.image.dispose();
    codec.dispose();
    return true;
  } catch (_) {
    return false;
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
