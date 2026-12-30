part of '../timeline_screen.dart';

mixin _TimelineNoteDepth on State<TimelineScreen> {
  bool _openingFolder = false;
  final _folderPanel = GlobalKey<_FolderPanelState>();
  NexNoteDepthSurfaceState? get _folderDepth {
    final panel = _folderPanel.currentContext;
    return panel == null ? null : NexNoteDepthSurfaceState.maybeOf(panel);
  }

  final _noteDepth = GlobalKey<NexNoteDepthSurfaceState>();

  final _skyEdges = landscape.LandscapeEdges();

  Widget _withNoteDepth(_HomeLandscape home) => NexNoteDepthSurface(
    key: _noteDepth,
    edgePainter: home.edges?.painter,
    edgeSnapshotPainter: home.edges?.paintBlurMargins,
    edgeSnapshotEnabled: () => home.edges?.visible == true,
    transformKey: const ValueKey('home-note-depth'),
    child: home,
  );
}
