import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// The last-opened card's outline, painted over the existing sheet surface.
/// It does not change the surface's geometry, shadow, scrim or rendering.
class NexSheetOutline extends StatelessWidget {
  const NexSheetOutline({
    super.key,
    required this.child,
    this.enabled = true,
    this.panel = false,
  });

  final Widget child;
  final bool enabled;
  final bool panel;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: const ValueKey('nex-picked-sheet-outline'),
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          borderRadius: panel
              ? BorderRadius.circular(NexRadius.lg)
              : const BorderRadius.vertical(top: Radius.circular(NexRadius.xl)),
          side: nexNoteCardEdge(
            scheme,
            scheme.primary,
            NexCardAppearance.of(context),
            picked: true,
            highContrast: MediaQuery.highContrastOf(context),
            ground: scheme.surfaceContainerLowest,
          ),
        ),
      ),
      child: child,
    );
  }
}
