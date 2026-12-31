part of 'note_card.dart';

/// The note's own words, laid out in the note's own direction.
///
/// Only the text turns. Wrapping the whole card in a [Directionality] also
/// moved the type icon, the date and the tag chips to the other side, so a
/// Persian note came out mirrored against every card around it — the text was
/// right but the card was wrong. Direction here belongs to the paragraph, and
/// the card keeps the layout the interface language gives it.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.note,
    required this.expanded,
    required this.strings,
    required this.lines,
  });
  final NexCardStrings strings;

  final Note note;
  final bool expanded;

  /// The density's complete budget of preview lines.
  final int lines;

  @override
  Widget build(BuildContext context) {
    // A checklist and a link both have a shape worth showing at a glance, and
    // both fit the same two lines every other card gets. Neither is
    // interactive here: the card's own tap opens the note, and a checkbox
    // inside a tappable card is a target inside a target.
    if (note.type == NoteType.checklist && note.checklistItems.isNotEmpty) {
      return _ChecklistPreview(
        items: note.checklistItems,
        expanded: expanded,
        lines: lines,
      );
    }
    if (note.type == NoteType.link) {
      return _LinkPreview(note: note, showSite: expanded || lines > 1);
    }
    if (note.type == NoteType.text) {
      // Source on a card: fixed-width and left to right, but no highlighter.
      // A card is built on every scroll, and colouring the whole of a long
      // snippet to draw two lines of it would make the timeline pay for code
      // nobody is reading. The cap is the card's two lines and then some.
      final snippet = NexCodeSnippet.previewOf(note.displayText ?? '');
      if (snippet != null) {
        return NexCodeText(
          snippet.code,
          language: snippet.language,
          style: NexCardDensity.of(context).previewStyle(Theme.of(context)),
          maxLines: expanded ? nexCardExpandedMaxLines : lines,
          overflow: TextOverflow.ellipsis,
          softWrap: true,
          highlight: false,
        );
      }
    }

    // The card is a picture of the note, not the note: a body someone made
    // bold shows as bold text would, without the asterisks that made it so.
    // Rendering Markdown here instead was considered and is wrong — a card is
    // two lines of a fixed height, and a heading or a list inside one would
    // fight that.
    final text = NexMarkdownText.preview(
      note.displayText ?? strings.noteOfType(note.type.name),
    );
    // Through [NexTextSurface] rather than a `Text` of its own, for the one
    // thing that widget does which a `Text` cannot: give each line of a
    // multi-line note its own direction. One direction over the whole
    // preview is the first line's direction imposed on the rest, so a note
    // that opens in English laid its Persian lines out left to right — and
    // the other way round for a note that opens in Persian, which is why it
    // only ever looked wrong on some cards.
    //
    // A note on one long line is unaffected: it still wraps into the whole
    // budget. Only a note that already has line breaks now spends that
    // budget in its own lines.
    final preview = NexTextSurface(
      text,
      // Two lines — see [nexCardPreviewLines], which the card's fixed height
      // is derived from. One line was enough to tell cards apart and not
      // enough to tell you what a note said: a captured thought is usually a
      // sentence, and a sentence is usually wider than a phone.
      //
      // Expanded, the card grows to the note — up to
      // [nexCardExpandedMaxLines]. The point of asking for it is that the
      // note is longer than two lines and you want to read it without opening
      // anything; the ceiling is there because a note long enough to need
      // scrolling is one the card cannot show anyway, and trying costs the
      // rest of the timeline its place on screen.
      maxLines: expanded
          ? nexCardExpandedMaxLines
          : note.type == NoteType.voice && (note.durationMs ?? 0) > 0
          ? 1
          : lines,
      style: NexCardDensity.of(context).previewStyle(Theme.of(context)),
    );
    // The card already announces its type. Keep real note content reachable,
    // but do not announce the translated empty-media fallback a second time.
    if (note.type == NoteType.voice && (note.durationMs ?? 0) > 0) {
      final seconds = note.durationMs! ~/ 1000;
      final duration =
          strings.durationLabel?.call(note.durationMs!) ??
          '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          preview,
          Text(
            duration,
            textDirection: TextDirection.ltr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      );
    }
    return note.displayText == null
        ? ExcludeSemantics(child: preview)
        : preview;
  }
}

/// The first two items of a checklist, ticked or not, plus what is left over —
/// or all of them, on a card asked to show its whole note.
///
/// Two, because that is what the card has room for — and the two that matter
/// are the ones still to do, so unticked items come first regardless of where
/// they sit in the list. A card showing "milk, bread" you have already bought
/// is a card telling you nothing.
///
/// The ordering holds when expanded too: a seven-item list still leads with
/// what is left to do. That is the same list, not a different view of it —
/// and an expanded card is bounded by [nexCardExpandedMaxLines] like any
/// other, so a hundred-item shopping list carries "+88" on its last line
/// rather than swallowing the timeline.
class _ChecklistPreview extends StatelessWidget {
  const _ChecklistPreview({
    required this.items,
    required this.expanded,
    required this.lines,
  });

  final List<ChecklistItem> items;
  final bool expanded;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final ordered = [
      ...items.where((item) => !item.done),
      ...items.where((item) => item.done),
    ];
    final shown = ordered
        .take(expanded ? nexCardExpandedMaxLines : lines)
        .toList();
    final remaining = ordered.length - shown.length;

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in shown)
            _ChecklistLine(
              item: item,
              // The last visible line carries the overflow count, so the
              // card never grows a third row to say "+3 more".
              trailing: item == shown.last && remaining > 0
                  ? '+$remaining'
                  : null,
            ),
          if (shown.length < lines)
            // Holds the card's height steady when a list has one item, the
            // same way a one-line text note reserves its second line.
            SizedBox(
              height:
                  nexCardPreviewLineHeightFor(context) * (lines - shown.length),
            ),
        ],
      ),
    );
  }
}

class _ChecklistLine extends StatelessWidget {
  const _ChecklistLine({required this.item, this.trailing});

  final ChecklistItem item;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      // Scaled, not 24: the row has to grow with the text inside it, or the
      // card gets taller (see [nexCardHeightFor]) around a line still being
      // squeezed into a box built for the default size.
      height: nexCardPreviewLineHeightFor(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gap = math.min(
            NexSpacing.sm,
            math.max(0.0, (constraints.maxWidth - 16) / 4),
          );
          // The line follows its own words, not the interface's language: a
          // Persian item in an English interface (or the reverse) put the
          // checkbox on the opposite edge from the text it belongs to, with
          // the whole card's width of nothing between them. The words inside
          // already lay out by their own direction; the row now agrees.
          return Row(
            textDirection:
                nexDirectionOf(item.text) ?? Directionality.of(context),
            children: [
              Icon(
                item.done
                    ? Icons.check_box_outlined
                    : Icons.check_box_outline_blank,
                size: 16,
                color: item.done ? scheme.primary : scheme.onSurfaceVariant,
              ),
              SizedBox(width: gap),
              Expanded(
                child: NexTextSurface.line(
                  item.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    // Struck through and dimmed rather than hidden: what you have
                    // already done is part of what the list says.
                    decoration: item.done ? TextDecoration.lineThrough : null,
                    color: item.done ? scheme.onSurfaceVariant : null,
                  ),
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: gap),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        math.max(0, constraints.maxWidth - 16 - gap * 2) * 0.35,
                  ),
                  child: Text(
                    trailing!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// A link note: what the page is called, and which site it is on.
///
/// The host on its own line is the part that stops a list of bookmarks from
/// being unreadable — titles repeat across a site, domains do not.
class _LinkPreview extends StatelessWidget {
  const _LinkPreview({required this.note, required this.showSite});

  final Note note;

  /// Whether the site has its row. Not when the footnote needs it.
  final bool showSite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final host = urlHost(note.linkUrl);
    // Before the page has been read, the URL is the only thing there is to
    // show — which is honest, and better than an empty card that looks broken.
    final headline = NexMarkdownText.preview(
      note.displayText ?? note.linkUrl ?? '',
    );
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            // Same reason as [_ChecklistLine]: the reserved row follows the
            // text size rather than pinning it at the default.
            height: nexCardPreviewLineHeightFor(context),
            child: NexTextSurface.line(
              headline,
              style: NexCardDensity.of(context).previewStyle(theme),
            ),
          ),
          if (showSite)
            SizedBox(
              height: nexCardPreviewLineHeightFor(context),
              child: Row(
                children: [
                  Icon(
                    Icons.public,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: NexSpacing.xs),
                  Expanded(
                    child: Text(
                      host ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
