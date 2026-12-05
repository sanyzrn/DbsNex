import 'dart:convert';

import 'package:nex_core/nex_core.dart';

typedef NexYouTubeVideo = ({String id, int startSeconds, bool portrait});

/// Reuse Nex's video URL validation while retaining the saved starting point.
NexYouTubeVideo? nexYouTubeVideo(String? url) {
  final watch = nexYouTubeWatchUrl(url);
  if (watch == null || url == null) return null;
  final original = Uri.parse(normaliseUrl(url)!);
  final fragment = original.fragment;
  final start =
      _youtubeOffset(original.queryParameters['start']) ??
      _youtubeOffset(original.queryParameters['t']) ??
      _youtubeOffset(
        fragment.startsWith('t=') ? fragment.substring(2) : null,
      ) ??
      0;
  return (
    id: Uri.parse(watch).queryParameters['v']!,
    startSeconds: start,
    portrait: original.pathSegments.firstOrNull == 'shorts',
  );
}

final _timestamp = RegExp(r'^(?:(\d{1,5})h)?(?:(\d{1,5})m)?(?:(\d{1,5})s)?$');

int? _youtubeOffset(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final seconds = int.tryParse(raw);
  if (seconds != null) {
    return seconds >= 0 && seconds <= 2147483647 ? seconds : null;
  }
  final parts = _timestamp.firstMatch(raw.toLowerCase());
  if (parts == null) return null;
  int part(int index) => int.tryParse(parts.group(index) ?? '') ?? 0;
  return part(1) * 3600 + part(2) * 60 + part(3);
}

final _appId = RegExp(r'^[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+$');

/// WebView loads the local HTML with this base URL so YouTube sees the
/// installed Android variant as the HTTP Referer.
Uri youtubeAppOrigin(String applicationId) {
  final id = applicationId.toLowerCase();
  if (!_appId.hasMatch(id)) {
    throw const FormatException('Invalid application ID');
  }
  return Uri.https(id);
}

/// The trusted IFrame API owns playback and all on-video controls.
String youtubePlayerHtml(NexYouTubeVideo video, Uri origin) {
  final options = jsonEncode({
    'videoId': video.id,
    'width': '100%',
    'height': '100%',
    'playerVars': {
      'origin': origin.origin,
      'playsinline': 1,
      if (video.startSeconds > 0) 'start': video.startSeconds,
    },
  }).replaceAll('<', r'\u003c');
  return '''
<!doctype html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="referrer" content="strict-origin-when-cross-origin">
  <meta http-equiv="Content-Security-Policy"
        content="default-src 'none'; script-src 'unsafe-inline' https://www.youtube.com; style-src 'unsafe-inline'; frame-src https://www.youtube.com">
  <style>html,body,#player{margin:0;width:100%;height:100%;overflow:hidden;background:#000}</style>
</head>
<body>
  <div id="player"></div>
  <script>
    let player;
    function onYouTubeIframeAPIReady() {
      const options = $options;
      options.events = {
        onReady: () => NexYouTube.postMessage('ready'),
        onError: ({data}) => NexYouTube.postMessage('error:' + data)
      };
      player = new YT.Player('player', options);
    }
    function nexPlay() { player?.playVideo(); }
    function nexPause() { player?.pauseVideo(); }
  </script>
  <script src="https://www.youtube.com/iframe_api"
          onerror="NexYouTube.postMessage('error:network')"></script>
</body>
</html>
''';
}
