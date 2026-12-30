import 'package:flutter/widgets.dart';

/// ModalRoute supplies a fresh focus and gesture wrapper on every tick.
/// Forward it at the leaf so the surrounding, animation-driven transition
/// can keep its identity without freezing pointer or focus handling.
class NexTransitionContent extends InheritedWidget {
  const NexTransitionContent({
    super.key,
    required this.content,
    required super.child,
  });

  final Widget content;

  static const Widget slot = _Slot();

  @override
  bool updateShouldNotify(NexTransitionContent oldWidget) =>
      !identical(content, oldWidget.content);
}

class _Slot extends StatelessWidget {
  const _Slot();

  @override
  Widget build(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NexTransitionContent>()!
      .content;
}
