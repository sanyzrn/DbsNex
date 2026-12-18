import 'package:flutter/widgets.dart';

import '../tokens/nex_tokens.dart';

/// One stationary rounded edge for the body of a page.
///
/// Wrap the existing scroll view (and its in-body overlays), not individual
/// cards. Fixed bars, padding, scroll physics and short-page layout belong to
/// the page and are not changed by the frame.
class NexScrollFrame extends StatelessWidget {
  const NexScrollFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(NexRadius.xl)),
    child: child,
  );
}
