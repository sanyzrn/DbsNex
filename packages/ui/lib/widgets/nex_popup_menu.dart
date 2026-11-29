import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import '../tokens/nex_appearance.dart';
import '../tokens/nex_contrast.dart';
import '../tokens/nex_tokens.dart';

/// Shared content for a card menu and a link's context menu.
class NexMenuEntryContent extends StatelessWidget {
  const NexMenuEntryContent({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    this.color,
  });

  final IconData icon;
  final String label;

  /// Optional smaller detail, for example an active note reminder schedule.
  final String? subtitle;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // The theme's icon colour, never the ambient one: a menu opened from
      // inside something that sets its own (the white of a bank card)
      // carries that into the menu, and drew white icons on a light menu
      // (2.3.4).
      Icon(
        icon,
        size: 20,
        color:
            color ??
            Theme.of(context).iconTheme.color ??
            Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: NexSpacing.md),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: color),
            ),
            if (subtitle case final detail?)
              Text(
                detail,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

/// The width every menu in the app is at least, and at most. The card's hold
/// menu, a date heading's menu, a page's ⋮ menu and a picker all share it, so
/// no two menus are two widths.
const nexMenuConstraints = BoxConstraints(minWidth: 180, maxWidth: 320);

/// The quiet dimming between a floating menu and the content behind it.
///
/// 10% black is enough to pull the menu forward without turning the screen
/// into a dialog; it is a plain translucent layer, not a backdrop blur, so it
/// costs one rectangle to paint.
const nexMenuScrim = Color(0x1A000000);

/// The shadow a floating menu casts. Soft and low-opacity, so the edge reads
/// as lifted rather than outlined.
const nexMenuShadow = Color(0x38000000);

/// A menu's elevation. Higher than the old 3, which left the surface almost
/// flat against a busy page, and still light enough to stay a menu.
const nexMenuElevation = 8.0;

/// The scrim that sits under the hold menu, with its fade.
///
/// The hold menu has no modal route of its own to set a barrier colour on, so
/// this inserts a paint layer into the same overlay before the menu is opened,
/// then fades it out on close before removing the entry. Menus that do own a
/// route (a link context menu, a page's ⋮ menu) put the scrim in a transparent
/// route below their own instead, so the platform route owns the fade.
///
/// The layer only paints and never takes a tap: a menu's own outside-tap
/// handling (the MenuAnchor's tap region, a popup route's barrier) is what
/// dismisses it. A layer allowed to take taps could otherwise sit above the
/// menu and swallow the menu's own rows.
class NexMenuScrimController {
  NexMenuScrimController();

  OverlayEntry? _entry;
  final _visible = ValueNotifier<bool>(false);
  Timer? _removal;

  void show(BuildContext context) {
    if (!context.mounted) return;
    _removal?.cancel();
    if (_entry == null) {
      _entry = OverlayEntry(
        builder: (context) => ValueListenableBuilder<bool>(
          valueListenable: _visible,
          builder: (context, visible, _) => IgnorePointer(
            child: AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: NexMotion.fast,
              curve: NexMotion.curve,
              child: const ColoredBox(
                color: nexMenuScrim,
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      Overlay.of(context).insert(_entry!);
    }
    _visible.value = true;
  }

  void hide() {
    if (_entry == null) return;
    _visible.value = false;
    _removal?.cancel();
    _removal = Timer(NexMotion.fast, () {
      _entry?.remove();
      _entry = null;
    });
  }

  void dispose() {
    _removal?.cancel();
    _entry?.remove();
    _entry = null;
    _visible.dispose();
  }
}

/// A dropdown field's list is a menu too: the same corners and surface as
/// every other, set with these two on `DropdownButton` and
/// `DropdownButtonFormField` (their own defaults are a square canvas).
BorderRadius get nexDropdownRadius => BorderRadius.circular(NexRadius.lg);
Color nexDropdownColor(BuildContext context) =>
    Theme.of(context).colorScheme.surfaceContainerHigh;

/// The ink of a menu line that destroys something. Under the glass material
/// the plain error colour can fall below readable contrast, so it is nudged
/// until it reads on the floating surface.
Color nexMenuErrorColor(BuildContext context) {
  final theme = Theme.of(context);
  return context.nexVisualStyle.liquidGlass &&
          !MediaQuery.highContrastOf(context)
      ? nexReadableOn(
          theme.colorScheme.error,
          context.nexVisualStyle.floatingContrastGround(theme.brightness),
        )
      : theme.colorScheme.error;
}

/// One line of any menu in the app: an icon, the words, and red for what
/// destroys. This is the card's hold menu, the reference every other menu is
/// held to (`docs/16-design-language.md` §10) — never a bare [PopupMenuItem]
/// with a [Text], which is how the page menus ended up smaller, plainer and
/// without icons.
///
/// [icon] may be left out for a menu that chooses one of several values (a
/// currency, a repeat): the selected line is then marked by the menu itself.
PopupMenuItem<T> nexMenuItem<T>({
  Key? key,
  required T value,
  IconData? icon,
  required String label,
  bool destructive = false,
  bool enabled = true,
}) => PopupMenuItem<T>(
  key: key,
  value: value,
  enabled: enabled,
  height: 48,
  padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
  child: Builder(
    builder: (context) {
      final tint = destructive ? nexMenuErrorColor(context) : null;
      return icon == null
          ? Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: tint),
            )
          : NexMenuEntryContent(icon: icon, label: label, color: tint);
    },
  ),
);

/// A transparent route whose only child is [nexMenuScrim], pushed below a
/// menu that owns its own route. The platform route drives the scrim's fade,
/// so the menu keeps its own barrier, animations and keyboard handling.
DialogRoute<void> _nexMenuScrimRoute(BuildContext context) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return DialogRoute<void>(
    context: context,
    themes: themes,
    barrierColor: nexMenuScrim,
    barrierDismissible: false,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    useSafeArea: false,
    animationStyle: AnimationStyle(
      duration: NexMotion.of(context, NexMotion.fast),
      curve: NexMotion.curve,
      reverseCurve: NexMotion.exitCurve,
    ),
    builder: (_) => const SizedBox.shrink(),
  );
}

/// Pops [route] once it is the route on top, so the scrim fades after the menu
/// above it has finished closing rather than cutting out underneath it.
void _popScrimWhenTop(NavigatorState navigator, Route<void> route) {
  if (!route.isActive) return;
  if (route.isCurrent) {
    navigator.pop();
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => _popScrimWhenTop(navigator, route),
  );
  WidgetsBinding.instance.scheduleFrame();
}

/// The same floating material and corners as the card's hold menu, at a
/// pointer position rather than a button.
Future<T?> nexShowContextMenu<T>({
  required BuildContext context,
  required RelativeRect position,
  required List<PopupMenuEntry<T>> items,
}) async {
  final glass = context.nexVisualStyle.liquidGlass;
  final minimal = context.nexVisualStyle.minimal;
  final scheme = Theme.of(context).colorScheme;
  final navigator = Navigator.of(context);
  final scrim = _nexMenuScrimRoute(context);
  // The scrim route is pushed first, so its barrier sits under the menu route.
  navigator.push(scrim);
  try {
    return await showMenu<T>(
      context: context,
      position: position,
      constraints: nexMenuConstraints,
      color: glass ? Colors.transparent : scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shadowColor: nexMenuShadow,
      elevation: glass || minimal ? 0 : nexMenuElevation,
      menuPadding: glass
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(vertical: NexSpacing.sm),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NexRadius.lg),
        side: glass
            ? BorderSide.none
            : BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
                width: 0.5,
              ),
      ),
      items: glass ? [_GlassMenuGroup<T>(entries: items)] : items,
    );
  } finally {
    _popScrimWhenTop(navigator, scrim);
  }
}

/// Opens a menu above a bottom toolbar, aligned with its trailing edge.
/// The transparent modal barrier consumes taps anywhere outside the menu.
Future<T?> nexShowMenuAbove<T>({
  required BuildContext context,
  required List<PopupMenuEntry<T>> items,
}) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final anchor = context.findRenderObject()! as RenderBox;
  final direction = Directionality.of(context);
  final anchorPoint = anchor.localToGlobal(
    AlignmentDirectional.centerEnd.resolve(direction).alongSize(anchor.size),
  );
  final localizations = MaterialLocalizations.of(context);
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: false,
    anchorPoint: anchorPoint,
    barrierColor: nexMenuScrim,
    barrierDismissible: true,
    barrierLabel: localizations.modalBarrierDismissLabel,
    transitionDuration: NexMotion.of(context, NexMotion.fast),
    // A short fade and a barely-there rise: the menu arrives instead of
    // appearing, and the scrim fades with it because the route drives both.
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: NexMotion.curve,
        reverseCurve: NexMotion.exitCurve,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
          alignment: Directionality.of(context) == TextDirection.rtl
              ? Alignment.bottomLeft
              : Alignment.bottomRight,
          child: child,
        ),
      );
    },
    pageBuilder: (dialogContext, _, _) {
      final media = MediaQuery.of(dialogContext);
      final screen = MediaQuery.of(navigator.overlay!.context);
      final regions = DisplayFeatureSubScreen.subScreensInBounds(
        Offset.zero & screen.size,
        DisplayFeatureSubScreen.avoidBounds(screen),
      );
      final region = regions.firstWhere(
        (region) => region.contains(anchorPoint),
        orElse: () => regions.first,
      );
      return themes.wrap(
        CustomSingleChildLayout(
          delegate: _MenuAboveLayout(
            anchor: (anchor.localToGlobal(Offset.zero) & anchor.size).shift(
              -region.topLeft,
            ),
            insets: EdgeInsets.fromLTRB(
              media.padding.left + NexSpacing.sm,
              math.max(media.padding.top, media.viewPadding.top) +
                  NexSpacing.sm,
              media.padding.right + NexSpacing.sm,
              math.max(media.padding.bottom, media.viewInsets.bottom) +
                  NexSpacing.sm,
            ),
            direction: direction,
          ),
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            namesRoute: true,
            label: localizations.popupMenuLabel,
            role: SemanticsRole.menu,
            child: Builder(
              builder: (context) {
                final glass = context.nexVisualStyle.liquidGlass;
                final borderRadius = nexDropdownRadius;
                final color = nexDropdownColor(context);
                final list = IntrinsicWidth(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      vertical: NexSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: items,
                    ),
                  ),
                );
                return Material(
                  color: glass ? Colors.transparent : color,
                  surfaceTintColor: Colors.transparent,
                  shadowColor: nexMenuShadow,
                  elevation: glass || context.nexVisualStyle.minimal
                      ? 0
                      : nexMenuElevation,
                  shape: RoundedRectangleBorder(
                    borderRadius: borderRadius,
                    side: glass
                        ? BorderSide.none
                        : BorderSide(
                            color: Theme.of(context).colorScheme.outlineVariant
                                .withValues(alpha: 0.5),
                            width: 0.5,
                          ),
                  ),
                  clipBehavior: glass ? Clip.none : Clip.antiAlias,
                  child: glass
                      ? NexGlassSurface(
                          material: NexGlassMaterial.floating,
                          fallbackColor: color,
                          borderRadius: borderRadius,
                          child: list,
                        )
                      : list,
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _MenuAboveLayout extends SingleChildLayoutDelegate {
  const _MenuAboveLayout({
    required this.anchor,
    required this.insets,
    required this.direction,
  });

  final Rect anchor;
  final EdgeInsets insets;
  final TextDirection direction;

  Rect _available(Size size) {
    final safe = insets.deflateRect(Offset.zero & size);
    final bottom = (anchor.top - NexSpacing.xs).clamp(safe.top, safe.bottom);
    return switch (direction) {
      TextDirection.ltr => Rect.fromLTRB(
        safe.left,
        safe.top,
        anchor.right.clamp(safe.left, safe.right),
        bottom,
      ),
      TextDirection.rtl => Rect.fromLTRB(
        anchor.left.clamp(safe.left, safe.right),
        safe.top,
        safe.right,
        bottom,
      ),
    };
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      nexMenuConstraints.enforce(
        BoxConstraints.loose(_available(constraints.biggest).size),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final available = _available(size);
    return Offset(
      direction == TextDirection.ltr
          ? available.right - childSize.width
          : available.left,
      available.bottom - childSize.height,
    );
  }

  @override
  bool shouldRelayout(_MenuAboveLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      insets != oldDelegate.insets ||
      direction != oldDelegate.direction;
}

/// One bounded glass surface around a menu, rather than one blur per entry.
class NexPopupMenuButton<T> extends StatefulWidget {
  const NexPopupMenuButton({
    super.key,
    required this.itemBuilder,
    this.initialValue,
    this.onOpened,
    this.onSelected,
    this.onCanceled,
    this.tooltip,
    this.icon,
    this.child,
    this.enabled = true,
    this.padding = const EdgeInsets.all(NexSpacing.sm),
    this.offset = Offset.zero,
    this.position,
    this.shape,
    this.color,
    this.elevation,
    this.popUpAnimationStyle,
    this.borderRadius,
    this.requestFocus,
  });

  final PopupMenuItemBuilder<T> itemBuilder;
  final T? initialValue;
  final VoidCallback? onOpened, onCanceled;
  final PopupMenuItemSelected<T>? onSelected;
  final String? tooltip;
  final Widget? icon, child;
  final bool enabled;
  final EdgeInsetsGeometry padding;
  final Offset offset;
  final PopupMenuPosition? position;
  final ShapeBorder? shape;
  final Color? color;
  final double? elevation;
  final AnimationStyle? popUpAnimationStyle;
  final BorderRadius? borderRadius;
  final bool? requestFocus;

  @override
  State<NexPopupMenuButton<T>> createState() => _NexPopupMenuButtonState<T>();
}

class _NexPopupMenuButtonState<T> extends State<NexPopupMenuButton<T>> {
  DialogRoute<void>? _scrim;
  NavigatorState? _navigator;

  void _showScrim() {
    if (_scrim?.isActive ?? false) return;
    final navigator = Navigator.of(context);
    _navigator = navigator;
    _scrim = _nexMenuScrimRoute(context);
    navigator.push(_scrim!);
  }

  void _hideScrim() {
    final route = _scrim;
    final navigator = _navigator;
    _scrim = null;
    _navigator = null;
    if (route != null && navigator != null) {
      _popScrimWhenTop(navigator, route);
    }
  }

  @override
  void dispose() {
    final route = _scrim;
    if (route?.isActive ?? false) route!.navigator?.removeRoute(route);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glass = context.nexVisualStyle.liquidGlass;
    final minimal = context.nexVisualStyle.minimal;
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(NexRadius.lg);
    // The card's hold menu is the reference: the same width, corners, surface,
    // scrim, shadow and hairline unless a caller has a reason to differ.
    return PopupMenuButton<T>(
      constraints: nexMenuConstraints,
      popUpAnimationStyle:
          widget.popUpAnimationStyle ??
          AnimationStyle(duration: NexMotion.standard, curve: NexMotion.curve),
      initialValue: glass ? null : widget.initialValue,
      onOpened: () {
        _showScrim();
        widget.onOpened?.call();
      },
      onSelected: (value) {
        _hideScrim();
        widget.onSelected?.call(value);
      },
      onCanceled: () {
        _hideScrim();
        widget.onCanceled?.call();
      },
      requestFocus: widget.requestFocus,
      tooltip: widget.tooltip,
      icon: widget.icon,
      enabled: widget.enabled,
      padding: widget.padding,
      offset: widget.offset,
      position: widget.position,
      color: glass
          ? Colors.transparent
          : (widget.color ?? scheme.surfaceContainerHigh),
      surfaceTintColor: Colors.transparent,
      shadowColor: nexMenuShadow,
      elevation: glass || minimal ? 0 : (widget.elevation ?? nexMenuElevation),
      shape:
          widget.shape ??
          RoundedRectangleBorder(
            borderRadius: radius,
            side: glass
                ? BorderSide.none
                : BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                    width: 0.5,
                  ),
          ),
      borderRadius: widget.borderRadius,
      menuPadding: glass
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(vertical: NexSpacing.sm),
      itemBuilder: (context) {
        final entries = widget.itemBuilder(context);
        if (!glass || entries.isEmpty) return entries;
        return [
          _GlassMenuGroup<T>(entries: entries, selected: widget.initialValue),
        ];
      },
      child: widget.child,
    );
  }
}

class _GlassMenuGroup<T> extends PopupMenuEntry<T> {
  const _GlassMenuGroup({required this.entries, this.selected});
  final List<PopupMenuEntry<T>> entries;
  final T? selected;

  @override
  double get height =>
      entries.fold(0, (height, entry) => height + entry.height);

  @override
  bool represents(T? value) => false;

  @override
  State<_GlassMenuGroup<T>> createState() => _GlassMenuGroupState<T>();
}

class _GlassMenuGroupState<T> extends State<_GlassMenuGroup<T>> {
  @override
  Widget build(BuildContext context) => NexGlassSurface(
    material: NexGlassMaterial.floating,
    showShadow: false,
    fallbackColor: Theme.of(context).colorScheme.surfaceContainerHigh,
    borderRadius: BorderRadius.circular(NexRadius.lg),
    padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final entry in widget.entries)
            if (widget.selected != null && entry.represents(widget.selected))
              Semantics(
                selected: true,
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.12),
                  child: entry,
                ),
              )
            else
              entry,
        ],
      ),
    ),
  );
}
