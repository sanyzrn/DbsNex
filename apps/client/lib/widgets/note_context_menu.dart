import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;
import 'package:flutter/services.dart';
import 'package:nex_ui/nex_ui.dart';

import '../platform/hold_menu.dart';
import 'note_emoji_picker.dart';

part 'note_menu_layout.dart';

/// One line of a note's hold menu: what it is, and what pressing it does.
class NoteMenuEntry {
  const NoteMenuEntry(
    this.action,
    this.onPressed, {
    this.label,
    this.icon,
    this.subtitle,
    this.afterCardPaint = false,
    this.submenu,
  });

  final NexHoldAction action;
  final VoidCallback onPressed;
  final Widget Function(ValueChanged<VoidCallback> dismiss)? submenu;

  /// Run after the lifted card has painted back in its original slot.
  /// Only actions that need to sample that slot should opt in.
  final bool afterCardPaint;

  /// Overrides for a line whose words depend on the note — Unpin for a
  /// pinned note, Collapse for an expanded card.
  final String? label;
  final IconData? icon;

  /// Optional subdued second line, shown only when relevant.
  final String? subtitle;
}

/// The note's hold menu, also reached with a secondary click or the
/// keyboard's menu key.
///
/// What it lists is decided by the caller from [NexHoldAction] and the
/// user's choice in Settings; this widget only draws it.
class NoteContextMenu extends StatefulWidget {
  const NoteContextMenu({
    super.key,
    required this.child,
    this.entries = const [],
    this.entriesBuilder,
    this.onHold,
    this.emoji,
    this.onEmoji,
    this.cardRadius = NexRadius.lg,
    this.cardInsets = EdgeInsets.zero,
  });
  static bool ownsBack(NexTapGuardController guard) =>
      guard.owner is _NoteContextMenuState;

  final Widget child;
  final double cardRadius;
  final EdgeInsetsGeometry cardInsets;

  /// What a hold does instead of opening the menu — while notes are being
  /// picked, a hold picks this one too (2.8.6): a menu of one note's
  /// actions in the middle of a selection acted on the wrong note.
  final VoidCallback? onHold;
  final String? emoji;
  final ValueChanged<String?>? onEmoji;
  final List<NoteMenuEntry> entries;
  final List<NoteMenuEntry> Function(BuildContext context, double width)?
  entriesBuilder;
  @override
  State<NoteContextMenu> createState() => _NoteContextMenuState();
}

class _NoteContextMenuState extends State<NoteContextMenu>
    with SingleTickerProviderStateMixin {
  // This menu responds to a hold, not a navigation gesture. Its quicker
  // choreography is deliberately local; sheets and other menus keep their
  // shared motion tokens and the long-press recognition is unchanged.
  static const _enter = Duration(milliseconds: 220);
  static const _exit = Duration(milliseconds: 150);
  static const _emojiExpand = Duration(milliseconds: 190);

  final _portal = OverlayPortalController();
  final _card = GlobalKey();
  AnimationController? _motion;
  NexTapGuardController? _guard;
  late Rect _source;
  Widget? _previewCard;
  late List<NoteMenuEntry> _entries;
  double? _pointerX;
  late final _submenuAnchor = GlobalKey();
  NoteMenuEntry? _active;
  double? _anchorTop;
  bool _expanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _guard = NexTapGuard.maybeOf(context);
  }

  void _open([Offset? pointer]) {
    if (_portal.isShowing) return;
    if (widget.onHold case final hold?) {
      hold();
      return;
    }
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
    _entries =
        widget.entriesBuilder?.call(context, box.size.width) ?? widget.entries;
    if (_entries.isEmpty) return;

    final overlay = Overlay.of(context).context.findRenderObject();
    _source = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    // Keep the widget that fits the measured slot. Actions such as Expand
    // can replace widget.child with a taller card during the return.
    _previewCard = widget.child;
    _pointerX = pointer?.dx;
    nexTick();
    _expanded = false;
    _active = null;
    _guard?.open(this, close: () => _dismiss(null));
    final motion = _motion ??= AnimationController(vsync: this);
    motion.duration = NexMotion.of(context, _enter);
    motion.reverseDuration = NexMotion.of(context, _exit);
    setState(_portal.show);
    motion.forward(from: 0);
  }

  void _close() {
    if (_active != null) {
      setState(() => _active = null);
    } else if (_expanded) {
      setState(() => _expanded = false);
    } else {
      _dismiss(null);
    }
  }

  void _dismiss(VoidCallback? action, {bool afterCardPaint = false}) {
    final motion = _motion;
    if (!_portal.isShowing ||
        motion == null ||
        motion.status == AnimationStatus.reverse) {
      return;
    }
    void finish() {
      if (!mounted) return;
      _guard?.closed(this);
      setState(() {
        _portal.hide();
        _previewCard = null;
      });
    }

    if (afterCardPaint) {
      // The portal replaces the in-list card with a placeholder. Finish it
      // now and paint the restored card before an action samples the list.
      motion.stop();
      finish();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) action?.call();
      });
      return;
    }
    if (motion.reverseDuration == Duration.zero || motion.isDismissed) {
      finish();
    } else {
      motion.reverse().then((_) => finish());
    }
    // Hide or start reversing first so another tap cannot dispatch twice.
    // Only cleanup waits for the animation. A timeline update can remove
    // this card and cancel its ticker before the return completes.
    action?.call();
  }

  @override
  void dispose() {
    _motion?.dispose();
    if (_guard?.owner == this) {
      final guard = _guard;
      WidgetsBinding.instance.addPostFrameCallback((_) => guard?.closed(this));
    }
    super.dispose();
  }

  Widget _item(BuildContext context, NoteMenuEntry entry) {
    final theme = Theme.of(context);
    final tint = entry.action == NexHoldAction.delete
        ? nexMenuErrorColor(context)
        : theme.colorScheme.onSurface;
    final active = _active == entry;
    return MenuItemButton(
      key: entry.submenu == null ? null : _submenuAnchor,
      overflowAxis: Axis.vertical,
      onPressed: () {
        if (entry.submenu == null) {
          _dismiss(entry.onPressed, afterCardPaint: entry.afterCardPaint);
          return;
        }
        final row = _submenuAnchor.currentContext?.findRenderObject();
        if (row is! RenderBox || !row.hasSize) return;
        final overlay = Overlay.of(context).context.findRenderObject();
        _anchorTop = row.localToGlobal(Offset.zero, ancestor: overlay).dy;
        setState(() => _active = active ? null : entry);
      },
      style: MenuItemButton.styleFrom(
        foregroundColor: tint,
        backgroundColor: active
            ? theme.colorScheme.primary.withValues(alpha: .10)
            : null,
        shape: active
            ? RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NexRadius.md),
              )
            : null,
        iconColor: tint,
        minimumSize: const Size(180, nexMinTapTarget),
        maximumSize: entry.action == NexHoldAction.folder
            ? Size(NoteEmojiStrip.width, double.infinity)
            : null,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: NexSpacing.md,
        ),
        textStyle: theme.textTheme.bodyMedium,
      ),
      child: NexMenuEntryContent(
        icon: entry.icon ?? entry.action.icon,
        label: entry.label ?? entry.action.label(context),
        subtitle: entry.subtitle,
        color: tint,
      ),
    );
  }

  void _choose(String emoji) {
    final select = widget.onEmoji!;
    final next = emoji == widget.emoji ? null : emoji;
    nexTick();
    _dismiss(() => select(next));
  }

  void _more() {
    if (_motion?.status == AnimationStatus.reverse || _expanded) return;
    nexTick();
    setState(() {
      _active = null;
      _expanded = true;
    });
  }

  // The original menu keeps measuring the overlay while it fades. This
  // holds both the lifted card and the top of the strip in place, even
  // above a card or with custom actions and long translated labels.
  Widget _reactionMenu(BuildContext context, Widget actions) {
    final list = ConstrainedBox(
      constraints: nexMenuConstraints,
      child: actions,
    );
    final slot = SizedBox(
      width: NoteEmojiStrip.width,
      height: nexMinTapTarget + NexSpacing.sm,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: _expanded ? 1 : 0),
      duration: NexMotion.of(
        context,
        _expanded ? _emojiExpand : NexMotion.standard,
      ),
      curve: NexMotion.curve,
      child: LayoutBuilder(
        builder: (context, bounds) {
          if (bounds.maxHeight < nexMinTapTarget * 2 + NexSpacing.sm) {
            return SingleChildScrollView(child: Column(children: [slot, list]));
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              slot,
              Flexible(child: list),
            ],
          );
        },
      ),
      builder: (context, progress, child) {
        final inactive = _expanded || progress > 0;
        return Stack(
          alignment: Alignment.topCenter,
          children: [
            IgnorePointer(
              ignoring: inactive,
              child: ExcludeFocus(
                excluding: inactive,
                child: ExcludeSemantics(
                  excluding: inactive,
                  child: Opacity(
                    opacity: (1 - 2 * progress).clamp(0, 1),
                    child: child,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Align(
                alignment: Alignment.topCenter,
                child: NoteEmojiStrip(
                  selected: widget.emoji,
                  onSelect: _choose,
                  onMore: _more,
                  progress: progress,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _overlay(BuildContext context) {
    final media = MediaQuery.of(Overlay.of(context).context);
    final direction = Directionality.of(context);
    final insets = widget.cardInsets.resolve(direction);
    final card = insets.deflateRect(_source);
    final safe = _menuBounds(media, card.center);
    final above = card.center.dy > safe.center.dy;
    final motion = _motion!;
    final preview = IgnorePointer(
      child: ExcludeFocus(
        child: FittedBox(
          child: SizedBox.fromSize(
            size: _source.size,
            child: ClipRRect(
              clipper: _CardClip(
                insets,
                widget.cardRadius,
                widget.emoji == null ? 0 : NexNoteEmojiBadge.overhang,
              ),
              child: KeyedSubtree(key: _card, child: _previewCard!),
            ),
          ),
        ),
      ),
    );
    final actions = Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.menu,
      label: MaterialLocalizations.of(context).popupMenuLabel,
      child: NexMenuPanel(
        children: [for (final entry in _entries) _item(context, entry)],
      ),
    );
    final panel = widget.onEmoji == null
        ? actions
        : _reactionMenu(context, actions);
    final reserveSubmenu = _entries.any((e) => e.submenu != null);
    final submenu = _active?.submenu?.call((action) => _dismiss(action));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _close();
      },
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
        child: FocusScope(
          autofocus: true,
          child: AnimatedBuilder(
            animation: motion,
            builder: (context, _) {
              final progress = NexMotion.curve.transform(motion.value);
              return Stack(
                fit: StackFit.expand,
                children: [
                  NexHoldMenuBackdrop(strength: progress),
                  ModalBarrier(
                    onDismiss: _close,
                    semanticsLabel: MaterialLocalizations.of(context)
                        .modalBarrierDismissLabel,
                  ),
                  CustomMultiChildLayout(
                    delegate: _NoteMenuLayout(
                      card: card,
                      insets: insets,
                      safe: safe,
                      above: above,
                      direction: direction,
                      pointerX: _pointerX,
                      reserveSubmenu: reserveSubmenu,
                      anchorTop: submenu == null ? null : _anchorTop,
                      progress: progress,
                    ),
                    children: [
                      LayoutId(id: _Part.card, child: preview),
                      LayoutId(
                        id: _Part.menu,
                        child: Opacity(
                          opacity: progress,
                          child: ClipRect(
                            clipBehavior: motion.isCompleted
                                ? Clip.none
                                : Clip.hardEdge,
                            clipper: NexMenuRevealClipper(above, progress),
                            child: panel,
                          ),
                        ),
                      ),
                      if (submenu != null)
                        LayoutId(
                          id: _Part.submenu,
                          child: Opacity(opacity: progress, child: submenu),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.entries.isNotEmpty || widget.entriesBuilder != null;
    // Move the same subtree above the timeline chrome. Its placeholder keeps
    // the sliver extent and scroll offset unchanged throughout both motions.
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: _overlay,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.contextMenu): _open,
          const SingleActivator(LogicalKeyboardKey.f10, shift: true): _open,
        },
        child: GestureDetector(
          onLongPress: enabled ? _open : null,
          onSecondaryTapDown: enabled
              ? (details) => _open(details.localPosition)
              : null,
          child: _portal.isShowing
              ? SizedBox.fromSize(size: _source.size)
              : NexTapGuarded(
                  controller: _guard,
                  child: KeyedSubtree(key: _card, child: widget.child),
                ),
        ),
      ),
    );
  }
}
