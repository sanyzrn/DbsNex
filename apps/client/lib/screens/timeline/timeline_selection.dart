part of '../timeline_screen.dart';

/// Picking several notes at once (W7.5).
///
/// It starts from a card's hold menu — Select, always the first line — and
/// from then on a tap on a card picks it or puts it back instead of opening
/// it. The dock along the bottom gives way to a bar of what can be done to
/// all of them together: tag, thread, folder, share, copy, delete. Putting the
/// last one back ends it, as does the bar's close button or Back.
///
/// Swiping a card does nothing meanwhile: a swipe acts on one note, and in
/// the middle of picking several that is the wrong note half the time.
extension _TimelineSelection on TimelineScreenState {
  bool get _selecting => _selected.isNotEmpty;

  /// The picked notes, in the order they were picked, less any that have
  /// gone from the timeline since.
  List<Note> get _selectedNotes => [
    for (final id in _selected) ?_model.byId(id),
  ];

  void _toggleSelected(Note note) {
    if (widget.preferences.haptics) HapticFeedback.selectionClick();
    _swipe.closeAll();
    final picking = !_selected.contains(note.id);
    // The selection bar takes the dock's place, and a bar of actions is not
    // something to have stepped back.
    _setDockAway(false);
    _rebuild(() {
      if (picking) {
        _selected.add(note.id);
      } else {
        _selected.remove(note.id);
      }
    });
    // Picking this card is an explicit acknowledgement, just like opening it.
    // Only stop an already-ringing notification; never delete its schedule.
    if (picking) unawaited(widget.services.answerRinging(note.id));
  }

  /// A card while notes are being picked (2.8.6): a touch anywhere on it
  /// picks it or puts it back — never its play button, its link, its
  /// checklist or its fold, which act on one note in the middle of a
  /// choice about several. Outside a selection, the card as it is.
  Widget _pickShield(Note note, Widget card) {
    if (!_selecting) return card;
    return _PickedCardBounds(
      selected: _selected.contains(note.id),
      child: GestureDetector(
        key: ValueKey('pick-shield-${note.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickNote(note),
        child: IgnorePointer(child: card),
      ),
    );
  }

  /// A small tolerance for a finger that lands just off a selected card.
  /// Only background taps get here. Probe the painted hit tree so clipped or
  /// scrolled-away cards cannot shield empty space, and tapping a real card
  /// still wins its own gesture. Nothing changes the cards' layout or taps.
  void _onSelectionBackgroundTap(TapUpDetails details) {
    if (_guard.claim() || !_selecting) return;
    if (!_nearSelectedCard(details)) _endSelection();
  }

  bool _nearSelectedCard(TapUpDetails details) {
    const slop = 12.0; // logical pixels, on each edge
    const probes = [
      Offset(-slop, -slop),
      Offset(0, -slop),
      Offset(slop, -slop),
      Offset(-slop, 0),
      Offset(slop, 0),
      Offset(-slop, slop),
      Offset(0, slop),
      Offset(slop, slop),
    ];
    final viewId = View.of(context).viewId;
    for (final offset in probes) {
      final result = rendering.BoxHitTestResult();
      WidgetsBinding.instance.hitTestInView(
        result,
        details.globalPosition + offset,
        viewId,
      );
      if (result.path.any(
        (entry) =>
            entry.target is _RenderPickedCardBounds &&
            (entry.target as _RenderPickedCardBounds).selected,
      )) {
        return true;
      }
    }
    return false;
  }

  /// Everything above the notes while notes are being picked (2.8.6): seen,
  /// dimmed, and not touchable — a filter, a pinned tool or the recap
  /// changing the list under a half-made choice lost picks without a word.
  /// Scrolling over it still works.
  Widget _quietWhilePicking(Widget child) => ExcludeFocus(
    excluding: _selecting,
    child: IgnorePointer(
      ignoring: _selecting,
      child: AnimatedOpacity(
        opacity: _selecting ? 0.45 : 1,
        duration: NexMotion.of(context, NexMotion.fast),
        child: child,
      ),
    ),
  );

  void _endSelection() {
    if (!_selecting) return;
    _rebuild(_selected.clear);
  }

  Future<void> _tagSelected([
    List<Note>? members,
    VoidCallback? onSuccess,
  ]) async {
    final notes = members ?? _selectedNotes;
    if (notes.isEmpty) return;
    final all = await widget.services.listTags();
    if (!mounted) return;
    final onAll = {
      for (final tag in notes.first.tags)
        if (notes.every((n) => n.tags.any((t) => t.id == tag.id))) tag.id,
    };
    final choices = await TagPickerSheet.show(
      context,
      tags: all,
      alreadyOn: onAll,
    );
    if (choices == null || choices.isEmpty || !mounted) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.lightImpact());
    // The picker hands back every chosen tag; apply per note while tracking
    // each note's live tag count so selecting several tags never exceeds the
    // 3-tag cap and the banner counts notes updated, not (note, tag) pairs.
    var taggedNotes = 0;
    var limitBlocked = false;
    for (final note in notes) {
      final existing = {for (final tag in note.tags) tag.name.toLowerCase()};
      var count = note.tags.length;
      var noteChanged = false;
      for (final choice in choices) {
        final chosenName = choice.tag?.name ?? choice.name!;
        final key = chosenName.toLowerCase();
        if (existing.contains(key)) continue;
        if (count >= nexMaxTagsPerNote) {
          limitBlocked = true;
          continue;
        }
        try {
          await widget.services.addTag(
            noteId: note.id,
            name: chosenName,
            color: choice.color,
          );
        } on StateError {
          limitBlocked = true;
          continue;
        }
        existing.add(key);
        count++;
        noteChanged = true;
      }
      if (noteChanged) taggedNotes++;
    }
    if (taggedNotes > 0) {
      await widget.services.refreshTimeline();
      await _model.loadFilterTags();
    }
    if (!mounted) return;
    if (taggedNotes > 0) (onSuccess ?? _endSelection)();
    if (taggedNotes > 0 || limitBlocked) {
      nexShowBanner(
        context,
        message: taggedNotes == 0
            ? TagPickerSheet.limitMessage(context)
            : AppLocalizations.of(context).selectionTagged(taggedNotes),
      );
    }
  }

  Future<void> _threadSelected([List<Note>? members]) async {
    final notes = members ?? _selectedNotes;
    if (notes.isEmpty) return;
    await showThreadPickerFor(
      context,
      services: widget.services,
      noteIds: [for (final note in notes) note.id],
    );
  }

  Future<void> _folderSelected() async {
    final ids = [for (final n in _selectedNotes) n.id];
    final changed = await chooseHomeFolder(
      context,
      widget.services,
      ids,
      multiple: true,
    );
    if (changed && mounted) _endSelection();
  }

  /// Puts every selected note to one side, the way a single card's Set aside
  /// does — one question about until when, one undo for the lot.
  Future<void> _setAsideSelected([List<Note>? members]) async {
    final notes = members ?? _selectedNotes;
    if (notes.isEmpty) return;
    final count = await nexSetAsideNotes(
      context: context,
      services: widget.services,
      notes: notes,
      haptics: widget.preferences.haptics,
    );
    if (count > 0 && mounted) _endSelection();
  }

  Future<void> _shareSelected([
    List<Note>? members,
    VoidCallback? onSuccess,
  ]) async {
    final notes = members ?? _selectedNotes;
    if (notes.isEmpty) return;
    final l = AppLocalizations.of(context);
    try {
      final result = await nexShareSelection(notes);
      if (!mounted || result == SelectionShare.dismissed) return;
      if (result == SelectionShare.empty) {
        nexShowBanner(context, message: l.nothingToCopy);
        return;
      }
    } on PlatformException {
      if (mounted) nexShowBanner(context, message: l.operationFailed);
      return;
    }
    (onSuccess ?? _endSelection)();
  }

  Future<void> _copySelected([
    List<Note>? members,
    VoidCallback? onSuccess,
  ]) async {
    final l10n = AppLocalizations.of(context);
    final notes = members ?? _selectedNotes;
    final words = [for (final note in notes) ?await nexCopyTextOf(note)];
    if (!mounted) return;
    if (words.isEmpty) {
      nexShowBanner(context, message: l10n.nothingToCopy);
      return;
    }
    // One receipt for the whole act — counted, as a selection's copy has
    // always been — and it is the same helper every other copy takes.
    try {
      await nexCopy(context, words.join('\n\n'), count: words.length);
    } on PlatformException {
      if (mounted) nexShowBanner(context, message: l10n.operationFailed);
      return;
    }
    if (mounted) (onSuccess ?? _endSelection)();
  }

  /// Deletes them all at once, with one Undo that brings them all back.
  Future<void> _deleteSelected([List<Note>? members]) async {
    final l10n = AppLocalizations.of(context);
    final notes = members ?? _selectedNotes;
    if (notes.isEmpty) return;
    if (widget.preferences.haptics) unawaited(HapticFeedback.mediumImpact());
    try {
      for (final note in notes) {
        await widget.services.deleteNote(note.id, refresh: false);
      }
      if (mounted) {
        final ids = {for (final note in notes) note.id};
        if (members == null) _deleteDust.play(ids);
        _gridMotion.arm(ids, restoring: false);
        _model.removeNotes(ids);
        unawaited(_model.loadFilterTags());
        _endSelection();
        _showDeleteUndo(l10n, notes);
      }
    } finally {
      await widget.services.refreshTimeline();
    }
  }

  /// What takes the dock's place while notes are picked: how many, and
  /// what can be done to them.
  Widget _selectionBar(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final viewport = MediaQuery.sizeOf(context).width;
    // Seven 48dp targets need 352dp with the end caps; a 360dp phone's
    // margins left 328 and the last button hung past the capsule (UX-02).
    // As on the navigation dock, the outer margin gives way before any
    // target does, and only a phone narrower still scrolls the row.
    final folders = _pickedFolders;
    final actions = folders.isNotEmpty
        ? 1
        : nexCanShare
        ? 7
        : 6;
    final needed = actions * nexMinTapTarget + NexSpacing.sm * 2;
    final width = math.min(
      math.max((viewport - NexSpacing.md * 2).clamp(0.0, 420.0), needed),
      viewport - NexSpacing.xs * 2,
    );
    final fits = width >= needed;
    const height = NexNavigationDock.height;
    final radius = BorderRadius.circular(height / 2);
    Widget action(
      IconData icon,
      String tooltip,
      Future<void> Function() run, {
      Color? color,
    }) => IconButton(
      tooltip: tooltip,
      color: color,
      onPressed: () => unawaited(run()),
      icon: Icon(icon),
    );
    var beat = 1;
    Widget staggered(Widget child) => _StaggerIn(index: beat++, child: child);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StaggerIn(
          index: 0,
          // The count is also how selecting ends: it carries the ✕ the bar
          // no longer has room for beside seven other buttons.
          child: Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.xs),
            child: Semantics(
              button: true,
              label: l10n.selectionClose,
              child: Tooltip(
                message: l10n.selectionClose,
                child: Material(
                  key: const ValueKey('selection-count'),
                  color: scheme.primary,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _endSelection,
                    customBorder: const StadiumBorder(),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: nexMinTapTarget,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          NexSpacing.md,
                          NexSpacing.xs + 2,
                          NexSpacing.sm,
                          NexSpacing.xs + 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              nexDigits(
                                l10n.selectionCount(_selected.length),
                                persian:
                                    Localizations.localeOf(context)
                                        .languageCode ==
                                    'fa',
                              ),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: scheme.onPrimary,
                              ),
                            ),
                            const SizedBox(width: NexSpacing.xs),
                            Icon(
                              Icons.close,
                              size: 16,
                              color: scheme.onPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          key: const ValueKey('selection-bar'),
          width: width,
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: context.nexVisualStyle.liquidGlass
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: NexGlassSurface(
              material: NexGlassMaterial.floating,
              borderRadius: radius,
              fallbackColor: scheme.surfaceContainerLowest,
              child: Material(
                type: MaterialType.transparency,
                child: _SelectionRow(
                  fits: fits,
                  children: [
                    if (folders.isNotEmpty)
                      action(
                        Icons.delete_outline,
                        l10n.delete,
                        _deletePickedFolders,
                        color: scheme.error,
                      )
                    else
                      for (final button in <Widget>[
                        action(Icons.label_outline, l10n.addTag, _tagSelected),
                        action(
                          Icons.timeline_outlined,
                          l10n.threads,
                          _threadSelected,
                        ),
                        action(
                          Icons.folder_outlined,
                          AppLocalizations.of(context).homeFolderLabel,
                          _folderSelected,
                        ),
                        action(
                          Icons.archive_outlined,
                          l10n.setAside,
                          _setAsideSelected,
                        ),
                        if (nexCanShare)
                          action(Icons.ios_share, l10n.share, _shareSelected),
                        action(Icons.copy_outlined, l10n.copy, _copySelected),
                        action(
                          Icons.delete_outline,
                          l10n.delete,
                          _deleteSelected,
                          color: scheme.error,
                        ),
                      ])
                        staggered(button),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A marker in the hit-test path, not an additional gesture recognizer.
class _PickedCardBounds extends SingleChildRenderObjectWidget {
  const _PickedCardBounds({required this.selected, required super.child});

  final bool selected;

  @override
  _RenderPickedCardBounds createRenderObject(BuildContext context) =>
      _RenderPickedCardBounds(selected);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPickedCardBounds renderObject,
  ) {
    renderObject.selected = selected;
  }
}

class _RenderPickedCardBounds extends rendering.RenderProxyBox {
  _RenderPickedCardBounds(this.selected);

  bool selected;
}

/// The dock and the selection bar changing places.
///
/// One transition for both directions — [AnimatedSwitcher] runs it forwards
/// for the bar arriving and backwards for the one leaving — so each capsule
/// widens from 70% while rising 24 logical pixels, and the other narrows and
/// sinks the same way out.
Widget _morphTransition(Widget child, Animation<double> animation) =>
    AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = animation.value;
        return Opacity(
          opacity: Curves.easeOut.transform(t.clamp(0.0, 1.0)),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 24),
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(
                0.7 + 0.3 * t,
                0.85 + 0.15 * t,
                1,
              ),
              child: child,
            ),
          ),
        );
      },
    );

/// One of the selection bar's buttons or its count, arriving [index] beats
/// after the bar itself: scaled up from 60% and faded in, 35 ms apart.
///
/// Runs once, when the bar appears — not again as the count changes —
/// and not at all with reduced motion.
class _StaggerIn extends StatefulWidget {
  const _StaggerIn({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<_StaggerIn>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: NexMotion.pop,
  );
  late final _scale = CurvedAnimation(
    parent: _controller,
    curve: NexMotion.popCurve,
  );
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    _delay ??= Timer(Duration(milliseconds: 120 + 35 * widget.index), () {
      if (mounted) unawaited(_controller.forward());
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _scale.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller,
    child: ScaleTransition(
      scale: Tween(begin: 0.6, end: 1.0).animate(_scale),
      child: widget.child,
    ),
  );
}

/// The selection bar's buttons: spread evenly when they fit, scrolled
/// sideways on a phone too narrow for all of them.
class _SelectionRow extends StatelessWidget {
  const _SelectionRow({required this.fits, required this.children});

  final bool fits;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (fits) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: children,
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
      child: Row(children: children),
    );
  }
}
