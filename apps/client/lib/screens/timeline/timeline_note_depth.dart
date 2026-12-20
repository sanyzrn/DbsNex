part of '../timeline_screen.dart';

/// The real Home surface recedes with the note sheet. Using the modal
/// route's own animation also follows a drag and its cancelled spring-back,
/// without changing Home's layout or racing a second animation controller.
mixin _TimelineNoteDepth on State<TimelineScreen> {
  final _noteDepth = ValueNotifier<Animation<double>?>(null);

  void _trackNoteDepth(ModalRoute<dynamic> route) {
    final animation = route.animation;
    if (animation == null) return;
    var finished = false;
    // The sheet's builder runs in the Navigator's overlay. Apply outside
    // that build so the existing Home subtree can keep its identity.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !finished) _noteDepth.value = animation;
    });
    unawaited(
      route.completed.then<void>((_) {
        finished = true;
        if (mounted && identical(_noteDepth.value, animation)) {
          _noteDepth.value = null;
        }
      }),
    );
  }

  Widget _withNoteDepth(Widget home) => ValueListenableBuilder(
    valueListenable: _noteDepth,
    child: home,
    builder: (context, animation, child) => AnimatedBuilder(
      animation: animation ?? kAlwaysDismissedAnimation,
      child: child,
      builder: (context, child) {
        final t = MediaQuery.disableAnimationsOf(context)
            ? 0.0
            : NexMotion.moveCurve.transform(animation?.value ?? 0);
        final scale = 1 - .035 * t;
        const offset = (NexSpacing.xs + NexSpacing.sm) / 2;
        return Transform(
          key: const ValueKey('home-note-depth'),
          alignment: Alignment.topCenter,
          transform: Matrix4.diagonal3Values(scale, scale, 1)
            ..setEntry(1, 3, offset * t),
          child: child,
        );
      },
    ),
  );

  @override
  void dispose() {
    _noteDepth.dispose();
    super.dispose();
  }
}
