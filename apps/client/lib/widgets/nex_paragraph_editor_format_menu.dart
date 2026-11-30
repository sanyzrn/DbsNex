part of 'nex_paragraph_editor.dart';

class _NexFormattingButton extends StatefulWidget {
  const _NexFormattingButton({required this.l10n, required this.onSelected});

  final AppLocalizations l10n;
  final ValueChanged<NexFormatCommand> onSelected;

  @override
  State<_NexFormattingButton> createState() => _NexFormattingButtonState();
}

class _NexFormattingButtonState extends State<_NexFormattingButton>
    with WidgetsBindingObserver {
  final _portal = OverlayPortalController();
  final _button = GlobalKey();
  Rect _anchor = Rect.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Rect? _anchorInOverlay() {
    final button = _button.currentContext?.findRenderObject();
    final overlay = Overlay.of(
      context,
      rootOverlay: true,
    ).context.findRenderObject();
    if (button is! RenderBox || !button.hasSize || overlay is! RenderBox) {
      return null;
    }
    return overlay.globalToLocal(button.localToGlobal(Offset.zero)) &
        button.size;
  }

  void _toggle() {
    if (_portal.isShowing) {
      _portal.hide();
      return;
    }
    final anchor = _anchorInOverlay();
    if (anchor == null) return;
    _anchor = anchor;
    _portal.show();
  }

  @override
  void didChangeMetrics() {
    if (!_portal.isShowing) return;
    // Wait for the editor's follower to move with the resized keyboard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_portal.isShowing) return;
      setState(() => _anchor = _anchorInOverlay() ?? _anchor);
    });
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: _buildMenu,
    child: TapRegion(
      groupId: this,
      child: Tooltip(
        message: widget.l10n.formatMenu,
        child: InkResponse(
          key: _button,
          canRequestFocus: false,
          onTap: _toggle,
          child: const SizedBox(
            width: 40,
            height: 40,
            child: Icon(Icons.tune_rounded, size: 20),
          ),
        ),
      ),
    ),
  );

  Widget _buildMenu(BuildContext context) {
    // The editor sheet can consume its own MediaQuery viewInsets. The view
    // still reports the real keyboard, in the same coordinates as the overlay.
    final media = MediaQueryData.fromView(View.of(context));
    final insets = EdgeInsets.fromLTRB(
      math.max(media.viewPadding.left, media.viewInsets.left) + NexSpacing.sm,
      math.max(media.viewPadding.top, media.viewInsets.top) + NexSpacing.sm,
      math.max(media.viewPadding.right, media.viewInsets.right) + NexSpacing.sm,
      math.max(media.viewPadding.bottom, media.viewInsets.bottom) +
          NexSpacing.sm,
    );
    final theme = Theme.of(context);
    return CustomSingleChildLayout(
      delegate: _NexFormatMenuLayout(
        anchor: _anchor,
        insets: insets,
        direction: Directionality.of(context),
      ),
      child: TextFieldTapRegion(
        child: TapRegion(
          groupId: this,
          onTapOutside: (_) => _portal.hide(),
          child: Material(
            key: const ValueKey('nex-format-menu'),
            color: nexDropdownColor(context),
            elevation: nexMenuElevation,
            shadowColor: nexMenuShadow,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: nexDropdownRadius,
              side: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                width: 0.5,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicWidth(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final command in NexFormatCommand.values)
                      InkWell(
                        canRequestFocus: false,
                        onTap: () {
                          _portal.hide();
                          widget.onSelected(command);
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.md,
                              vertical: NexSpacing.xs,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: NexMenuEntryContent(
                                icon: nexFormatCommandIcon(command),
                                label: nexFormatCommandLabel(
                                  widget.l10n,
                                  command,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NexFormatMenuLayout extends SingleChildLayoutDelegate {
  const _NexFormatMenuLayout({
    required this.anchor,
    required this.insets,
    required this.direction,
  });

  final Rect anchor;
  final EdgeInsets insets;
  final TextDirection direction;

  Rect _safeArea(Size size) => Rect.fromLTRB(
    math.min(insets.left, size.width),
    math.min(insets.top, size.height),
    math.max(math.min(insets.left, size.width), size.width - insets.right),
    math.max(math.min(insets.top, size.height), size.height - insets.bottom),
  );

  double _above(Rect safe) =>
      ((anchor.top - NexSpacing.xs).clamp(safe.top, safe.bottom) - safe.top);

  double _below(Rect safe) =>
      (safe.bottom -
      (anchor.bottom + NexSpacing.xs).clamp(safe.top, safe.bottom));

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final safe = _safeArea(constraints.biggest);
    final side = math.max(_above(safe), _below(safe));
    // In a short viewport, let the panel overlap its anchor so more than one
    // or two items at a time remain visible. Its contents always scroll.
    final height = side < 144 ? safe.height : side;
    return nexMenuConstraints.enforce(
      BoxConstraints.loose(Size(safe.width, height)),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final safe = _safeArea(size);
    final x = direction == TextDirection.ltr
        ? anchor.right - childSize.width
        : anchor.left;
    final above = _above(safe);
    final below = _below(safe);
    final y =
        childSize.height <= above ||
            (above >= below && childSize.height > below)
        ? anchor.top - NexSpacing.xs - childSize.height
        : anchor.bottom + NexSpacing.xs;
    return Offset(
      x.clamp(safe.left, safe.right - childSize.width),
      y.clamp(safe.top, safe.bottom - childSize.height),
    );
  }

  @override
  bool shouldRelayout(_NexFormatMenuLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      insets != oldDelegate.insets ||
      direction != oldDelegate.direction;
}
