import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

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

/// The note's hold menu isolates its source card as well as the menu.
const nexHoldMenuScrim = Color(0x33000000);

/// The shadow a floating menu casts. Soft and low-opacity, so the edge reads
/// as lifted rather than outlined.
const nexMenuShadow = Color(0x38000000);

/// A menu's elevation. Higher than the old 3, which left the surface almost
/// flat against a busy page, and still light enough to stay a menu.
const nexMenuElevation = 8.0;

/// Paints the hold menu scrim through a portal attached to the same route
/// as its MenuAnchor. Opening this portal first puts the menu above the dim.
class NexMenuScrimController {
  final _portal = OverlayPortalController();
  final _visible = ValueNotifier(false);
  Timer? _removal;
  Duration _duration = NexMotion.fast;

  Widget wrap(
    Widget child, {
    double cardRadius = NexRadius.lg,
    EdgeInsetsGeometry cardInsets = EdgeInsets.zero,
  }) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayChildBuilder: (context, info) {
      final resolved = cardInsets.resolve(Directionality.of(context));
      final deflated = resolved.deflateRect(Offset.zero & info.childSize);
      final cardRect = Rect.fromLTWH(
        deflated.left,
        deflated.top,
        math.max(0.0, deflated.width),
        math.max(0.0, deflated.height),
      );
      return IgnorePointer(
        child: ClipPath(
          clipper: _HoldMenuBackdropClip(
            card: RRect.fromRectAndRadius(
              cardRect,
              Radius.circular(cardRadius),
            ),
            transform: info.childPaintTransform,
          ),
          child: ValueListenableBuilder<bool>(
            valueListenable: _visible,
            builder: (context, visible, _) => TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: visible ? 1 : 0),
              duration: _duration,
              curve: visible ? NexMotion.curve : NexMotion.exitCurve,
              builder: (context, strength, _) {
                final shade = ColoredBox(
                  color: nexHoldMenuScrim.withValues(
                    alpha: nexHoldMenuScrim.a * strength,
                  ),
                  child: const SizedBox.expand(),
                );
                if (strength == 0 || MediaQuery.highContrastOf(context)) {
                  return shade;
                }
                // Animate the blur and tint directly; an opacity save layer
                // would need another full-screen backdrop pass.
                final sigma = 2.5 * strength;
                return BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: sigma,
                    sigmaY: sigma,
                    tileMode: ui.TileMode.clamp,
                  ),
                  child: shade,
                );
              },
            ),
          ),
        ),
      );
    },
    child: child,
  );

  void show(BuildContext context) {
    _removal?.cancel();
    _removal = null;
    _duration = NexMotion.of(context, NexMotion.fast);
    final alreadyShowing = _portal.isShowing;
    _portal.show();
    if (alreadyShowing || _duration == Duration.zero) {
      _visible.value = true;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && _portal.isShowing && _removal == null) {
          _visible.value = true;
        }
      });
    }
  }

  void hide() {
    if (!_portal.isShowing || _removal != null) return;
    _visible.value = false;
    if (_duration == Duration.zero) {
      _portal.hide();
      return;
    }
    _removal = Timer(_duration, () {
      _portal.hide();
      _removal = null;
    });
  }

  void dispose() {
    _removal?.cancel();
    _visible.dispose();
  }
}

/// Excludes the actual card paint bounds, in overlay coordinates, without
/// copying the note, moving its widget, or intercepting any input.
class _HoldMenuBackdropClip extends CustomClipper<Path> {
  const _HoldMenuBackdropClip({required this.card, required this.transform});

  final RRect card;
  final Matrix4 transform;

  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    (Path()..addRRect(card)).transform(transform.storage),
  );

  @override
  bool shouldReclip(_HoldMenuBackdropClip oldClipper) =>
      card != oldClipper.card || transform != oldClipper.transform;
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

/// Closes the scrim before callers act on the menu result. An item can also
/// open a route directly from its tap callback, while the menu is closing.
void _closeMenuScrim(Route<void> route) {
  final navigator = route.navigator;
  if (navigator == null || !navigator.mounted || !route.isActive) return;
  if (route.isCurrent) {
    navigator.pop();
  } else {
    navigator.removeRoute(route);
  }
}

AnimationStyle _nexPopupAnimation(BuildContext context) => AnimationStyle(
  duration: NexMotion.of(context, NexMotion.standard),
  curve: NexMotion.curve,
);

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
      popUpAnimationStyle: _nexPopupAnimation(context),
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
    _closeMenuScrim(scrim);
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
    transitionDuration: NexMotion.of(context, NexMotion.standard),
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
        child: AnimatedBuilder(
          animation: curved,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, NexSpacing.xs * (1 - curved.value)),
            child: child,
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.98, end: 1).animate(curved),
            alignment: Directionality.of(context) == TextDirection.rtl
                ? Alignment.bottomLeft
                : Alignment.bottomRight,
            child: child,
          ),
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

  void _showScrim() {
    if (_scrim?.isActive ?? false) return;
    final navigator = Navigator.of(context);
    _scrim = _nexMenuScrimRoute(context);
    navigator.push(_scrim!);
  }

  void _hideScrim() {
    final route = _scrim;
    _scrim = null;
    if (route != null) _closeMenuScrim(route);
  }

  @override
  void dispose() {
    final route = _scrim;
    if (route != null) {
      // Disposal may occur during a navigator update or widget finalization.
      final binding = WidgetsBinding.instance;
      binding.addPostFrameCallback((_) => _closeMenuScrim(route));
      binding.ensureVisualUpdate();
    }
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
          widget.popUpAnimationStyle ?? _nexPopupAnimation(context),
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
