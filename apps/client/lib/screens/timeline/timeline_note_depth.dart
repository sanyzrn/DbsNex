part of '../timeline_screen.dart';

/// The real Home surface recedes with the note sheet. Using the modal
/// route's own animation also follows a drag and its cancelled spring-back,
/// without changing Home's layout or racing a second animation controller.
mixin _TimelineNoteDepth on State<TimelineScreen> {
  final _noteDepth = ValueNotifier<Animation<double>?>(null);

  // Keep the demo navy on the default palette. Custom accents retain
  // their hue without increasing the brightness or tinting neutral greys.
  Color _noteScrim(BuildContext context) {
    const navy = Color(0x5C051730);
    final prefs = widget.preferences;
    if (prefs.accentSeed == null && prefs.effectiveThemePreset == 'classic') {
      return navy;
    }
    final accent = HSLColor.fromColor(Theme.of(context).colorScheme.primary);
    final tone = HSLColor.fromColor(navy);
    return tone
        .withHue(accent.hue)
        .withSaturation(math.min(accent.saturation, tone.saturation))
        .toColor();
  }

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
        const corner = (NexRadius.xl + NexRadius.pill) / 2;
        final blur = 2.5 * t;
        // A little contrast behind Home keeps its corners visible on flat
        // themes. Leave the filter and clipping disabled while at rest.
        return ColoredBox(
          color: Theme.of(context).colorScheme.onSurface
              .withValues(alpha: .12 * t),
          child: Transform(
            key: const ValueKey('home-note-depth'),
            alignment: Alignment.topCenter,
            transform: Matrix4.diagonal3Values(scale, scale, 1)
              ..setEntry(1, 3, offset * t),
            child: ClipRRect(
              clipBehavior: t == 0 ? Clip.none : Clip.antiAlias,
              borderRadius: BorderRadius.circular(corner * t),
              child: ImageFiltered(
                enabled: t > 0,
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: blur,
                  sigmaY: blur,
                  tileMode: ui.TileMode.clamp,
                ),
                child: child,
              ),
            ),
          ),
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
