import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/youtube_playback.dart';

void main() {
  const id = 'dQw4w9WgXcQ';

  test('YouTube playback retains the start time and handles Shorts', () {
    expect(nexYouTubeVideo('https://youtu.be/$id?t=1h2m3s&si=tracking'), (
      id: id,
      startSeconds: 3723,
      portrait: false,
    ));
    expect(nexYouTubeVideo('https://www.youtube.com/shorts/$id?t=25'), (
      id: id,
      startSeconds: 25,
      portrait: true,
    ));
    expect(nexYouTubeVideo('https://m.youtube.com/watch?v=$id#t=15s'), (
      id: id,
      startSeconds: 15,
      portrait: false,
    ));
    expect(
      nexYouTubeVideo('https://music.youtube.com/watch?v=$id&start=3&t=5')
          ?.startSeconds,
      3,
    );
    expect(nexYouTubeVideo('https://www.youtube.com/live/$id')?.id, id);
    expect(nexYouTubeVideo('https://youtu.be/$id?t=-2')?.startSeconds, 0);
  });

  test('non-video and lookalike links do not create a player', () {
    for (final url in [
      'https://www.youtube.com/playlist?list=PL123',
      'https://youtube.com.example/shorts/$id',
      'https://youtu.be/too-short',
      'https://www.youtube.com/@channel',
    ]) {
      expect(nexYouTubeVideo(url), isNull, reason: url);
    }
  });

  test(
    'the official player uses the installed Android variant as its origin',
    () {
      final origin = youtubeAppOrigin('com.sanyzrn.nex.ai');
      expect(origin.origin, 'https://com.sanyzrn.nex.ai');
      final video = nexYouTubeVideo('https://youtu.be/$id?t=19')!;
      final html = youtubePlayerHtml(video, origin);
      expect(html, contains('https://www.youtube.com/iframe_api'));
      expect(html, contains('"origin":"https://com.sanyzrn.nex.ai"'));
      expect(html, contains('"start":19'));
      expect(html, contains('strict-origin-when-cross-origin'));
      expect(() => youtubeAppOrigin('some.host/path'), throwsFormatException);
    },
  );
}
