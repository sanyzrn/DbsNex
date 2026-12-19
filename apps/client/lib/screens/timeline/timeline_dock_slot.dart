part of '../timeline_screen.dart';

/// The timeline's floating dock, hidden while a keyboard is up.
///
/// The keyboard dependency lives here, in the FAB slot, rather than in
/// `_screen`. Asking for `viewInsetsOf` in the screen rebuilt its whole tree —
/// the scroll view, every sliver, the header, the filter row and the rail —
/// on each frame of the keyboard's open or close animation. A leaf that only
/// returns the dock or nothing keeps that animation to one small subtree.
class _TimelineDockSlot extends StatelessWidget {
  const _TimelineDockSlot({required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    // Keep the keyboard's flight free of floating controls. Search itself
    // eases the dock out and restores it when the reader returns home.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      ignoring: child == null,
      child: ExcludeSemantics(
        excluding: child == null,
        child: AnimatedSwitcher(
          duration: NexMotion.of(context, NexMotion.standard),
          reverseDuration: NexMotion.of(context, NexMotion.exit),
          switchInCurve: NexMotion.curve,
          switchOutCurve: NexMotion.exitCurve,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.bottomCenter,
            children: [...previous, ?current],
          ),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
