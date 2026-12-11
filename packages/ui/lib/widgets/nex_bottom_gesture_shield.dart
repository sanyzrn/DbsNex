import 'package:flutter/widgets.dart';

import '../tokens/nex_tokens.dart';

/// As the last child of a full-height [Stack], keeps Nex behind the system's
/// bottom gesture area visible without letting a drag there reach the page.
class NexBottomGestureShield extends StatelessWidget {
  const NexBottomGestureShield({super.key});

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    height: nexBottomGestureStrip(context),
    child: const AbsorbPointer(),
  );
}
