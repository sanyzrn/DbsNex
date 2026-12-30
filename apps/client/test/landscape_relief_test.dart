import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/landscape/landscape.dart';

void main() {
  testWidgets('Home and its preview share pixels but dispose independently', (
    tester,
  ) async {
    Widget scenes(int count) => MaterialApp(
      home: Stack(
        children: [
          for (var i = 0; i < count; i++)
            Damavand(
              key: ValueKey(i),
              home: true,
              running: false,
              hour: i == 0 ? 12 : 18,
              weather: Weather.clear,
              season: Season.autumn,
            ),
        ],
      ),
    );
    await tester.pumpWidget(scenes(2));
    final frames = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<LandscapePainter>()
        .map((painter) => painter.frame)
        .toList();
    expect(frames, hasLength(2));
    // The image codecs finish on engine threads outside the fake clock.
    final clock = Stopwatch()..start();
    while (frames.any((frame) => frame.plates.isEmpty) &&
        clock.elapsed < const Duration(seconds: 5)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    final home = frames.first.plates;
    final preview = frames.last.plates;
    expect(home, hasLength(6));
    expect(preview, hasLength(6));
    for (var i = 0; i < 6; i++) {
      expect(identical(home[i], preview[i]), isFalse);
      expect(home[i].isCloneOf(preview[i]), isTrue);
    }
    await tester.pumpWidget(scenes(1));
    expect(preview.every((image) => image.debugDisposed), isTrue);
    expect(home.any((image) => image.debugDisposed), isFalse);
    await tester.pumpWidget(const SizedBox());
    expect(home.every((image) => image.debugDisposed), isTrue);
  });
}
