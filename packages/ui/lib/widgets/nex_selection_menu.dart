/// The menu over a selection, with other people's apps left out of it.
///
/// Android lets any installed app register an `ACTION_PROCESS_TEXT` activity
/// and have its name appear on every selection menu on the phone, and Flutter
/// forwards all of them. On a device with a few assistants installed that
/// means Ask Copilot, Ask ChatGPT, Translate, Read aloud, Ask Grok and the
/// rest stacked above the commands that belong to this app — from apps that
/// have nothing to do with the note being read.
///
/// They are told apart by [ContextMenuButtonType.custom], which is the type
/// Flutter gives them and gives nothing else it generates itself. Filtering on
/// that stays correct as the platform's own list grows, where naming the ones
/// to keep would silently drop whatever Android adds next.
///
/// This rule lived in the client's formatting menu and so applied to exactly
/// the two surfaces that had a menu of their own: the capture sheet and the
/// note editor. Everything else took Flutter's default menu, which is how the
/// entries came back the moment text you only read became selectable. One
/// rule, in the package both halves of the app build on, is what keeps that
/// from happening a third time.
library;

import 'package:flutter/material.dart';

import 'nex_selection_highlight.dart';

import 'package:flutter/rendering.dart' show SelectedContent;

/// [items] without the entries other apps put there.
List<ContextMenuButtonItem> nexOwnMenuItems(List<ContextMenuButtonItem> items) {
  return [
    for (final item in items)
      if (item.type != ContextMenuButtonType.custom) item,
  ];
}

/// The selection menu for text that is only read — anything under a
/// [SelectionArea].
Widget nexSelectionMenu(BuildContext context, SelectableRegionState state) {
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: state.contextMenuAnchors,
    buttonItems: nexOwnMenuItems(state.contextMenuButtonItems),
  );
}

/// The same menu for a `SelectableText` or a read-only field, which report
/// their commands through an [EditableTextState] rather than a region.
Widget nexReadingMenu(BuildContext context, EditableTextState state) {
  return AdaptiveTextSelectionToolbar.buttonItems(
    anchors: state.contextMenuAnchors,
    buttonItems: nexOwnMenuItems(state.contextMenuButtonItems),
  );
}

/// A reading surface whose selection ends when the person taps elsewhere.
/// The platform toolbar and handles already belong to TextFieldTapRegion,
/// so Copy, Select all and dragging a handle stay inside the same tap group.
class NexSelectionArea extends StatefulWidget {
  const NexSelectionArea({
    super.key,
    required this.child,
    this.onSelectionChanged,
    this.levelHighlight = false,
  });

  final Widget child;
  final bool levelHighlight;
  final ValueChanged<SelectedContent?>? onSelectionChanged;

  @override
  State<NexSelectionArea> createState() => _NexSelectionAreaState();
}

class _NexSelectionAreaState extends State<NexSelectionArea> {
  GlobalKey<SelectionAreaState>? _key;
  FocusNode? _focus;
  ModalRoute<dynamic>? _route;
  Animation<double>? _routeAnimation;
  bool _active = false;
  bool _initialized = false;

  void _clear() {
    final region = _key?.currentState?.selectableRegion;
    region
      ?..hideToolbar()
      ..clearSelection();
    _focus?.unfocus();
  }

  void _detachRoute() {
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _routeAnimation = null;
  }

  void _activate() {
    _detachRoute();
    if (_active || !mounted) return;
    setState(() => _active = true);
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.forward || (_route?.offstage ?? false)) {
      return;
    }
    _detachRoute();
    if (_active || !mounted) return;
    // Mount SelectionArea after the route's settling frame finishes so opening
    // a detail sheet does not inflate SelectableRegion on Frame 1 or mid-rise.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_active) setState(() => _active = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_active) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final route = ModalRoute.of(context);
    _route = route;
    final animation = route?.animation;
    // PageRoute builds offstage on Frame 1 with a synthetic completed
    // animation for Hero measurement before its real forward animation begins.
    // Attach to route.animation (a persistent ProxyAnimation) immediately so
    // we observe both the offstage->forward switch and the final completion.
    final offstage = route?.offstage ?? false;
    if (disableAnimations ||
        route == null ||
        animation == null ||
        (!offstage && animation.status != AnimationStatus.forward)) {
      _detachRoute();
      _active = true;
      _initialized = true;
      return;
    }
    if (!_initialized || !identical(animation, _routeAnimation)) {
      _detachRoute();
      _routeAnimation = animation;
      animation.addStatusListener(_onRouteStatus);
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _detachRoute();
    _focus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_active) {
      // Same text layout and pixels without SelectableRegion's Frame-1 cost;
      // touching the text before the rise finishes activates selection at once.
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _activate(),
        child: widget.child,
      );
    }
    final key = _key ??= GlobalKey<SelectionAreaState>();
    final focus = _focus ??= FocusNode();
    return TextFieldTapRegion(
      onTapOutside: (_) => _clear(),
      child: SelectionArea(
        key: key,
        focusNode: focus,
        contextMenuBuilder: nexSelectionMenu,
        onSelectionChanged: widget.onSelectionChanged,
        child: widget.levelHighlight
            ? NexSelectionHighlight(child: widget.child)
            : widget.child,
      ),
    );
  }
}
