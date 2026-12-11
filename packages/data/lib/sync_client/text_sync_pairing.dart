import 'dart:convert';

import 'package:http/http.dart' as http;

/// The library and server binding survives disconnect. A new pairing can
/// renew this library's credentials without sending its notes to another
/// tenant by mistake.
class TextSyncPairing {
  const TextSyncPairing({
    required this.server,
    required this.libraryId,
    this.deviceId,
    this.token,
  });

  final Uri server;
  final String libraryId;
  final String? deviceId;
  final String? token;
  bool get connected => token != null && deviceId != null;

  static Uri parseServer(String value) {
    final url = Uri.tryParse(value.trim());
    if (url == null ||
        url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        (url.path.isNotEmpty && url.path != '/')) {
      throw const FormatException('HTTPS server address required');
    }
    return url.replace(path: '');
  }

  factory TextSyncPairing.fromJson(Map<String, dynamic> value) =>
      TextSyncPairing(
        server: parseServer(value['server'] as String),
        libraryId: value['library'] as String,
        deviceId: value['device'] as String?,
        token: value['token'] as String?,
      );

  Map<String, String> toJson() => {
    'server': server.toString(),
    'library': libraryId,
    'device': ?deviceId,
    'token': ?token,
  };

  TextSyncPairing disconnect() =>
      TextSyncPairing(server: server, libraryId: libraryId);

  static Future<TextSyncPairing> redeem(Uri server, String code) async {
    final response = await _post(server, '/auth/pair', {
      'code': code.trim(),
      'label': 'Nex Android beta',
      'scope': 'text-v1',
    });
    final value = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201 ||
        value['scope'] != 'text-v1' ||
        value['library_id'] is! String ||
        value['device_id'] is! String ||
        !_tokenPattern.hasMatch(value['token'] as String? ?? '')) {
      throw const FormatException('Pairing failed');
    }
    return TextSyncPairing(
      server: server,
      libraryId: value['library_id'] as String,
      deviceId: value['device_id'] as String,
      token: value['token'] as String,
    );
  }

  Future<({String code, DateTime expiresAt})> invite() async {
    final response = await _post(
      server,
      '/auth/pairing-code',
      {},
      token: token!,
    );
    final value = jsonDecode(response.body) as Map<String, dynamic>;
    final code = value['code'] as String? ?? '';
    if (response.statusCode != 201 || !_tokenPattern.hasMatch(code)) {
      throw const FormatException('Could not create pairing code');
    }
    return (
      code: code,
      expiresAt: DateTime.parse(value['expires_at'] as String),
    );
  }

  Future<bool> revoke() async {
    try {
      final response = await _post(server, '/auth/revoke', {}, token: token!);
      return response.statusCode == 200 || response.statusCode == 401;
    } catch (_) {
      return false;
    }
  }

  static final _tokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

  static Future<http.Response> _post(
    Uri server,
    String path,
    Map<String, String> payload, {
    String? token,
  }) async {
    server = parseServer(server.toString());
    final client = http.Client();
    try {
      final request = http.Request('POST', server.replace(path: path))
        ..followRedirects = false
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(payload);
      if (token != null) request.headers['authorization'] = 'Bearer $token';
      return await (() async => http.Response.fromStream(
        await client.send(request),
      ))().timeout(const Duration(seconds: 10));
    } finally {
      client.close();
    }
  }
}
