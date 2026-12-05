import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

/// Shared outer surface for video shown in a note.
class NexInlineVideoFrame extends StatelessWidget {
  const NexInlineVideoFrame({
    super.key,
    required this.surfaceKey,
    required this.child,
  });

  final Key surfaceKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: surfaceKey,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
