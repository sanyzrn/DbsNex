import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/youtube_playback.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/youtube_player.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'support/nex_harness.dart';

class _Platform extends WebViewPlatform {
  final controllers = <_Controller>[];

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    final controller = _Controller(params);
    controllers.add(controller);
    return controller;
  }

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _Delegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _PlatformView(params);
}

class _Controller extends PlatformWebViewController {
  _Controller(super.params) : super.implementation();

  late JavaScriptChannelParams channel;
  late _Delegate delegate;
  final commands = <String>[];
  final requests = <Uri>[];
  String? baseUrl;
  String? html;

  void send(String message) =>
      channel.onMessageReceived(JavaScriptMessage(message: message));

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams params) async {
    channel = params;
  }

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate delegate,
  ) async {
    this.delegate = delegate as _Delegate;
  }

  @override
  Future<void> loadHtmlString(String html, {String? baseUrl}) async {
    this.html = html;
    this.baseUrl = baseUrl;
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    requests.add(params.uri);
  }

  @override
  Future<void> runJavaScript(String javaScript) async {
    commands.add(javaScript);
  }
}

class _Delegate extends PlatformNavigationDelegate {
  _Delegate(super.params) : super.implementation();

  late NavigationRequestCallback navigation;

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback onNavigationRequest,
  ) async {
    navigation = onNavigationRequest;
  }

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback callback) async {}
}

class _PlatformView extends PlatformWebViewWidget {
  _PlatformView(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(key: ValueKey('fake-webview'), color: Colors.black);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nex/os_capture');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final play = find.byKey(const ValueKey('youtube-play'));
  final loading = find.byKey(const ValueKey('youtube-loading'));
  final webview = find.byKey(const ValueKey('fake-webview'));
  late _Platform platform;
  int identityRequests = 0;

  setUp(() {
    platform = _Platform();
    WebViewPlatform.instance = platform;
    identityRequests = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'applicationId') return null;
      identityRequests++;
      return 'com.sanyzrn.nex.ai';
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Widget app(Widget child, {GlobalKey<NavigatorState>? navigator}) =>
      MaterialApp(
        navigatorKey: navigator,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      );

  NexYouTubePlayer player(String id) => NexYouTubePlayer(
    video: nexYouTubeVideo('https://youtu.be/$id?t=40')!,
    noteId: 'note',
  );

  Future<void> start(WidgetTester tester) async {
    await tester.tap(play);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a saved YouTube note starts the official player only on Play', (
    tester,
  ) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    final note = (await h.services.captureLink(
      'https://youtu.be/dQw4w9WgXcQ?t=40',
    ))!;
    await tester.pumpWidget(
      app(
        NoteDetailSheet(
          services: h.services,
          preferences: h.preferences,
          noteId: note.id,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open in YouTube'), findsOneWidget);
    expect(platform.controllers, isEmpty);
    expect(identityRequests, 0);
    final externalLink = find.text('Open in YouTube');
    final linkBeforePlaying = tester.getRect(externalLink);
    await start(tester);
    final controller = platform.controllers.single;
    expect(identityRequests, 1);
    expect(controller.baseUrl, 'https://com.sanyzrn.nex.ai/');
    expect(controller.html, contains('"start":40'));
    expect(loading, findsOneWidget);
    expect(tester.getRect(externalLink), linkBeforePlaying);
    controller.send('ready');
    await tester.pump();
    expect(loading, findsNothing);
    expect(webview, findsOneWidget);
    expect(controller.commands, contains('nexPlay()'));
    expect(tester.getRect(externalLink), linkBeforePlaying);
    expect(
      await controller.delegate.navigation(
        const NavigationRequest(url: 'https://example.test', isMainFrame: true),
      ),
      NavigationDecision.prevent,
    );
    controller.send('error:101');
    await tester.pumpAndSettle();
    expect(webview, findsNothing);
    expect(play, findsNothing);
    expect(controller.requests, [Uri.parse('about:blank')]);
    expect(externalLink.hitTestable(), findsOneWidget);
    expect(tester.getRect(externalLink).top, lessThan(linkBeforePlaying.top));
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets(
    'a late ready event never starts after a different video is opened',
    (tester) async {
      await tester.pumpWidget(app(player('dQw4w9WgXcQ')));
      await start(tester);
      final old = platform.controllers.single;
      await tester.pumpWidget(app(player('M7lc1UVf-VE')));
      old.send('ready');
      await tester.pumpAndSettle();
      expect(old.commands, isNot(contains('nexPlay()')));
      expect(old.requests, [Uri.parse('about:blank')]);
      expect(play, findsOneWidget);
      expect(webview, findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('covering the sheet while loading cancels delayed playback', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(app(player('dQw4w9WgXcQ'), navigator: navigator));
    await start(tester);
    final controller = platform.controllers.single;
    final route = navigator.currentState!.push<void>(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pump();
    controller.send('ready');
    await tester.pumpAndSettle();
    expect(controller.commands, isNot(contains('nexPlay()')));
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    await route;
    expect(controller.commands, isNot(contains('nexPlay()')));
    expect(webview, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('timeout allows a fresh player and backgrounding pauses it', (
    tester,
  ) async {
    await tester.pumpWidget(app(player('dQw4w9WgXcQ')));
    await start(tester);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Try again'), findsOneWidget);
    await start(tester);
    expect(platform.controllers, hasLength(2));
    final current = platform.controllers.last;
    current.send('ready');
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(current.commands.last, 'nexPause()');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const SizedBox());
    expect(current.requests, [Uri.parse('about:blank')]);
  });

  testWidgets('a poster without a cover marks the kind at the corner', (
    tester,
  ) async {
    // No cover was read for this note, so the poster carries the kind's mark
    // at the leading corner — visible beside the play button, not under it:
    // the play button is 72dp wide and the mark it used to sit under was 48,
    // which meant the mark was never visible at all.
    await tester.pumpWidget(app(player('dQw4w9WgXcQ')));
    await tester.pumpAndSettle();
    final mark = find.byWidgetPredicate(
      (w) => w is Icon && w.icon == Icons.movie_outlined && w.size == 20,
    );
    expect(mark, findsOneWidget);
    final frame = tester.getRect(
      find.byKey(const ValueKey('youtube-inline-video')),
    );
    final markRect = tester.getRect(mark);
    expect(
      markRect.top,
      frame.top + NexSpacing.sm + NexSpacing.sm,
      reason: 'inside the frame, past the frame inset',
    );
    expect(markRect.left, frame.left + NexSpacing.sm + NexSpacing.sm);
    // The play button stays centred and is not covering the mark.
    final playRect = tester.getRect(play);
    expect(
      markRect.right < playRect.left || markRect.bottom < playRect.top,
      isTrue,
      reason: 'the mark and the play button do not overlap',
    );
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
