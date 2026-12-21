part of '../timeline_screen.dart';

mixin _TimelineNoteDepth on State<TimelineScreen> {
  final _noteDepth = GlobalKey<NexNoteDepthSurfaceState>();

  Widget _withNoteDepth(Widget home) => NexNoteDepthSurface(
    key: _noteDepth,
    transformKey: const ValueKey('home-note-depth'),
    child: home,
  );
}
