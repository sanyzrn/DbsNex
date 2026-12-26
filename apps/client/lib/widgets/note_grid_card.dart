import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../desktop/desktop_note_card.dart' show nexSplitNoteText;
import '../platform/link_art.dart';
import '../platform/tile_previews.dart';
import 'card_audio.dart';
import 'code_language_button.dart';
import 'card_link.dart';
import 'parallax_image.dart';
import '../l10n/app_localizations.dart';

part 'note_grid_body.dart';
part 'note_grid_media.dart';
part 'note_grid_link.dart';
part 'note_grid_rows.dart';

const _gridBorderReserve = 2.0;
const _gridPickTarget = 40.0;
const _gridVoiceStrip = 44.0;
const _gridFullVoiceStrip = 56.0;
const _gridSiteMark = 34.0;

/// How a grid tile is laid out at each card size (Settings → Appearance →
/// Card size): how many fit across, how tall a row is, and how large the
/// round mark is. Compact is three to a row on a phone; the others two.
@immutable
class NexGridMetrics {
  const NexGridMetrics._({
    required this.minColumns,
    required this.tileWidth,
    required this.height,
    required this.padding,
    required this.disc,
    required this.showKind,
  });

  final int minColumns;

  /// The width a tile is drawn for; a wider window fits more of them.
  final double tileWidth;

  /// A row's height at the reader's own text size of 1.
  final double height;
  final double padding;
  final double disc;

  /// Whether the kind's name sits beside the mark. A third of a phone is
  /// too narrow for it; the mark alone says it there.
  final bool showKind;

  bool get hasAdaptiveRows => identical(this, _standard);

  static const _compact = NexGridMetrics._(
    minColumns: 3,
    tileWidth: 130,
    height: 172,
    padding: NexSpacing.sm + 2,
    disc: 30,
    showKind: false,
  );
  static const _standard = NexGridMetrics._(
    minColumns: 2,
    tileWidth: 190,
    height: 208,
    padding: NexSpacing.md - 2,
    disc: 36,
    showKind: true,
  );
  static const _readable = NexGridMetrics._(
    minColumns: 2,
    tileWidth: 230,
    height: 248,
    padding: NexSpacing.md,
    disc: 40,
    showKind: true,
  );

  static NexGridMetrics of(BuildContext context) =>
      switch (NexCardDensity.of(context)) {
        NexCardDensity.compact => _compact,
        NexCardDensity.standard => _standard,
        NexCardDensity.readable => _readable,
      };

  /// How many tiles fit across [width].
  int columnsFor(double width) =>
      (width / tileWidth).floor().clamp(minColumns, 8);

  /// The row height at the reader's text size, so larger text gets taller
  /// tiles rather than fewer words.
  double heightFor(BuildContext context) =>
      _scaleHeight(height, MediaQuery.textScalerOf(context));

  double minimumHeightFor(BuildContext context) => _scaleHeight(
    hasAdaptiveRows ? _shortGridHeight : height,
    MediaQuery.textScalerOf(context),
  );
}

/// A note as a tile in the timeline's grid view (2.6.27, reworked in 2.6.28).
///
/// A soft wash of the note kind's own colour — the accent's fan that tints the
/// list's icons — fading across the tile; the kind's round mark and the
/// attachment count at the top; then as much of the note as fits:
/// its words, the open items of a checklist, the photo itself,
/// a voice note's length, a link's site; and at the foot the reminder with
/// its time, and when it was last touched.
///
/// Everything a card does in the list it does here: a tap opens the note, a
/// hold opens its menu, and a tap on the round mark picks it.
class NexNoteGridCard extends StatelessWidget {
  const NexNoteGridCard({
    super.key,
    required this.note,
    required this.strings,
    required this.onTap,
    this.onLeadingTap,
    this.selected,
    this.ringing = false,
    this.cardOutline,
    this.photos,
    this.previewWidth,
    this.listMarkers = false,
    this.onToggleItem,
  });

  final Note note;
  final NexCardStrings strings;
  final VoidCallback? onTap;

  /// A photo note's other pictures, for a collage tile (2.8.2). Without it a
  /// photo note shows its first picture alone.
  final NexTilePhotos? photos;

  /// Set by the full-width list. Words wrap to content, media keep a frame
  /// and use this width for their decode budget.
  final double? previewWidth;

  /// Uses the circular list markers on a Readable full-width tile.
  final bool listMarkers;

  /// Ticks or unticks a checklist's item, by its place in the list (2.8.2).
  /// Without it the items are only shown.
  final ValueChanged<int>? onToggleItem;

  /// A tap on the round mark: picks the note, or puts it back.
  final VoidCallback? onLeadingTap;

  /// Null when nothing is being picked; otherwise whether this one is.
  final bool? selected;
  final bool ringing;
  final Widget? cardOutline;

  static const listChecklistRows = 3;

  /// The height every tile in a row shares, at the reader's text size.
  static double heightFor(BuildContext context) =>
      NexGridMetrics.of(context).heightFor(context);

  @override
  Widget build(BuildContext context) {
    final cover = note.cardCover;
    if (cover == null) return _uncovered(context);
    return NexCoveredNoteCard(
      cover: cover,
      radius: NexCardAppearance.of(context).radiusFor(NexRadius.xl),
      emptyLabel: strings.noteOfType(note.type.name),
      onTap: onTap,
      selected: selected,
      cardOutline: cardOutline,
      sizingChild: _uncovered,
    );
  }

  Widget _uncovered(BuildContext context) => note.type == NoteType.link
      // A link's picture can arrive after its tile is built (2.8.3).
      ? ListenableBuilder(
          listenable: NexLinkArt.instance,
          builder: (context, _) => _card(context),
        )
      : _card(context);

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final appearance = NexCardAppearance.of(context);
    final radius = appearance.radiusFor(NexRadius.xl);
    final metrics = NexGridMetrics.of(context);
    final picked = selected ?? false;
    // The wash of the kind's colour, shared with the list card (2.7.0):
    // kept low on purpose, tinted paper rather than a fill (2.6.29).
    final wash = nexNoteWash(
      note.type.wireName,
      scheme,
      picked: picked,
      appearance: appearance,
    );
    final (:tint, :from, :to, :muted, :outline, :primaryInk, :kindInk) = wash;
    final ink = kindInk;
    final content = _gridWords(note, strings);
    final l10n = AppLocalizations.of(context);
    final snippet = note.snippetPreview;
    final kind = snippet == null
        ? l10n.noteType(note.type.wireName)
        : nexCodeLanguageLabel(
            context,
            snippet.language,
            rawLanguage: snippet.rawLanguage,
          );
    final showKind =
        metrics.showKind && (note.type != NoteType.text || snippet != null);
    final highContrast = MediaQuery.highContrastOf(context);
    // The edge sits inside the tile, and a border inside insets what it
    // holds by its width — so the picked edge (2 px) used to move every line
    // of a tile, and drop one, the moment it was picked (2.7.2). The
    // padding below makes up the difference: the words sit at the same
    // place in every state, and only the edge changes.
    final edge = nexNoteCardEdge(
      scheme,
      tint,
      appearance,
      picked: picked,
      highContrast: highContrast,
      ground: from,
    );
    final art = note.type == NoteType.link
        ? NexLinkArt.instance.of(note.id)
        : null;
    final backdrop = art?.cover != null
        ? NexTileBackdrop.link
        : nexTileBackdropOf(note, collages: photos != null);
    final label = [
      snippet == null
          ? strings.noteOfType(note.type.name)
          : '${l10n.code} · $kind',
      content.title.isNotEmpty ? content.title : content.body,
      if (listMarkers && note.attachmentCount > 0)
        strings.attachedLabel(note.attachmentCount),
      if (note.dueAt case final due?)
        strings.dueDescription?.call(due, note.dueRepeat) ??
            strings.dueLabel?.call(due, note.dueRepeat) ??
            '',
      strings.relativeTime(nexRelativeTimeOf(note.updatedAt)),
    ].where((part) => part.isNotEmpty).join('. ');
    final flowing = previewWidth != null;
    final inline =
        flowing &&
        (note.type == NoteType.text ||
            note.type == NoteType.link ||
            note.hasNamedFile && !note.isAudioMedia);
    final contentBody = _Body(
      note: note,
      title: content.title,
      body: content.body,
      strings: strings,
      tint: tint,
      muted: muted,
      outline: outline,
      onToggleItem: onToggleItem,
    );
    final body = NexCardPart.preview.wrap(
      context,
      flowing ? contentBody : ClipRect(child: contentBody),
    );
    // The tile as words: every kind but a picture, and a file whose picture
    // could not be read.
    Widget baseWords(BuildContext context) => Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: ShapeDecoration(
          color: appearance.gradient ? null : from,
          gradient: appearance.gradient
              ? LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [from, to],
                )
              : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: edge,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Padding(
            padding: EdgeInsets.all(
              metrics.padding + _gridBorderReserve - edge.width,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Top(
                  note: note,
                  kind: showKind ? kind : null,
                  tint: tint,
                  ink: ink,
                  muted: muted,
                  disc: metrics.disc,
                  selected: selected,
                  ringing: ringing,
                  strings: strings,
                  orbitGround: listMarkers ? from : null,
                  onPick: onLeadingTap,
                  preview: !inline
                      ? null
                      : snippet == null
                      ? body
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              kind,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: ink,
                              ),
                            ),
                            body,
                          ],
                        ),
                ),
                if (!inline) ...[
                  SizedBox(height: metrics.padding * 0.8),
                  if (flowing) body else Expanded(child: body),
                ],
                const SizedBox(height: NexSpacing.xs),
                NexCardPart.foot.wrap(
                  context,
                  _Foot(
                    note: note,
                    strings: strings,
                    roomForBoth: metrics.showKind,
                    ground: from,
                    muted: muted,
                    listMarkers: listMarkers,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Widget words(BuildContext context) {
      final child = baseWords(context);
      if (appearance.tintPercent == null ||
          (primaryInk == scheme.onSurface &&
              muted == scheme.onSurfaceVariant)) {
        return child;
      }
      return Theme(
        data: theme.copyWith(
          colorScheme: scheme.copyWith(
            onSurface: primaryInk,
            onSurfaceVariant: muted,
          ),
          textTheme: theme.textTheme.apply(
            bodyColor: primaryInk,
            displayColor: primaryInk,
          ),
        ),
        child: child,
      );
    }

    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      explicitChildNodes: true,
      child: NexNoteEmojiBadge(
        emoji: note.emoji,
        cardOutline: cardOutline,
        child: backdrop == NexTileBackdrop.none
            ? words(context)
            : _MediaTile(
                key: ValueKey('grid-media-${note.id}'),
                note: note,
                backdrop: backdrop,
                kind: kind,
                tint: tint,
                edge: edge,
                metrics: metrics,
                previewWidth: previewWidth,
                listMarkers: listMarkers,
                strings: strings,
                selected: selected,
                ringing: ringing,
                onTap: onTap,
                onLeadingTap: onLeadingTap,
                photos: photos,
                fallback: words,
              ),
      ),
    );
  }
}

/// The round mark, the kind's name, and the note's marks.
class _Top extends StatelessWidget {
  const _Top({
    required this.note,
    required this.kind,
    required this.tint,
    required this.ink,
    required this.muted,
    required this.disc,
    required this.selected,
    required this.ringing,
    required this.strings,
    required this.onPick,
    this.orbitGround,
    this.preview,
  });

  final Note note;
  final String? kind;
  final Color tint;
  final Color ink;
  final Color muted;
  final double disc;
  final bool? selected;
  final bool ringing;
  final NexCardStrings strings;
  final Color? orbitGround;
  final VoidCallback? onPick;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final marks = orbitGround != null
        ? const <Widget>[]
        : <Widget>[
            if (note.attachmentCount > 0)
              Icon(Icons.attach_file, size: 15, color: muted),
          ];
    return Row(
      children: [
        NexCardPart.mark.wrap(
          context,
          _Mark(
            note: note,
            tint: tint,
            size: disc,
            selected: selected,
            ringing: ringing,
            label: strings.selectLabel,
            onTap: onPick,
            orbitStrings: strings,
            orbitGround: orbitGround,
          ),
        ),
        if (preview case final content?) ...[
          const SizedBox(width: NexSpacing.contentGap),
          Expanded(child: content),
        ] else if (kind case final kind?) ...[
          const SizedBox(width: NexSpacing.sm),
          Expanded(
            child: Text(
              kind,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ] else
          const Spacer(),
        for (final mark in marks) ...[
          const SizedBox(width: 3),
          ExcludeSemantics(child: mark),
        ],
      ],
    );
  }
}

/// The reminder with its time, the tags, and when the note was last touched.
/// Whether a reminder's full label fits its row, remembered across builds —
/// the same shape as `_lineHeights` in note_grid_body.dart. A tile rebuilt
/// for anything but its words used to lay the label out again to answer the
/// same question; keys compare [TextStyle] by value.
final Map<Record, bool> _footFits = {};

class _Foot extends StatelessWidget {
  const _Foot({
    required this.note,
    required this.strings,
    required this.roomForBoth,
    required this.ground,
    required this.muted,
    required this.listMarkers,
  });

  final Color muted;
  final bool listMarkers;

  /// The tile's wash, which the reminder's words are read on.
  final Color ground;

  final Note note;
  final NexCardStrings strings;

  /// Whether the reminder and the time both fit. A compact tile is a third
  /// of a phone: there the reminder, with its time, has the foot to itself.
  final bool roomForBoth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.labelSmall?.copyWith(color: muted);
    final due = note.dueAt;
    final full = due == null
        ? null
        : strings.dueLabel?.call(due, note.dueRepeat);
    Widget? reminder;
    if (due != null && (!listMarkers || full != null)) {
      // The list card's colours: a reminder still ahead in the accent, one
      // that has already rung in the quiet outline.
      final upcoming =
          note.dueRepeat != NoteRepeat.once ||
          due.isAfter(DateTime.now().toUtc());
      // Read on the pill, which is the colour over the tile's wash.
      final base = upcoming ? scheme.primary : muted;
      final color = nexReadableOn(
        base,
        Color.alphaBlend(base.withValues(alpha: 0.12), ground),
      );
      final short = strings.dueCompactLabel?.call(due, note.dueRepeat);
      reminder = ExcludeSemantics(
        child: Container(
          key: const ValueKey('grid-reminder'),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(NexRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!listMarkers)
                Icon(
                  note.dueClears
                      ? Icons.auto_delete_outlined
                      : note.dueRepeat == NoteRepeat.once
                      ? Icons.notifications_active_outlined
                      : Icons.repeat_rounded,
                  size: 13,
                  color: color,
                ),
              if (full != null) ...[
                if (!listMarkers) const SizedBox(width: 4),
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final style = small?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w700,
                      );
                      final scaler = MediaQuery.textScalerOf(context);
                      final locale = Localizations.maybeLocaleOf(context);
                      final direction = Directionality.of(context);
                      final width = constraints.maxWidth;
                      final key = (
                        full,
                        width,
                        style,
                        scaler,
                        locale,
                        direction,
                      );
                      final known = _footFits[key];
                      final bool fits;
                      if (known != null) {
                        fits = known;
                      } else {
                        if (_footFits.length >= 300) {
                          // Keep the labels on screen; clearing the whole map
                          // made each of their tiles measure the same text
                          // again on the next build.
                          for (final oldest
                              in _footFits.keys.take(75).toList()) {
                            _footFits.remove(oldest);
                          }
                        }
                        final painter = TextPainter(
                          text: TextSpan(text: full, style: style),
                          textScaler: scaler,
                          textDirection: direction,
                          locale: locale,
                          maxLines: 1,
                        )..layout();
                        fits = painter.width <= width;
                        painter.dispose();
                        _footFits[key] = fits;
                      }
                      return Text(
                        fits || short == null ? full : short,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final tags = listMarkers ? const <Tag>[] : note.tags.take(3).toList();
    final tagDots = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final tag in tags)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: nexParseTagColor(tag.color) ?? scheme.outline,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
    // The tags' dots stay beside a reminder (2.8.4): a reminder used to
    // take their place, so a tile with one lost its tags' colours.
    final start = reminder == null
        ? tagDots
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tags.isNotEmpty) ...[tagDots, const SizedBox(width: 2)],
              Flexible(child: reminder),
            ],
          );
    // Both ends take only what they need, the reminder first; the time
    // stays at the far edge and gives way only when the row is full.
    if (reminder != null && !roomForBoth) {
      return Align(alignment: AlignmentDirectional.centerStart, child: start);
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(flex: 3, child: start),
        const SizedBox(width: NexSpacing.xs),
        Flexible(
          child: Text(
            strings.relativeTime(nexRelativeTimeOf(note.updatedAt)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: small,
          ),
        ),
      ],
    );
  }
}

/// The round mark: the kind's icon on a light disc, a tick while picked.
class _Mark extends StatelessWidget {
  const _Mark({
    required this.note,
    required this.tint,
    required this.size,
    required this.selected,
    required this.ringing,
    required this.label,
    required this.onTap,
    required this.orbitStrings,
    required this.orbitGround,
  });

  final Note note;
  final Color tint;
  final double size;
  final bool? selected;
  final bool ringing;
  final String label;
  final VoidCallback? onTap;
  final NexCardStrings orbitStrings;
  final Color? orbitGround;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final picked = selected ?? false;
    final icon = picked
        ? Icons.check_rounded
        : ringing
        ? Icons.notifications_active_rounded
        // The site has its own mark by its name below. This is the link
        // selection control, so it keeps the link glyph.
        : note.type == NoteType.link
        ? nexNoteTypeIcon(note.type.wireName)
        : null;
    final ink = picked ? scheme.onPrimary : tint;
    final glyphSize = size * 0.52;
    final decoration = BoxDecoration(
      shape: BoxShape.circle,
      color: picked
          ? scheme.primary
          : scheme.surfaceContainerLowest.withValues(alpha: 0.9),
      border: selected == false
          ? Border.all(color: scheme.outline, width: 1.5)
          : null,
    );
    final glyph = icon == null
        ? NexNoteCardGlyph(note, size: glyphSize, color: ink)
        : Icon(icon, size: glyphSize, color: ink);
    // Avoid allocating an AnimationController + Ticker for every grid card
    // scrolled into view when selection mode is inactive.
    final disc = selected == null
        ? Container(
            width: size,
            height: size,
            decoration: decoration,
            child: glyph,
          )
        : AnimatedContainer(
            duration: NexMotion.of(context, NexMotion.fast),
            width: size,
            height: size,
            decoration: decoration,
            child: glyph,
          );
    final markedDisc = switch (orbitGround) {
      final ground? => NexNoteMarkerOrbit(
        note: note,
        strings: orbitStrings,
        backgroundColor: ground,
        side: size,
        child: disc,
      ),
      null => disc,
    };
    final tap = onTap;
    if (tap == null) return markedDisc;
    // A touch target of at least 40 even where the disc is smaller.
    final target = math.max(_gridPickTarget, size);
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      child: InkResponse(
        key: ValueKey('note-pick-${note.id}'),
        onTap: tap,
        customBorder: const CircleBorder(),
        radius: target / 2 + 2,
        child: SizedBox.square(
          dimension: target,
          child: Center(child: markedDisc),
        ),
      ),
    );
  }
}

/// Grid columns follow the actual sliver width without rebuilding on scroll.
class NexGridColumnsDelegate extends SliverGridDelegate {
  const NexGridColumnsDelegate({
    required this.metrics,
    required this.mainAxisExtent,
    this.rows,
  });

  final NexGridMetrics metrics;
  final double mainAxisExtent;
  final NexGridRows? rows;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) =>
      rows?._layoutFor(
        constraints.crossAxisExtent,
        axisDirectionIsReversed(constraints.crossAxisDirection),
      ) ??
      SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: metrics.columnsFor(constraints.crossAxisExtent),
        mainAxisExtent: mainAxisExtent,
        crossAxisSpacing: NexSpacing.sm,
        mainAxisSpacing: NexSpacing.sm,
      ).getLayout(constraints);

  @override
  bool shouldRelayout(NexGridColumnsDelegate oldDelegate) =>
      !identical(oldDelegate.metrics, metrics) ||
      oldDelegate.mainAxisExtent != mainAxisExtent ||
      !identical(oldDelegate.rows, rows);
}
