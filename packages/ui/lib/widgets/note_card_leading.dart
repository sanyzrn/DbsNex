part of 'note_card.dart';

extension on _CardBody {
  Widget _leading(BuildContext context, Color surfaceColor) {
    final leading = _LeadingWithPin(
      note: note,
      strings: strings,
      backgroundColor: surfaceColor,
      ringing: ringing && selected == null,
      selected: selected,
      showDue: showDue,
    );
    final pick = onLeadingTap;
    if (pick == null) return leading;
    return Semantics(
      button: true,
      selected: selected ?? false,
      label: strings.selectLabel,
      child: InkResponse(
        key: ValueKey('note-pick-${note.id}'),
        onTap: pick,
        customBorder: const CircleBorder(),
        radius: NexCardDensity.of(context).leading / 2 + 4,
        child: leading,
      ),
    );
  }
}

/// At most three tag colours sit on the *top arc* of the circular icon.
/// They keep the card's own semantics and never consume preview width.
class _ArcTagDots extends StatelessWidget {
  const _ArcTagDots({
    required this.tags,
    required this.strings,
    required this.backgroundColor,
    required this.side,
  });

  final List<Tag> tags;
  final NexCardStrings strings;
  final Color backgroundColor;
  final double side;

  @override
  Widget build(BuildContext context) {
    final shown = tags.take(nexMaxTagsPerNote).toList();
    // Clear separation for three dots, even at compact density.
    const dotDiameter = 10.0;
    const colorDiameter = 7.5;
    return Semantics(
      container: true,
      label: strings.tagList(
        tags.map((tag) => strings.tagName?.call(tag) ?? tag.name).join(', '),
      ),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: side,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < shown.length; i++)
              Positioned(
                left:
                    _noteOrbitCenter(
                      side,
                      (i - (shown.length - 1) / 2) *
                          (shown.length == 2 ? math.pi / 3 : math.pi / 4),
                      upper: true,
                    ).dx -
                    dotDiameter / 2,
                top:
                    _noteOrbitCenter(
                      side,
                      (i - (shown.length - 1) / 2) *
                          (shown.length == 2 ? math.pi / 3 : math.pi / 4),
                      upper: true,
                    ).dy -
                    dotDiameter / 2,
                child: Container(
                  key: ValueKey('note-tag-dot-$i'),
                  width: dotDiameter,
                  height: dotDiameter,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: backgroundColor,
                  ),
                  child: Container(
                    width: colorDiameter,
                    height: colorDiameter,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: nexParseTagColor(shown[i].color),
                      border: shown[i].color == null
                          ? Border.all(
                              color: Theme.of(context).colorScheme.outline,
                              width: 1,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Leading extends StatelessWidget {
  const _Leading({required this.note});
  final Note note;
  @override
  Widget build(BuildContext context) {
    final uri = note.mediaUri;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    if (note.type == NoteType.photo && uri != null) {
      final size = NexCardDensity.of(context).leading;
      final cacheWidth = (size * ratio).round();
      return ClipRRect(
        // The photo shares the same circular outline as every note type.
        borderRadius: BorderRadius.circular(size / 2),
        child: Image.file(
          File(uri),
          width: size,
          height: size,
          cacheWidth: cacheWidth,
          // Decode at this width and keep the source aspect ratio. BoxFit
          // crops the resulting image into the square without stretching it.
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const _IconBox(Icons.image_not_supported_outlined, type: 'photo'),
        ),
      );
    }
    if (note.hasNamedFile ||
        note.type == NoteType.link ||
        note.snippetPreview != null) {
      return _IconBox.note(note);
    }
    return _IconBox(
      nexNoteTypeIcon(note.type.wireName),
      type: note.type.wireName,
    );
  }
}

/// The leading glyph, with a pin badge on it when the note is held in place.
///
/// A glance is the whole point: which one card, among many, is pinned. That
/// used to be a bare 14px glyph floated into the card's top corner by a Stack
/// — outside the card's own padding, crowding its corner radius, attached to
/// nothing. A badge on the leading square is the same information sitting on
/// an object that is already there, which is what makes it read as part of the
/// card rather than as something dropped on top of it.
class _LeadingWithPin extends StatefulWidget {
  const _LeadingWithPin({
    required this.note,
    required this.strings,
    required this.backgroundColor,
    this.ringing = false,
    this.selected,
    this.showDue = true,
  });
  final Note note;
  final NexCardStrings strings;
  final Color backgroundColor;
  final bool ringing;
  final bool? selected;
  final bool showDue;

  @override
  State<_LeadingWithPin> createState() => _LeadingWithPinState();
}

class _LeadingWithPinState extends State<_LeadingWithPin>
    with SingleTickerProviderStateMixin {
  // No ticker until a real marker change; scrolling does not replay a pulse.
  AnimationController? _pulse;

  Object _markers(Note note) => (
    note.pinnedAt != null,
    Object.hashAll(note.tags.map((tag) => (tag.id, tag.color))),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe only once a marker changes (didUpdateWidget). Idle cards
    // have no pulse to stop when the route above them changes TickerMode.
    if (_pulse == null) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _pulse?.stop();
      _pulse?.value = 1;
    }
  }

  @override
  void didUpdateWidget(_LeadingWithPin old) {
    super.didUpdateWidget(old);
    if (old.note.id != widget.note.id ||
        _markers(old.note) == _markers(widget.note)) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _pulse?.stop();
      _pulse?.value = 1;
      return;
    }
    final pulse = _pulse ??= AnimationController(
      vsync: this,
      duration: NexMotion.pop,
    );
    pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = _LeadingMarkers(
      note: widget.note,
      strings: widget.strings,
      backgroundColor: widget.backgroundColor,
      ringing: widget.ringing,
      selected: widget.selected,
      showDue: widget.showDue,
    );
    final pulse = _pulse;
    if (pulse == null) return child;
    return AnimatedBuilder(
      animation: pulse,
      child: child,
      builder: (context, child) {
        final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : pulse.value;
        return Transform.scale(
          key: ValueKey('note-marker-pulse-${widget.note.id}'),
          scale: 1 + 0.08 * 4 * t * (1 - t),
          child: child,
        );
      },
    );
  }
}

/// Every marker shares one fixed center, whether or not statuses exist.
Offset _noteOrbitCenter(double side, double angle, {required bool upper}) {
  final radius = side / 2;
  return Offset(
    radius + radius * math.sin(angle),
    radius + (upper ? -1 : 1) * radius * math.cos(angle),
  );
}

/// With three statuses, fit their full hit areas inside the leading square.
double _noteStatusBadgeSize(double side, int count) {
  final normal = side <= NexCardDensity.compact.leading
      ? 14.0
      : side <= NexCardDensity.standard.leading
      ? 16.0
      : 18.0;
  // Three badges need a little breathing room around the lower arc,
  // including the compact 40px circle. Larger badges remain unchanged.
  return count == 3 ? math.min(normal, side / 3 - 2) : normal;
}

class _LeadingMarkers extends StatelessWidget {
  const _LeadingMarkers({
    required this.note,
    required this.strings,
    required this.backgroundColor,
    this.ringing = false,
    this.selected,
    this.showDue = true,
  });

  final Note note;
  final NexCardStrings strings;
  final Color backgroundColor;
  final bool ringing;
  final bool? selected;
  final bool showDue;

  @override
  Widget build(BuildContext context) {
    final leading = selected != null
        ? _PickMark(
            picked: selected!,
            note: note,
            backgroundColor: backgroundColor,
          )
        : ringing
        ? const _RingingBell()
        : _Leading(note: note);
    return NexNoteMarkerOrbit(
      note: note,
      strings: strings,
      backgroundColor: backgroundColor,
      side: NexCardDensity.of(context).leading,
      showDue: showDue,
      child: leading,
    );
  }
}

/// List-card tag dots and statuses around a circular leading icon.
class NexNoteMarkerOrbit extends StatelessWidget {
  const NexNoteMarkerOrbit({
    super.key,
    required this.note,
    required this.strings,
    required this.backgroundColor,
    required this.side,
    required this.child,
    this.showDue = true,
  });

  final Note note;
  final NexCardStrings strings;
  final Color backgroundColor;
  final double side;
  final bool showDue;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasStatuses =
        (showDue && note.dueAt != null) || note.attachmentCount > 0;
    return SizedBox.square(
      key: const ValueKey('note-leading-orbit'),
      dimension: side,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Status badges do not move the type, selection or ringing circle.
          KeyedSubtree(
            key: const ValueKey('note-main-circle'),
            child: KeyedSubtree(
              key: const ValueKey('note-main-circle-paint'),
              child: child,
            ),
          ),
          if (note.tags.isNotEmpty)
            _ArcTagDots(
              tags: note.tags,
              strings: strings,
              backgroundColor: backgroundColor,
              side: side,
            ),
          if (hasStatuses)
            _CardStatusMarks(
              note: note,
              strings: strings,
              backgroundColor: backgroundColor,
              due: showDue ? note.dueAt : null,
              side: side,
            ),
        ],
      ),
    );
  }
}

/// The selection keeps the exact same circle and orbit of badges.
/// A picked card uses a check; an unpicked card keeps its type icon and a
/// small selection ring on the left, away from the top tags.
class _PickMark extends StatelessWidget {
  const _PickMark({
    required this.picked,
    required this.note,
    required this.backgroundColor,
  });

  final bool picked;
  final Note note;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final side = NexCardDensity.of(context).leading;
    if (picked) {
      return Container(
        width: side,
        height: side,
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check_rounded, color: scheme.onPrimary),
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _Leading(note: note),
        PositionedDirectional(
          start: -6,
          top: (side - 18) / 2,
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: backgroundColor,
              border: Border.all(color: scheme.outline, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// The type's glyph on a wash of the type's colour — see [nexNoteTypeTint].
///
/// High contrast keeps the plain square and the full-strength ink: a tinted
/// glyph on a tinted ground is the colour doing the work, and that mode is
/// for when colour is not enough.
class _IconBox extends StatelessWidget {
  const _IconBox(this.icon, {required this.type}) : note = null;
  _IconBox.note(Note this.note) : type = note.type.wireName, icon = null;

  final IconData? icon;
  final Note? note;

  /// The note type's wire name.
  final String type;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final side = NexCardDensity.of(context).leading;
    final plain = MediaQuery.highContrastOf(context);
    final ink = plain ? scheme.onSurface : nexNoteTypeTint(type, scheme);
    final glyphNote = note;
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: plain
            ? scheme.surfaceContainerHighest
            : nexNoteTypeWash(type, scheme),
        shape: BoxShape.circle,
      ),
      child: glyphNote == null
          ? Icon(icon, color: ink)
          : NexNoteCardGlyph(glyphNote, color: ink),
    );
  }
}

/// The round mark: the kind's icon on a light disc, a tick while picked.
class NexCardPickMark extends StatelessWidget {
  const NexCardPickMark({
    super.key,
    required Note this.note,
    required this.tint,
    required this.size,
    required this.selected,
    required this.ringing,
    required this.label,
    required this.onTap,
    required this.orbitStrings,
    required this.orbitGround,
  }) : folderId = null;

  factory NexCardPickMark.cover(
    BuildContext context,
    Note note,
    NexCardStrings strings,
    double size,
    bool? selected,
    bool ringing,
    VoidCallback onTap,
  ) => NexCardPickMark(
    note: note,
    size: size,
    tint: nexNoteTypeTint(note.type.wireName, Theme.of(context).colorScheme),
    selected: selected,
    ringing: ringing && selected == null,
    label: strings.selectLabel,
    onTap: onTap,
    orbitStrings: null,
    orbitGround: null,
  );

  const NexCardPickMark.folder({
    super.key,
    required String this.folderId,
    required this.tint,
    required this.size,
    required this.selected,
    required this.ringing,
    required this.label,
    required this.onTap,
  }) : note = null,
       orbitStrings = null,
       orbitGround = null;

  final String? folderId;
  final Note? note;
  final Color tint;
  final double size;
  final bool? selected;
  final bool ringing;
  final String label;
  final VoidCallback? onTap;
  final NexCardStrings? orbitStrings;
  final Color? orbitGround;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final note = this.note;
    final picked = selected ?? false;
    final icon = picked
        ? Icons.check_rounded
        : ringing
        ? Icons.notifications_active_rounded
        // The site has its own mark by its name below. This is the link
        // selection control, so it keeps the link glyph.
        : note == null
        ? Icons.folder_rounded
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
        ? NexNoteCardGlyph(note!, size: glyphSize, color: ink)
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
        note: note!,
        strings: orbitStrings!,
        backgroundColor: ground,
        side: size,
        child: disc,
      ),
      null => disc,
    };
    final tap = onTap;
    if (tap == null) return markedDisc;
    // A touch target of at least 40 even where the disc is smaller.
    final target = math.max(40.0, size);
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      child: InkResponse(
        key: ValueKey(
          note == null ? 'folder-pick-$folderId' : 'note-pick-${note.id}',
        ),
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
