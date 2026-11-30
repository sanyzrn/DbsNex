part of '../timeline_screen.dart';

/// The current note id and the mounted outlines that can react to a change.
class _LastViewed {
  String? _id;
  int _backgroundEpoch = 0;
  final _listeners = <String, Set<VoidCallback>>{};

  bool isCurrent(String id) => _id == id;
  int get backgroundEpoch => _backgroundEpoch;

  void clearOnBackground() {
    _backgroundEpoch++;
    mark(null);
  }

  void mark(String? id) {
    final previous = _id;
    if (previous == id) return;
    _id = id;
    for (final listener in _listeners[previous] ?? const <VoidCallback>{}) {
      listener();
    }
    for (final listener in _listeners[id] ?? const <VoidCallback>{}) {
      listener();
    }
  }

  void listen(String id, VoidCallback listener) =>
      (_listeners[id] ??= {}).add(listener);

  void unlisten(String id, VoidCallback listener) {
    final listeners = _listeners[id];
    listeners?.remove(listener);
    if (listeners?.isEmpty ?? false) _listeners.remove(id);
  }
}

extension _TimelineViewedCard on TimelineScreenState {
  Widget _viewedCard(
    Note note,
    Widget child, {
    required double radius,
    EdgeInsets insets = EdgeInsets.zero,
  }) {
    // Give selection and high-contrast borders their own, unobscured edge.
    final selected = _selecting && _selected.contains(note.id);
    final inside = selected
        ? 2.0
        : MediaQuery.highContrastOf(context)
        ? 1.5
        : 0.0;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          left: insets.left + inside,
          top: insets.top + inside,
          right: insets.right + inside,
          bottom: insets.bottom + inside,
          child: _LastViewedOutline(
            key: ValueKey('last-viewed-outline-${note.id}'),
            viewed: _lastViewed,
            noteId: note.id,
            radius: radius - inside,
          ),
        ),
      ],
    );
  }
}

class _LastViewedOutline extends StatefulWidget {
  const _LastViewedOutline({
    super.key,
    required this.viewed,
    required this.noteId,
    required this.radius,
  });

  final _LastViewed viewed;
  final String noteId;
  final double radius;

  @override
  State<_LastViewedOutline> createState() => _LastViewedOutlineState();
}

class _LastViewedOutlineState extends State<_LastViewedOutline> {
  bool _animateIn = false;

  @override
  void initState() {
    super.initState();
    widget.viewed.listen(widget.noteId, _changed);
  }

  @override
  void didUpdateWidget(_LastViewedOutline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewed == widget.viewed &&
        oldWidget.noteId == widget.noteId) {
      return;
    }
    oldWidget.viewed.unlisten(oldWidget.noteId, _changed);
    widget.viewed.listen(widget.noteId, _changed);
    _animateIn = false;
  }

  void _changed() => setState(() => _animateIn = true);

  @override
  void dispose() {
    widget.viewed.unlisten(widget.noteId, _changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.viewed.isCurrent(widget.noteId)) return const SizedBox.shrink();
    final accent = Theme.of(context).colorScheme.primary;
    final duration = NexMotion.of(context, const Duration(milliseconds: 200));
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(
          begin: _animateIn && duration != Duration.zero ? 0 : 0.35,
          end: 0.35,
        ),
        duration: duration,
        curve: NexMotion.curve,
        builder: (context, alpha, _) => DecoratedBox(
          key: ValueKey('last-viewed-highlight-${widget.noteId}'),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            border: Border.all(color: accent.withValues(alpha: alpha)),
          ),
        ),
      ),
    );
  }
}
