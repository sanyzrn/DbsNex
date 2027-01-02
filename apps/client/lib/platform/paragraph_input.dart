import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'image_clipboard.dart';

/// Super Editor dev.52's outer DeltaTextInputClientDecorator forwards private
/// commands but drops insertContent. Relay just this action through the same
/// connection, preserving Flutter's client-id checks and delta processing.
/// Native EditableText continues to receive commitContent directly.
class NexInputBinding extends WidgetsFlutterBinding {
  @override
  BinaryMessenger createBinaryMessenger() =>
      ParagraphMessenger(super.createBinaryMessenger());
}

class ParagraphMessenger extends BinaryMessenger {
  const ParagraphMessenger(this.delegate);
  final BinaryMessenger delegate;
  static Object? receiver;
  static const command = 'nex.paragraph.commitContent';
  static KeyboardInsertedContent? pending;

  @override
  Future<ByteData?>? send(String channel, ByteData? message) =>
      delegate.send(channel, message);
  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    ui.PlatformMessageResponseCallback? callback,
  ) =>
      // ignore: deprecated_member_use
      delegate.handlePlatformMessage(channel, data, callback);
  @override
  void setMessageHandler(String channel, MessageHandler? handler) {
    delegate.setMessageHandler(
      channel,
      channel == SystemChannels.textInput.name && handler != null
          ? (data) => forward(data, handler)
          : handler,
    );
  }

  static Future<ByteData?> forward(
    ByteData? data,
    MessageHandler handler,
  ) async {
    if (receiver == null || data == null) return handler(data);
    // Don't decode deltas twice. Android encodes the method before its args.
    final prefix = String.fromCharCodes(
      data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes.clamp(0, 128),
      ),
    );
    if (!prefix.contains('TextInputClient.performAction')) return handler(data);
    final codec = SystemChannels.textInput.codec;
    final call = codec.decodeMethodCall(data);
    if (call.method != 'TextInputClient.performAction') return handler(data);
    if (call.arguments case [
      int id,
      'TextInputAction.commitContent',
      Map<String, dynamic> metadata,
    ]) {
      final raw = metadata['data'];
      final mime = metadata['mimeType'];
      final image = KeyboardInsertedContent(
        uri: '',
        mimeType: mime is String ? mime : '',
        data:
            raw is List &&
                raw.length <= maxPasteBytes &&
                raw.every((e) => e is int && e >= -128 && e <= 255)
            ? Uint8List.fromList(raw.cast<int>())
            : null,
      );
      pending = image;
      try {
        return await handler(
          codec.encodeMethodCall(
            MethodCall('TextInputClient.performPrivateCommand', [
              id,
              {'action': command},
            ]),
          ),
        );
      } finally {
        if (identical(pending, image)) pending = null;
      }
    }
    return handler(data);
  }
}
