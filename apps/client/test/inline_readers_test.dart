import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/route_observer.dart';
import 'package:nex_client/platform/tile_previews.dart';
import 'package:nex_client/widgets/pdf_reader.dart';
import 'package:nex_client/widgets/video_player.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class _VideoPlatform extends VideoPlayerPlatform {
  final events = <int, StreamController<VideoEvent>>{};
  final playing = <int>{};
  final disposed = <int>[];
  final speeds = <double>[];
  final volumes = <double>[];
  final positions = <int, Duration>{};
  bool delayInitialization = false;
  bool failInitialization = false;
  int created = 0;

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = ++created;
    events[id] = StreamController<VideoEvent>.broadcast();
    return id;
  }

  void initialize(int id) => events[id]!.add(
    VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(minutes: 3),
      size: const Size(1280, 720),
    ),
  );
  @override
  Stream<VideoEvent> videoEventsFor(int id) {
    if (failInitialization) {
      scheduleMicrotask(
        () => events[id]!.addError(
          PlatformException(code: 'unsupported', message: 'Unsupported codec'),
        ),
      );
    } else if (!delayInitialization) {
      scheduleMicrotask(() => initialize(id));
    }
    return events[id]!.stream;
  }

  @override
  Future<void> dispose(int id) async {
    disposed.add(id);
    playing.remove(id);
    await events[id]!.close();
  }

  @override
  Future<void> play(int id) async {
    playing.add(id);
  }

  @override
  Future<void> pause(int id) async {
    playing.remove(id);
  }

  @override
  Future<void> setLooping(int id, bool looping) async {}
  @override
  Future<void> setVolume(int id, double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> setPlaybackSpeed(int id, double speed) async {
    speeds.add(speed);
  }

  @override
  Future<void> seekTo(int id, Duration position) async {
    positions[id] = position;
  }

  @override
  Future<Duration> getPosition(int id) async => positions[id] ?? Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const ColoredBox(color: Colors.blueGrey);
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

void readerTest(String description, WidgetTesterCallback body) {
  testWidgets(
    description,
    body,
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nex/os_capture');
  final png = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4//8/AAX+Av4N70a4AAAAAElFTkSuQmCC',
    ),
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _VideoPlatform platform;
  late VideoPlayerPlatform original;
  final pdfCalls = <Map<Object?, Object?>>[];

  setUp(() {
    original = VideoPlayerPlatform.instance;
    platform = _VideoPlatform();
    VideoPlayerPlatform.instance = platform;
    pdfCalls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'videoPreview') return png;
      if (call.method == 'pdfPage') {
        pdfCalls.add(Map<Object?, Object?>.from(call.arguments as Map));
        return {'bytes': png, 'pageCount': 3};
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    VideoPlayerPlatform.instance = original;
  });

  Future<void> settleReader(WidgetTester tester) async {
    await tester.pump();
    // Native image decoding runs outside the fake clock. Wait for that work,
    // rather than assuming a loaded runner will finish it within 30 ms.
    await tester.runAsync(() async {
      do {
        await Future<void>.delayed(Duration.zero);
      } while (PaintingBinding.instance.imageCache.pendingImageCount > 0);
    });
    await tester.pumpAndSettle();
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String language = 'en',
    double scale = 1,
    bool dark = false,
    bool animations = false,
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(380, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [nexRouteObserver],
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: dark ? nexDarkTheme() : nexLightTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: !animations,
            textScaler: TextScaler.linear(scale),
          ),
          child: child!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    if (settle) await settleReader(tester);
  }

  readerTest(
    'PDF keeps its page, viewport and controls stable while loading or failing',
    (tester) async {
      await show(tester, NexPdfReader(path: '/report.pdf', onOpen: () {}));
      final bounds = tester.getRect(find.byKey(const ValueKey('pdf-viewport')));
      final controls = tester.getRect(find.byKey(const ValueKey('pdf-next')));
      final current = tester.widget<Image>(find.byType(Image)).image;
      final next = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (_) => next.future);
      await tester.tap(find.byKey(const ValueKey('pdf-next')));
      await tester.pump();
      expect(
        tester.getRect(find.byKey(const ValueKey('pdf-viewport'))),
        bounds,
      );
      expect(tester.getRect(find.byKey(const ValueKey('pdf-next'))), controls);
      expect(tester.widget<Image>(find.byType(Image)).image, current);
      expect(find.text('1 / 3'), findsOneWidget);
      next.complete(null);
      await settleReader(tester);
      expect(tester.getRect(find.byKey(const ValueKey('pdf-next'))), controls);
      expect(tester.widget<Image>(find.byType(Image)).image, current);
      expect(find.text('Try again'), findsOneWidget);
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => {'bytes': png, 'pageCount': 3},
      );
      await tester.tap(find.text('Try again'));
      await settleReader(tester);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(tester.getRect(find.byKey(const ValueKey('pdf-next'))), controls);
    },
  );

  readerTest('PDF decodes before a smooth swap and respects reduced motion', (
    tester,
  ) async {
    await show(
      tester,
      NexPdfReader(path: '/report.pdf', onOpen: () {}),
      animations: true,
    );
    final bounds = tester.getRect(find.byKey(const ValueKey('pdf-viewport')));
    await tester.tap(find.byKey(const ValueKey('pdf-next')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    expect(tester.getRect(find.byKey(const ValueKey('pdf-viewport'))), bounds);
    final switcher = tester.widget<AnimatedSwitcher>(
      find.descendant(
        of: find.byKey(const ValueKey('inline-pdf')),
        matching: find.byType(AnimatedSwitcher),
      ),
    );
    expect(switcher.duration, greaterThan(Duration.zero));
    expect(find.byType(Image), findsNWidgets(2));
    await settleReader(tester);
    expect(find.byType(Image), findsOneWidget);
    await show(tester, NexPdfReader(path: '/report.pdf', onOpen: () {}));
    expect(
      tester
          .widget<AnimatedSwitcher>(
            find.descendant(
              of: find.byKey(const ValueKey('inline-pdf')),
              matching: find.byType(AnimatedSwitcher),
            ),
          )
          .duration,
      Duration.zero,
    );
  });

  readerTest('a bad prefetched PDF page can be retried', (tester) async {
    await show(tester, NexPdfReader(path: '/report.pdf', onOpen: () {}));
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map;
      if (args['index'] == 2) return 'invalid native response';
      return {'bytes': png, 'pageCount': 3};
    });

    final next = find.byKey(const ValueKey('pdf-next'));
    await tester.tap(next);
    await settleReader(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(next);
    await settleReader(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => {'bytes': png, 'pageCount': 3},
    );
    await tester.tap(find.text('Try again'));
    await settleReader(tester);
    expect(find.text('3 / 3'), findsOneWidget);
  });

  readerTest(
    'PDF pages navigate inline, reset zoom, and render ahead only while reading',
    (tester) async {
      var external = 0;
      await show(
        tester,
        NexPdfReader(path: '/report.pdf', onOpen: () => external++),
      );
      // Opening renders the one page on screen and nothing else.
      expect(pdfCalls.map((call) => call['index']), [0]);
      expect(find.text('1 / 3'), findsOneWidget);
      await tester.tap(find.byTooltip('Zoom in'));
      await settleReader(tester);
      expect(find.byTooltip('Reset zoom'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pdf-next')));
      await settleReader(tester);
      // Turning a page says somebody is reading through: the next page that
      // way is rendered ahead, and only that one.
      expect(pdfCalls.map((call) => call['index']), [0, 1, 2]);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.byTooltip('Zoom in'), findsOneWidget);

      // The count opens the page picker, scrolled to and marking this page.
      await tester.tap(find.byKey(const ValueKey('pdf-page-counter')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pdf-page-picker')), findsOneWidget);
      expect(find.text('Go to page'), findsOneWidget);
      // Choosing the page already open asks for nothing.
      await tester.tap(find.byKey(const ValueKey('pdf-page-2')));
      await settleReader(tester);
      expect(pdfCalls.map((call) => call['index']), [0, 1, 2]);
      await tester.tap(find.byKey(const ValueKey('pdf-page-counter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pdf-page-3')));
      await settleReader(tester);
      expect(find.byKey(const ValueKey('pdf-page-picker')), findsNothing);
      expect(find.text('3 / 3'), findsOneWidget);
      // Page 3 had been rendered ahead; nothing new was asked for it.
      expect(pdfCalls.map((call) => call['index']), [0, 1, 2]);
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('pdf-next')))
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Open in another app'));
      expect(external, 1);
    },
  );

  for (final language in ['en', 'fa']) {
    readerTest('$language: PDF pages turn by swiping, the way the interface '
        'reads', (tester) async {
      await show(
        tester,
        NexPdfReader(path: '/report.pdf', onOpen: () {}),
        language: language,
      );
      // Towards the next page: the finger moves left in English, right in
      // Persian.
      final next = language == 'fa' ? 1.0 : -1.0;
      final surface = find.byKey(const ValueKey('pdf-surface'));
      String counter(int page) =>
          language == 'fa' ? '${'۰۱۲۳'[page]} از ۳' : '$page / 3';

      // Back from the first page there is nothing; the page springs back.
      await tester.drag(surface, Offset(-next * 220, 0));
      await settleReader(tester);
      expect(find.text(counter(1)), findsOneWidget);
      expect(pdfCalls.map((call) => call['index']), [0]);

      await tester.drag(surface, Offset(next * 220, 0));
      await settleReader(tester);
      expect(find.text(counter(2)), findsOneWidget);

      // A short, slow drag is not a turn.
      await tester.timedDrag(
        surface,
        Offset(next * 30, 0),
        const Duration(milliseconds: 600),
      );
      await settleReader(tester);
      expect(find.text(counter(2)), findsOneWidget);

      await tester.drag(surface, Offset(-next * 220, 0));
      await settleReader(tester);
      expect(find.text(counter(1)), findsOneWidget);

      // Zoomed in, a sideways drag moves around the page instead.
      final double tap = tester.getCenter(surface).dx;
      await tester.tapAt(Offset(tap, tester.getCenter(surface).dy));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(Offset(tap, tester.getCenter(surface).dy));
      await settleReader(tester);
      expect(
        find.byTooltip(language == 'fa' ? 'اندازهٔ اصلی' : 'Reset zoom'),
        findsOneWidget,
      );
      await tester.drag(surface, Offset(next * 220, 0));
      await settleReader(tester);
      expect(find.text(counter(1)), findsOneWidget);
    });
  }

  readerTest('a new document opens at its own size, without the last zoom', (
    tester,
  ) async {
    await show(tester, NexPdfReader(path: '/first.pdf', onOpen: () {}));
    await tester.tap(find.byTooltip('Zoom in'));
    await settleReader(tester);
    expect(find.byTooltip('Reset zoom'), findsOneWidget);

    // The replacement page has not arrived yet: the view state must already
    // belong to the new document, not wait for its first render.
    final next = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (_) => next.future);
    await show(
      tester,
      NexPdfReader(path: '/second.pdf', onOpen: () {}),
      settle: false,
    );
    expect(
      find.byTooltip('Zoom in'),
      findsOneWidget,
      reason: 'a zoom belongs to the page it was made on',
    );
    next.complete({'bytes': png, 'pageCount': 3});
    await settleReader(tester);
    expect(find.text('1 / 3'), findsOneWidget);
  });

  readerTest('PDF late result cannot overwrite a different path', (
    tester,
  ) async {
    final old = Completer<Object?>();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => (call.arguments as Map)['path'] == '/old.pdf'
          ? old.future
          : {'bytes': png, 'pageCount': 2},
    );
    await show(tester, NexPdfReader(path: '/old.pdf', onOpen: () {}));
    await show(tester, NexPdfReader(path: '/new.pdf', onOpen: () {}));
    old.complete({'bytes': png, 'pageCount': 50});
    await settleReader(tester);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.textContaining('50'), findsNothing);
  });

  readerTest('PDF unavailable retains retry and external opening', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    var external = 0;
    await show(
      tester,
      NexPdfReader(path: '/protected.pdf', onOpen: () => external++),
    );
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('cannot be shown'), findsOneWidget);
    await tester.tap(find.byTooltip('Open in another app'));
    expect(external, 1);
  });

  readerTest('video details reuse only the matching tile poster', (
    tester,
  ) async {
    addTearDown(NexTilePreviews.clear);
    NexTilePreviews.debugRemember('/cached.mp4', frame: png);
    NexTilePreviews.debugRemember('/retry.mp4', none: true);
    final requests = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'videoPreview') {
        requests.add((call.arguments as Map)['path'] as String);
      }
      return null;
    });
    await show(tester, NexVideoPlayer(path: '/cached.mp4', onOpen: () {}));
    expect(requests, isEmpty);
    final poster = tester.widget<Image>(find.byType(Image));
    expect((poster.image as MemoryImage).bytes, same(png));
    await show(tester, NexVideoPlayer(path: '/retry.mp4', onOpen: () {}));
    expect(requests, ['/retry.mp4']);
    expect(find.byType(Image), findsNothing);
  });

  readerTest('a video without a poster marks the kind at the corner', (
    tester,
  ) async {
    // No frame was read for this clip, so the surface carries the kind's mark
    // at the leading corner — visible beside the play button, not under it:
    // the play button is 72dp wide and the mark it used to sit under was 48,
    // which meant the mark was never visible at all.
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    await show(tester, NexVideoPlayer(path: '/clip.mp4', onOpen: () {}));
    final mark = find.byWidgetPredicate(
      (w) => w is Icon && w.icon == Icons.movie_outlined && w.size == 20,
    );
    expect(mark, findsOneWidget);
    final frame = tester.getRect(find.byKey(const ValueKey('inline-video')));
    final markRect = tester.getRect(mark);
    expect(markRect.top, frame.top + NexSpacing.sm);
    expect(markRect.left, frame.left + NexSpacing.sm);
    final playRect = tester.getRect(
      find.byKey(const ValueKey('video-cover-play')),
    );
    expect(
      markRect.right < playRect.left || markRect.bottom < playRect.top,
      isTrue,
      reason: 'the mark and the play button do not overlap',
    );
    // Once the video itself is on the surface, the mark gives way to it.
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    expect(mark, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  readerTest('video opens lazily, plays, seeks, mutes and changes speed', (
    tester,
  ) async {
    await show(tester, NexVideoPlayer(path: '/clip.mp4', onOpen: () {}));
    expect(platform.created, 0);
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    expect(platform.created, 1);
    expect(platform.playing, {1});
    await tester.tap(find.byKey(const ValueKey('video-speed')));
    await settleReader(tester);
    expect(platform.speeds.last, 1.5);
    await tester.tap(find.byTooltip('Mute video'));
    await settleReader(tester);
    expect(platform.volumes.last, 0);
    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('video-seek')),
    );
    slider.onChangeEnd!(45000);
    await settleReader(tester);
    expect(platform.positions[1], const Duration(seconds: 45));
    await tester.tap(find.byKey(const ValueKey('video-play')));
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    // The picture itself plays and pauses, like any other player.
    await tester.tap(find.byKey(const ValueKey('video-surface')));
    await settleReader(tester);
    expect(platform.playing, {1});
    await tester.tap(find.byKey(const ValueKey('video-surface')));
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settleReader(tester);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settleReader(tester);
    expect(platform.disposed, [1]);
  });

  readerTest('video pauses under another route and stays paused on return', (
    tester,
  ) async {
    await show(tester, NexVideoPlayer(path: '/clip.mp4', onOpen: () {}));
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    final context = tester.element(find.byType(NexVideoPlayer));
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('covered')),
        ),
      ),
    );
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    Navigator.of(context).pop();
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settleReader(tester);
  });

  readerTest('unsupported video retains a usable external fallback', (
    tester,
  ) async {
    platform.failInitialization = true;
    var external = 0;
    await show(
      tester,
      NexVideoPlayer(path: '/unsupported.mp4', onOpen: () => external++),
    );
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    expect(find.textContaining('cannot be shown'), findsOneWidget);
    await tester.tap(find.byTooltip('Open in another app'));
    expect(external, 1);
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settleReader(tester);
  });

  readerTest('two inline videos cannot play over one another', (tester) async {
    await show(
      tester,
      Column(
        children: [
          NexVideoPlayer(path: '/first.mp4', onOpen: () {}),
          NexVideoPlayer(path: '/second.mp4', onOpen: () {}),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('video-cover-play')).first);
    await settleReader(tester);
    expect(platform.playing, {1});
    await tester.ensureVisible(
      find.byKey(const ValueKey('video-cover-play')).first,
    );
    await tester.tap(find.byKey(const ValueKey('video-cover-play')).first);
    await settleReader(tester);
    expect(platform.playing, {2});
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleReader(tester);
    expect(platform.playing, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settleReader(tester);
  });

  readerTest(
    'backgrounding during video initialization cannot start delayed playback',
    (tester) async {
      platform.delayInitialization = true;
      await show(tester, NexVideoPlayer(path: '/clip.mp4', onOpen: () {}));
      await tester.tap(find.byKey(const ValueKey('video-cover-play')));
      await tester.pump();
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      platform.initialize(1);
      await settleReader(tester);
      expect(platform.playing, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(const SizedBox());
      await settleReader(tester);
    },
  );

  readerTest(
    'closing during initialization releases the decoder without a pending timeout',
    (tester) async {
      platform.delayInitialization = true;
      await show(tester, NexVideoPlayer(path: '/opening.mp4', onOpen: () {}));
      await tester.tap(find.byKey(const ValueKey('video-cover-play')));
      await tester.pump();
      await tester.pump();
      expect(platform.created, 1);
      await tester.pumpWidget(const SizedBox());
      await settleReader(tester);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      expect(platform.disposed, [1]);
      expect(platform.playing, isEmpty);
    },
  );

  testWidgets('unsupported desktop never allocates an unavailable player', (
    tester,
  ) async {
    await show(tester, NexVideoPlayer(path: '/clip.mp4', onOpen: () {}));
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    expect(platform.created, 0);
    expect(find.textContaining('cannot be shown'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  readerTest('changing a playing video releases the old decoder', (
    tester,
  ) async {
    await show(tester, NexVideoPlayer(path: '/first.mp4', onOpen: () {}));
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    await show(tester, NexVideoPlayer(path: '/second.mp4', onOpen: () {}));
    expect(platform.playing, isEmpty);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await settleReader(tester);
    expect(platform.disposed, [1]);
    expect(platform.created, 1);
    await tester.tap(find.byKey(const ValueKey('video-cover-play')));
    await settleReader(tester);
    expect(platform.playing, {2});
    await tester.pumpWidget(const SizedBox());
    await settleReader(tester);
  });

  for (final language in ['en', 'fa']) {
    for (final dark in [false, true]) {
      readerTest(
        '$language ${dark ? 'dark' : 'light'} readers fit narrow width at 3.2 text scale',
        (tester) async {
          await show(
            tester,
            Column(
              children: [
                NexVideoPlayer(path: '/clip.mp4', onOpen: () {}),
                NexPdfReader(path: '/report.pdf', onOpen: () {}),
              ],
            ),
            language: language,
            dark: dark,
            scale: 3.2,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
