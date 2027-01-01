import 'dart:io';

import 'package:flutter/services.dart';

/// Both Flutter engines run in one Android process. The host arbitrates the
/// whole request, including validation and persistence, across isolates.
class NexRecapSync {
  static const _channel = MethodChannel('nex/recap_sync');
  static NexRecapSync? _owner;
  void listen(Future<void> Function() changed) {
    if (!Platform.isAndroid) return;
    _owner = this;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') await changed();
    });
  }

  void dispose() {
    if (_owner != this) return;
    _owner = null;
    _channel.setMethodCallHandler(null);
  }

  Future<int?> begin(DateTime? known) async {
    if (!Platform.isAndroid) return 0;
    try {
      return await _channel.invokeMethod<int>(
        'begin',
        known?.millisecondsSinceEpoch ?? 0,
      );
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> valid(int lease) async {
    if (lease == 0) return true;
    try {
      return await _channel.invokeMethod<bool>('valid', lease) == true;
    } on Object {
      return false;
    }
  }

  Future<void> end(int lease) async {
    if (lease == 0) return;
    try {
      await _channel.invokeMethod<void>('end', lease);
    } on Object {
      /* Engine cleanup releases its lease. */
    }
  }
}
