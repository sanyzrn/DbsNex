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

bool get hasDesktopImage =>
    desktopPasteReader != null ||
    Platform.isWindows &&
        (IsClipboardFormatAvailable(_png).value ||
            IsClipboardFormatAvailable(CF_DIB).value);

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
  final png = IsClipboardFormatAvailable(_png).value;
  Uint8List? bytes;
  if (OpenClipboard(null).value) {
    try {
      final handle = HGLOBAL(GetClipboardData(png ? _png : CF_DIB).value);
      final size = GlobalSize(handle).value;
      if (size > 0 && size <= maxPasteBytes) {
        final data = GlobalLock(handle).value;
        if (data.address != 0) {
          try {
            final view = data.cast<Uint8>().asTypedList(size);
            bytes = png ? Uint8List.fromList(view) : bitmapFromDib(view);
          } finally {
            GlobalUnlock(handle);
          }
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
Uint8List? bitmapFromDib(Uint8List dib) {
  if (dib.length < 40 || dib.length + 14 > maxPasteBytes) return null;
  final d = ByteData.sublistView(dib);
  final header = d.getUint32(0, Endian.little);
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
  if (pixels + ((width * bits + 31) ~/ 32) * 4 * height > dib.length) {
    return null;
  }
  final file = Uint8List(dib.length + 14)..setRange(14, dib.length + 14, dib);
  ByteData.sublistView(file)
    ..setUint16(0, 0x424d)
    ..setUint32(2, file.length, Endian.little)
    ..setUint32(10, 14 + pixels, Endian.little);
  return file;
}
