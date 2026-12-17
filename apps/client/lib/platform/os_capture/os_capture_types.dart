part of '../os_capture_bridge.dart';

class PickedOsFile {
  const PickedOsFile({
    required this.path,
    required this.filename,
    this.mimeType,
  });

  final String path;
  final String filename;
  final String? mimeType;
}

/// The optional quick-capture notification, on or off (W5.2).
///
/// Kept natively too, so it survives a reboot with no engine running; this
/// only tells the platform what the setting now is.
class QuickCaptureNotification {
  static const _channel = MethodChannel('nex/os_capture');

  static Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setQuickCaptureNotification', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Tests, and any host without the Android side.
    } on PlatformException {
      // A notification that could not be posted is not worth a crash.
    }
  }
}

/// A refused file, distinct from cancelling the system picker.
class AttachmentSizeException implements Exception {
  const AttachmentSizeException(this.rejection);
  final RejectedShare rejection;
}

extension _OsCaptureStorage on OsCaptureBridge {
  /// Removes the copy the native side left in the cache.
  ///
  /// `copyUri` writes every shared file into `cacheDir/shared` before Dart
  /// ever sees it, and nothing deleted it afterwards — so each share cost
  /// twice what it kept, and the second copy stayed until Android decided to
  /// reclaim the cache. Called once the file is safely in the media
  /// directory, and also when it was refused, which is the case where keeping
  /// it would be pure waste.
  ///
  /// Deliberately silent about failure. This is the copy, never the original:
  /// the app is handed a content URI it cannot write through, so what it
  /// deletes here is always something it made itself. Nothing the person
  /// shared is at risk, and a cache file that will not delete is Android's to
  /// sweep, not a reason to fail a capture that already succeeded.
  Future<void> _discardIncoming(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Left for the OS.
    }
  }

  /// The content hash of the file just written, or a failure.
  ///
  /// Not `?? ''`. The hash is what tells two copies of the same attachment
  /// apart from two different ones, so an empty string is not a missing
  /// value — it is a value that every un-hashable attachment would share,
  /// which is the one answer that makes them look identical to each other.
  /// The file was created a moment ago by [_copyIntoMedia]; if it cannot be
  /// read now, the capture should fail loudly rather than store a note whose
  /// identity is a lie.
  Future<String> _hashOf(String path) async {
    final hash = await sha256OfFile(path);
    if (hash == null) {
      throw StateError('the media copy could not be read back');
    }
    return hash;
  }

  /// Puts the shared file where the library keeps its media, and answers where.
  ///
  /// `source.copy` rather than reading the bytes and writing them back. What
  /// arrives here is whatever somebody shared into the app, and a two-gigabyte
  /// video is an ordinary thing to share: the old shape read the whole file
  /// into the heap, handed the same list to `writeAsBytes`, and then made a
  /// second full copy of it for the hash. Four gigabytes of peak for a
  /// two-gigabyte file, on a phone — reported as an out-of-memory error on
  /// the launch that tried to finish the share. `copy` streams it and holds
  /// none of it.
  Future<String> _copyIntoMedia(File source, {String? preferredName}) async {
    final base = preferredName?.trim().isNotEmpty == true
        ? p.basename(preferredName!.trim())
        : _humanizeBasename(p.basename(source.path));
    final extension = p.extension(base);
    final safeExtension = RegExp(r'^\.[a-zA-Z0-9]{1,10}$').hasMatch(extension)
        ? extension
        : '';
    final name = 'media-${newUuidV7()}$safeExtension';
    final dest = File('${services.mediaDir}/$name');
    await source.copy(dest.path);
    return dest.path;
  }
}

String _resolveOriginalFilename(String? provided, String path) {
  if (provided != null && provided.trim().isNotEmpty) {
    return p.basename(provided.trim());
  }
  return _humanizeBasename(p.basename(path));
}

/// Strip leading `timestamp-` prefixes from cache copies when no better name.
String _humanizeBasename(String name) {
  final stripped = name.replaceFirst(RegExp(r'^\d{10,}-'), '');
  if (stripped.isNotEmpty && !stripped.endsWith('.bin')) return stripped;
  return name;
}
