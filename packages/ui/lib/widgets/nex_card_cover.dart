import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';

import '../tokens/nex_text_direction.dart';
import '../tokens/nex_tokens.dart';
import 'nex_card_parts.dart';

/// The same solid face on a covered timeline card and in its live preview.
/// No inferred colors or note data: both pigments and the text are the
/// person's choice.
class NexCardCoverFace extends StatelessWidget {
  const NexCardCoverFace({
    super.key,
    required this.cover,
    required this.radius,
    this.onTap,
    this.selected,
    this.contentPadding = const EdgeInsets.all(NexSpacing.sm),
  });

  final NoteCardCover cover;
  final double radius;
  final EdgeInsetsGeometry contentPadding;
  final VoidCallback? onTap;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: nexParseTagColor(cover.background)!,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: selected == true
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: contentPadding,
          child: Center(
            child: LayoutBuilder(
              builder: (_, constraints) => FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                  child: Text(
                    cover.text,
                    textDirection: nexDirectionOf(cover.text),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: nexParseTagColor(cover.foreground),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Preserves the uncovered card's exact geometry in variable-height lists.
/// Fixed-size slots don't build the hidden note at all; flexible slots use
/// their original layout but suppress paint, touch and accessibility nodes.
/// A cover is presentation only, not a way of locking a note.
class NexCoveredNoteCard extends StatelessWidget {
  const NexCoveredNoteCard({
    super.key,
    required this.cover,
    required this.radius,
    required this.sizingChild,
    required this.emptyLabel,
    this.onTap,
    this.selected,
    this.cardOutline,
  });

  final NoteCardCover cover;
  final double radius;
  final WidgetBuilder sizingChild;
  final String emptyLabel;
  final VoidCallback? onTap;
  final bool? selected;
  final Widget? cardOutline;

  @override
  Widget build(BuildContext context) {
    final face = Semantics(
      button: onTap != null,
      selected: selected,
      label: cover.text.isEmpty ? emptyLabel : null,
      child: NexCardCoverFace(
        key: const ValueKey('note-card-cover'),
        cover: cover,
        radius: radius,
        selected: selected,
        onTap: onTap,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final fixed = constraints.hasTightWidth && constraints.hasTightHeight;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            if (fixed)
              SizedBox.expand(child: face)
            else ...[
              IgnorePointer(
                child: ExcludeSemantics(
                  child: ExcludeFocus(
                    child: TickerMode(
                      enabled: false,
                      child: Opacity(
                        opacity: 0,
                        child: NexCardParts(
                          wrap: (_, child) => child,
                          child: Builder(builder: sizingChild),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: face),
            ],
            if (cardOutline case final outline?)
              Positioned.fill(child: IgnorePointer(child: outline)),
          ],
        );
      },
    );
  }
}
