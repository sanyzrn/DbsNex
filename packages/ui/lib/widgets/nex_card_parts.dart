import 'package:flutter/widgets.dart';

/// Landmarks shared by the horizontal and stacked note layouts. A timeline
/// can move them independently of the paper as its aspect ratio changes.
/// Elsewhere these calls return the original widgets unchanged.
enum NexCardPart {
  mark,
  preview,
  foot,
  media;

  Widget wrap(BuildContext context, Widget child) =>
      context.dependOnInheritedWidgetOfExactType<NexCardParts>()?.wrap(
        this,
        child,
      ) ??
      child;
}

class NexCardParts extends InheritedWidget {
  const NexCardParts({super.key, required this.wrap, required super.child});

  final Widget Function(NexCardPart part, Widget child) wrap;

  @override
  bool updateShouldNotify(NexCardParts oldWidget) => wrap != oldWidget.wrap;
}
