part of '../timeline_screen.dart';

mixin _TimelineNoteDepth on State<TimelineScreen> {
  bool _openingFolder = false;
  ModalRoute<dynamic>? _homeFolderRoute;
  final _nestedFolderScrim =
      ValueNotifier<
        ({ModalRoute<dynamic> folder, ModalRoute<dynamic> detail})?
      >(null);

  void _followNestedFolderScrim(ModalRoute<dynamic> detail) {
    final folder = _homeFolderRoute;
    if (folder == null ||
        folder.barrierColor == null ||
        folder.animation == null ||
        detail.animation == null ||
        NexDesktopScope.isDesktop(context)) {
      return;
    }
    // A route probe reports during build. Only invalidate the small overlay
    // after that frame, never the existing Home depth surface or timeline.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !identical(_homeFolderRoute, folder) ||
          !folder.isActive ||
          !detail.isActive) {
        return;
      }
      _nestedFolderScrim.value = (folder: folder, detail: detail);
    });
    unawaited(
      detail.completed.then<void>((_) {
        if (mounted && identical(_nestedFolderScrim.value?.detail, detail)) {
          _nestedFolderScrim.value = null;
        }
      }),
    );
  }

  @override
  void dispose() {
    _nestedFolderScrim.dispose();
    super.dispose();
  }

  final _folderPanel = GlobalKey<_FolderPanelState>();
  NexNoteDepthSurfaceState? get _folderDepth {
    final panel = _folderPanel.currentContext;
    return panel == null ? null : NexNoteDepthSurfaceState.maybeOf(panel);
  }

  final _noteDepth = GlobalKey<NexNoteDepthSurfaceState>();

  final _skyEdges = landscape.LandscapeEdges();

  Widget _withNoteDepth(_HomeLandscape home) => Stack(
    fit: StackFit.passthrough,
    children: [
      NexNoteDepthSurface(
        key: _noteDepth,
        edgePainter: home.edges?.painter,
        edgeSnapshotPainter: home.edges?.paintBlurMargins,
        edgeSnapshotEnabled: () => home.edges?.visible == true,
        transformKey: const ValueKey('home-note-depth'),
        child: home,
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: ValueListenableBuilder(
            valueListenable: _nestedFolderScrim,
            builder: (context, routes, _) {
              if (routes == null) return const SizedBox.shrink();
              final folder = routes.folder;
              final color = folder.barrierColor!;
              final folderAnimation = folder.animation!;
              final detailAnimation = routes.detail.animation!;
              return AnimatedBuilder(
                animation: Listenable.merge([folderAnimation, detailAnimation]),
                builder: (context, _) {
                  final base =
                      color.a *
                      folder.barrierCurve.transform(folderAnimation.value);
                  final progress = NexMotion.curve.transform(
                    detailAnimation.value,
                  );
                  final target = (base * (1 + progress)).clamp(0.0, 1.0);
                  // The existing folder barrier still paints over this layer.
                  // Solve source-over alpha instead of simply stacking 45%.
                  final alpha = base >= 1 ? 0.0 : (target - base) / (1 - base);
                  return ColoredBox(
                    key: const ValueKey('nested-folder-home-scrim'),
                    color: color.withValues(alpha: alpha),
                  );
                },
              );
            },
          ),
        ),
      ),
    ],
  );
}
