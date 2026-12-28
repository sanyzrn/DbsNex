import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'rounded_media.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../l10n/app_localizations.dart';
import '../platform/link_art.dart';
import '../platform/youtube_playback.dart';
import 'inline_video_frame.dart';

enum _Phase { poster, loading, ready, retry, unavailable }

/// YouTube's official player, loaded only when the user taps the note's cover.
class NexYouTubePlayer extends StatefulWidget {
  const NexYouTubePlayer({
    super.key,
    required this.video,
    required this.noteId,
  });

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final NexYouTubeVideo video;
  final String noteId;

  @override
  State<NexYouTubePlayer> createState() => _NexYouTubePlayerState();
}

class _NexYouTubePlayerState extends State<NexYouTubePlayer>
    with WidgetsBindingObserver {
  static const _identity = MethodChannel('nex/os_capture');
  final _surface = GlobalKey();
  WebViewController? _controller;
  _Phase _phase = _Phase.poster;
  Timer? _startupTimeout;
  int _generation = 0;
  bool _routeCurrent = true;
  bool _playWhenReady = false;
  Route<void>? _fullscreen;
  VoidCallback? _hideNativeFullscreen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeCurrent = ModalRoute.isCurrentOf(context) != false;
    if (_fullscreen == null &&
        (!_routeCurrent || !TickerMode.valuesOf(context).enabled)) {
      _pause();
    }
  }

  @override
  void didUpdateWidget(NexYouTubePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video != widget.video || oldWidget.noteId != widget.noteId) {
      _retire();
      _phase = _Phase.poster;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retire();
    super.dispose();
  }

  void _retire() {
    _generation++;
    _startupTimeout?.cancel();
    final controller = _controller;
    _pause();
    _controller = null;
    _endFullscreen();
    if (controller != null) unawaited(_unload(controller));
  }

  Future<void> _unload(WebViewController controller) async {
    try {
      // Detaching a platform view does not unload its page. Discard the
      // iframe so its media requests stop even if WebView is collected later.
      await controller.loadRequest(Uri.parse('about:blank'));
    } on Exception {
      // The native view may already be gone.
    }
  }

  void _pause() {
    _playWhenReady = false;
    unawaited(_command('nexPause()'));
  }

  Future<void> _command(String command) async {
    try {
      await _controller?.runJavaScript(command);
    } on Exception {
      // The view may already be detached or its page still loading.
    }
  }

  bool _isCurrent(int generation) => mounted && _generation == generation;

  Future<void> _start() async {
    if (_phase == _Phase.loading || !_routeCurrent) return;
    _retire();
    final generation = _generation;
    final video = widget.video;
    _playWhenReady = true;
    setState(() => _phase = _Phase.loading);
    _startupTimeout = Timer(
      const Duration(seconds: 20),
      () => _fail(generation),
    );
    try {
      final package = await _identity.invokeMethod<String>('applicationId');
      if (!_isCurrent(generation)) return;
      if (package == null) {
        _fail(generation, permanent: true);
        return;
      }
      final origin = youtubeAppOrigin(package);
      final controller = WebViewController();
      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        await platform.setAllowFileAccess(false);
        await platform.setAllowContentAccess(false);
        await platform.setMediaPlaybackRequiresUserGesture(false);
        await platform.setCustomWidgetCallbacks(
          onShowCustomWidget: (surface, hide) {
            if (_isCurrent(generation)) {
              _showFullscreen(surface, hide);
            } else {
              hide();
            }
          },
          onHideCustomWidget: () {
            if (_isCurrent(generation)) _endFullscreen(fromPlayer: true);
          },
        );
      }
      await controller.setBackgroundColor(Colors.black);
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'NexYouTube',
        onMessageReceived: (message) => _onMessage(generation, message.message),
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (request.url == 'about:blank') {
              return NavigationDecision.navigate;
            }
            if (!_isCurrent(generation)) return NavigationDecision.prevent;
            final uri = Uri.tryParse(request.url);
            if (uri == null || uri.scheme != 'https') {
              return NavigationDecision.prevent;
            }
            if (!request.isMainFrame || uri.origin == origin.origin) {
              return NavigationDecision.navigate;
            }
            if (const {
              'www.youtube.com',
              'm.youtube.com',
              'youtube.com',
              'youtu.be',
            }.contains(uri.host)) {
              _pause();
              unawaited(_openYouTube(uri));
            }
            return NavigationDecision.prevent;
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true) _fail(generation);
          },
        ),
      );
      if (!_isCurrent(generation)) return;
      setState(() => _controller = controller);
      await controller.loadHtmlString(
        youtubePlayerHtml(video, origin),
        baseUrl: '${origin.origin}/',
      );
    } on Object {
      _fail(generation);
    }
  }

  Future<void> _openYouTube(Uri url) async {
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } on Exception {
      // The note still offers its original link.
    }
  }

  void _onMessage(int generation, String message) {
    if (!_isCurrent(generation)) return;
    if (message.startsWith('error:')) {
      final code = int.tryParse(message.substring('error:'.length));
      _fail(
        generation,
        permanent: const {2, 100, 101, 150, 153}.contains(code),
      );
    } else if (message == 'ready' && _phase == _Phase.loading) {
      _startupTimeout?.cancel();
      setState(() => _phase = _Phase.ready);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_isCurrent(generation) && _playWhenReady && _mostlyVisible()) {
          unawaited(_command('nexPlay()'));
        }
        if (_isCurrent(generation)) _playWhenReady = false;
      });
    }
  }

  void _fail(int generation, {bool permanent = false}) {
    if (!_isCurrent(generation)) return;
    _retire();
    setState(() => _phase = permanent ? _Phase.unavailable : _Phase.retry);
  }

  bool _mostlyVisible() {
    final box = _surface.currentContext?.findRenderObject();
    if (!_routeCurrent ||
        box is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        box.size.isEmpty) {
      return false;
    }
    final frame = box.localToGlobal(Offset.zero) & box.size;
    var bounds = Offset.zero & MediaQuery.sizeOf(context);
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport case final RenderBox viewportBox when viewportBox.hasSize) {
      bounds = bounds.intersect(
        viewportBox.localToGlobal(Offset.zero) & viewportBox.size,
      );
    }
    if (!bounds.overlaps(frame)) return false;
    final visible = frame.intersect(bounds);
    return visible.width * visible.height > frame.width * frame.height / 2;
  }

  void _showFullscreen(Widget surface, VoidCallback hide) {
    if (!_routeCurrent || _fullscreen != null) {
      hide();
      return;
    }
    final route = MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: SizedBox.expand(child: surface)),
      ),
    );
    _fullscreen = route;
    _hideNativeFullscreen = hide;
    unawaited(
      Navigator.of(context).push(route).whenComplete(() {
        if (_fullscreen == route) _endFullscreen();
      }),
    );
  }

  void _endFullscreen({bool fromPlayer = false}) {
    final route = _fullscreen;
    final hide = _hideNativeFullscreen;
    _fullscreen = null;
    _hideNativeFullscreen = null;
    if (!fromPlayer) hide?.call();
    if (route != null && route.isActive) {
      scheduleMicrotask(() {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final controller = _controller;
    final waiting = _phase == _Phase.loading;
    final retry = _phase == _Phase.retry;
    Widget errorMessage() => Semantics(
      liveRegion: true,
      child: Text(
        l10n.youtubePlaybackUnavailable,
        style: theme.textTheme.bodyMedium,
      ),
    );
    if (_phase == _Phase.unavailable) {
      return NexInlineVideoFrame(
        surfaceKey: const ValueKey('youtube-inline-video'),
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(child: errorMessage()),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // The official player needs a viewport of at least 200 × 200.
        final width = constraints.maxWidth - 2 * NexSpacing.sm;
        if (width < 200) return const SizedBox.shrink();
        final ratio = widget.video.portrait ? 9 / 16 : 16 / 9;
        return NexInlineVideoFrame(
          surfaceKey: const ValueKey('youtube-inline-video'),
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  key: _surface,
                  height: (width / ratio).clamp(200.0, 420.0),
                  child: controller != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(NexRadius.md),
                          child: WebViewWidget(controller: controller),
                        )
                      : ListenableBuilder(
                          listenable: NexLinkArt.instance,
                          builder: (context, _) {
                            final cover = NexLinkArt.instance
                                .of(widget.noteId)
                                ?.cover;
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                if (cover != null)
                                  Image.file(
                                    cover,
                                    fit: BoxFit.contain,
                                    frameBuilder: nexRoundedFrame,
                                    excludeFromSemantics: true,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  )
                                else
                                  // No cover was read, so the poster has no
                                  // art of its own. The kind's mark sits at
                                  // the leading top corner, the way a media
                                  // tile carries it — a 48dp glyph at the
                                  // centre was fully covered by the 72dp play
                                  // button and never contributed anything,
                                  // and while the button is disabled during
                                  // loading it showed through its translucent
                                  // fill instead.
                                  PositionedDirectional(
                                    top: NexSpacing.sm,
                                    start: NexSpacing.sm,
                                    child: ExcludeSemantics(
                                      child: Icon(
                                        Icons.movie_outlined,
                                        size: 20,
                                        color: theme
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ),
                                Center(
                                  child: IconButton.filled(
                                    key: const ValueKey('youtube-play'),
                                    tooltip: retry
                                        ? l10n.retry
                                        : l10n.playVideo,
                                    onPressed: waiting
                                        ? null
                                        : () => unawaited(_start()),
                                    iconSize: 40,
                                    padding: const EdgeInsets.all(
                                      NexSpacing.md,
                                    ),
                                    icon: Icon(
                                      waiting
                                          ? Icons.hourglass_top_rounded
                                          : retry
                                          ? Icons.refresh
                                          : Icons.play_arrow_rounded,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
                SizedBox(
                  height: 2,
                  child: waiting
                      ? LinearProgressIndicator(
                          key: const ValueKey('youtube-loading'),
                          semanticsLabel: l10n.playVideo,
                        )
                      : null,
                ),
                if (retry)
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.sm),
                    child: errorMessage(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
