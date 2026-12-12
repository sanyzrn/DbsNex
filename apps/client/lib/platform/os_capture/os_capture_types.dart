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
