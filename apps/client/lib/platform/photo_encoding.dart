import 'dart:typed_data';

import 'package:image/image.dart' as img;

String photoExtension(Uint8List bytes) =>
    bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8 ? '.jpg' : '.png';

bool _isJpeg(Uint8List bytes) =>
    bytes.length > 2 && bytes[0] == 0xff && bytes[1] == 0xd8;

/// Export directly from the original pixels. Only recovery of an annotation
/// draft from before this editor needs the previous byte-for-byte JPEG path.
Uint8List cropPhoto(
  Uint8List bytes, {
  required int turns,
  required bool flip,
  required int x,
  required int y,
  required int width,
  required int height,
  bool legacy = false,
}) {
  final jpeg = _isJpeg(bytes);
  final quarterTurns = ((turns % 4) + 4) % 4;
  final source = legacy && jpeg
      ? transformPhoto((
          bytes: uprightPhoto(bytes),
          turns: quarterTurns,
          flip: flip,
        ))
      : bytes;
  final decoded = img.decodeImage(source);
  if (decoded == null) throw const FormatException('Unsupported image');
  final orientation = decoded.exif.imageIfd.orientation;
  final image = !legacy && orientation != null && orientation != 1
      ? img.bakeOrientation(decoded)
      : decoded;
  final img.Image crop;
  if (!legacy || !jpeg) {
    // Inverse-map the crop rectangle into pre-flip / pre-rotate coordinates so
    // we crop first and rotate/flip only the smaller kept region.
    final origW = image.width;
    final origH = image.height;
    final outW = quarterTurns.isOdd ? origH : origW;
    final outH = quarterTurns.isOdd ? origW : origH;
    final cx = x.clamp(0, outW - 1);
    final cy = y.clamp(0, outH - 1);
    final cw = width.clamp(1, outW - cx);
    final ch = height.clamp(1, outH - cy);
    final int u0;
    final int v0;
    final int uw;
    final int vh;
    switch (quarterTurns) {
      case 1:
        u0 = cy;
        v0 = origH - cx - cw;
        uw = ch;
        vh = cw;
      case 2:
        u0 = origW - cx - cw;
        v0 = origH - cy - ch;
        uw = cw;
        vh = ch;
      case 3:
        u0 = origW - cy - ch;
        v0 = cx;
        uw = ch;
        vh = cw;
      default:
        u0 = cx;
        v0 = cy;
        uw = cw;
        vh = ch;
    }
    final x0 = (flip ? origW - u0 - uw : u0).clamp(0, origW - 1);
    final y0 = v0.clamp(0, origH - 1);
    final clampedW = uw.clamp(1, origW - x0);
    final clampedH = vh.clamp(1, origH - y0);
    var region = img.copyCrop(
      image,
      x: x0,
      y: y0,
      width: clampedW,
      height: clampedH,
    );
    if (flip) region = img.flipHorizontal(region);
    if (quarterTurns != 0) {
      region = img.copyRotate(region, angle: 90 * quarterTurns);
    }
    crop = region;
  } else {
    // Legacy JPEG path already transformed `source` above.
    final cropX = x.clamp(0, image.width - 1);
    final cropY = y.clamp(0, image.height - 1);
    final cropWidth = width.clamp(1, image.width - cropX);
    final cropHeight = height.clamp(1, image.height - cropY);
    crop = img.copyCrop(
      image,
      x: cropX,
      y: cropY,
      width: cropWidth,
      height: cropHeight,
    );
  }
  return jpeg
      ? img.encodeJpg(crop, quality: legacy ? 100 : 95)
      : img.encodePng(crop);
}

Uint8List encodeAnnotatedJpeg(
  ({Uint8List rgba, int width, int height}) input,
) => img.encodeJpg(
  img.Image.fromBytes(
    width: input.width,
    height: input.height,
    bytes: input.rgba.buffer,
    bytesOffset: input.rgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  ),
  quality: 95,
);

/// Whether [bytes] is a JPEG whose tag says to turn or mirror it — read
/// from the header alone, so it is cheap enough to ask on the UI thread.
bool photoNeedsUpright(Uint8List bytes) {
  if (!_isJpeg(bytes)) return false;
  try {
    final orientation = img.decodeJpgExif(bytes)?.imageIfd.orientation;
    return orientation != null && orientation != 1;
  } catch (_) {
    return false;
  }
}

/// [bytes] turned the way the photo is meant to be seen.
///
/// Cameras save a photo the way the sensor lay and add a tag saying how to
/// turn it. Every viewer honours the tag, so the preview was upright — and
/// the cropper did not: it reads the tag from the wrong place in the file,
/// so a photo held upright opened on its side there, and the crop came back
/// sideways. Turned here once, before the editor sees it, the tag no longer
/// matters. A photo with no tag, or that is not a JPEG, comes back as it is.
Uint8List uprightPhoto(Uint8List bytes) {
  if (!photoNeedsUpright(bytes)) return bytes;
  final decoded = img.decodeJpg(bytes);
  if (decoded == null) return bytes;
  final upright = img.bakeOrientation(decoded);
  return Uint8List.fromList(img.encodeJpg(upright, quality: 95));
}

/// [input.bytes] mirrored and then turned [input.turns] quarter turns
/// clockwise — always from the same picture, so turning it four times costs
/// one re-encoding, not four. A JPEG stays a JPEG (a PNG of a camera photo is
/// several times the size and slow to write); anything else becomes a PNG.
Uint8List transformPhoto(({Uint8List bytes, int turns, bool flip}) input) {
  final turns = input.turns % 4;
  if (turns == 0 && !input.flip) return input.bytes;
  final decoded = img.decodeImage(input.bytes);
  if (decoded == null) throw const FormatException('Unsupported image');
  var out = input.flip ? img.flipHorizontal(decoded) : decoded;
  if (turns != 0) out = img.copyRotate(out, angle: 90 * turns);
  return _isJpeg(input.bytes)
      ? Uint8List.fromList(img.encodeJpg(out, quality: 95))
      : Uint8List.fromList(img.encodePng(out));
}
