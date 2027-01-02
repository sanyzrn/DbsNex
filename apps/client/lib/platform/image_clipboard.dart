import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:win32/win32.dart';

const imagePasteTypes = [
  'image/png',
  'image/jpeg',
  'image/webp',
  'image/gif',
  'image/bmp',
];
const maxPasteBytes = 12 * 1024 * 1024;

final _png = using(
  (arena) => RegisterClipboardFormat(arena.pcwstr('PNG')).value,
);

@visibleForTesting
KeyboardInsertedContent? Function()? desktopPasteReader;

Iterable<int> get _formats sync* {
  if (_png != 0) yield _png;
  yield CF_DIBV5;
  yield CF_DIB;
}

bool _available(int format) => IsClipboardFormatAvailable(format).value;
bool get hasDesktopImage =>
    desktopPasteReader != null ||
    (Platform.isWindows && _formats.any(_available));

Uint8List? _copyClipboardImage(int format) {
  final handle = HGLOBAL(GetClipboardData(format).value);
  if (handle.address == 0) return null;
  final size = GlobalSize(handle).value;
  if (size <= 0 || size > maxPasteBytes) return null;
  final data = GlobalLock(handle).value;
  if (data.address == 0) return null;
  try {
    final view = data.cast<Uint8>().asTypedList(size);
    if (format == _png) return Uint8List.fromList(view);
    return bitmapFromDib(view, requireV5: format == CF_DIBV5);
  } finally {
    GlobalUnlock(handle);
  }
}

/// Only open the clipboard for an explicit Paste. Copy under the lock, then
/// release both handles before decoding, displaying or saving anything.
bool pasteDesktopImage(ValueChanged<KeyboardInsertedContent>? receive) {
  if (receive == null || !hasDesktopImage) return false;
  if (desktopPasteReader case final reader?) {
    final image = reader();
    if (image == null) return false;
    receive(image);
    return true;
  }
  var png = false;
  Uint8List? bytes;
  if (OpenClipboard(null).value) {
    try {
      for (final format in _formats.where(_available)) {
        bytes = _copyClipboardImage(format);
        if (bytes != null) {
          png = format == _png;
          break;
        }
      }
    } finally {
      CloseClipboard();
    }
  }
  receive(
    KeyboardInsertedContent(
      mimeType: png ? 'image/png' : 'image/bmp',
      uri: '',
      data: bytes,
    ),
  );
  return true;
}

/// CF_DIB has a BITMAPINFOHEADER and padded scan lines, without the
/// 14-byte BITMAPFILEHEADER needed by Flutter's BMP decoder.
Uint8List? bitmapFromDib(Uint8List dib, {bool requireV5 = false}) {
  if (dib.length < 40 || dib.length + 14 > maxPasteBytes) return null;
  final d = ByteData.sublistView(dib);
  final header = d.getUint32(0, Endian.little);
  if (header > dib.length || (requireV5 && header != 124)) return null;
  if (header == 124) {
    // A V5 profile may refer to a local or network file, or precede the
    // pixels in a packed DIB. Never pass one to the platform decoder.
    final colorSpace = d.getUint32(56, Endian.little);
    if (colorSpace == 0x4c494e4b ||
        colorSpace == 0x4d424544 ||
        d.getUint32(112, Endian.little) != 0 ||
        d.getUint32(116, Endian.little) != 0) {
      return null;
    }
  }
  final width = d.getInt32(4, Endian.little);
  final height = d.getInt32(8, Endian.little).abs();
  final bits = d.getUint16(14, Endian.little);
  final compression = d.getUint32(16, Endian.little);
  if (![40, 108, 124].contains(header) ||
      width <= 0 ||
      width > 16384 ||
      height == 0 ||
      height > 16384 ||
      ![24, 32].contains(bits) ||
      ![0, 3].contains(compression) ||
      d.getUint16(12, Endian.little) != 1) {
    return null;
  }
  final pixels =
      header +
      (header == 40 && compression == 3 ? 12 : 0) +
      d.getUint32(32, Endian.little) * 4;
  final end = pixels + ((width * bits + 31) ~/ 32) * 4 * height;
  if (end > dib.length) return null;
  // GlobalSize may include allocator padding past the last scan line.
  final file = Uint8List(end + 14)..setRange(14, end + 14, dib);
  ByteData.sublistView(file)
    ..setUint16(0, 0x424d)
    ..setUint32(2, file.length, Endian.little)
    ..setUint32(10, 14 + pixels, Endian.little);
  return file;
}
