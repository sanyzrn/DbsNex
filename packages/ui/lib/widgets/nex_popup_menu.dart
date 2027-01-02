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
const nexHoldMenuEnter = Duration(milliseconds: 220);
const nexHoldMenuExit = Duration(milliseconds: 150);

/// The shadow a floating menu casts. Soft and low-opacity, so the edge reads
/// as lifted rather than outlined.
const nexMenuShadow = Color(0x38000000);

/// A menu's elevation. Higher than the old 3, which left the surface almost
/// flat against a busy page, and still light enough to stay a menu.
const nexMenuElevation = 8.0;

/// The note is lifted into the overlay with its menu. Dimming the whole
/// timeline keeps the dock and sticky headings behind both, even mid-flight.
class NexHoldMenuBackdrop extends StatelessWidget {
  const NexHoldMenuBackdrop({super.key, required this.strength});

  final double strength;

  @override
  Widget build(BuildContext context) {
    final shade = ColoredBox(
      color: nexHoldMenuScrim.withValues(alpha: nexHoldMenuScrim.a * strength),
      child: const SizedBox.expand(),
    );
    if (strength == 0 || MediaQuery.highContrastOf(context)) return shade;
    final sigma = 2.5 * strength;
    return BackdropFilter(
      filter: ui.ImageFilter.blur(
        sigmaX: sigma,
        sigmaY: sigma,
        tileMode: ui.TileMode.clamp,
      ),
      child: shade,
    );
  }
}

/// Shared scrollable surface for the note menu and toolbar menus.
class NexMenuPanel extends StatelessWidget {
  const NexMenuPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final glass = context.nexVisualStyle.liquidGlass;
    final color = Theme.of(context).colorScheme.surfaceContainerHigh;
    final borderRadius = nexDropdownRadius;
    final list = IntrinsicWidth(
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      ),
    );
    return Material(
      color: glass ? Colors.transparent : color,
      surfaceTintColor: Colors.transparent,
      shadowColor: nexMenuShadow,
      elevation: glass || context.nexVisualStyle.minimal ? 0 : nexMenuElevation,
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

/// Keep the anchor-facing edge fixed and uncover the rows away from it.
class NexMenuRevealClipper extends CustomClipper<Rect> {
  const NexMenuRevealClipper(this.above, this.progress);
  final bool above;
  final double progress;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(
    0,
    above ? size.height * (1 - progress) : 0,
    size.width,
    size.height * progress,
  );

  @override
  bool shouldReclip(NexMenuRevealClipper oldClipper) =>
      above != oldClipper.above || progress != oldClipper.progress;
}

/// Opens a menu above a toolbar; lifted anchors are centered when space allows.
Future<T?> nexShowMenuAbove<T>({
  required BuildContext context,
  required List<PopupMenuEntry<T>> items,
  Widget? liftedAnchor,
}) => _showDirectionalMenu(
  context,
  items,
  above: true,
  liftedAnchor: liftedAnchor,
);

Future<T?> _showDirectionalMenu<T>(
  BuildContext context,
  List<PopupMenuEntry<T>> items, {
  required bool above,
  bool? requestFocus,
  Widget? liftedAnchor,
}) {
  final holdEffect = liftedAnchor != null;
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final anchor = context.findRenderObject()! as RenderBox;
  final direction = Directionality.of(context);
  final initialAnchor = anchor.localToGlobal(Offset.zero) & anchor.size;
  final alignment = holdEffect
      ? Alignment.center
      : AlignmentDirectional.centerEnd.resolve(direction);
  final anchorPoint = initialAnchor.topLeft + alignment.alongSize(anchor.size);
  final localizations = MaterialLocalizations.of(context);
  return navigator.push(
    _NexDirectionalMenuRoute<T>(
      anchorPoint: anchorPoint,
      barrierColor: holdEffect ? Colors.transparent : nexMenuScrim,
      barrierLabel: localizations.modalBarrierDismissLabel,
      transitionDuration: NexMotion.of(
        context,
        holdEffect ? nexHoldMenuEnter : NexMotion.enter,
      ),
      reverseTransitionDuration: NexMotion.of(
        context,
        holdEffect ? nexHoldMenuExit : NexMotion.standard,
      ),
      requestFocus: requestFocus,
      transitionBuilder: (_, _, _, child) => child,
      pageBuilder: (dialogContext, animation, _) {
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
          LayoutBuilder(
            builder: (context, constraints) {
              // The opener can be replaced while the popup is still up, for
              // example when a narrow layout becomes a wide one.
              final currentAnchor = anchor.attached && anchor.hasSize
                  ? anchor.localToGlobal(Offset.zero) & anchor.size
                  : initialAnchor;
              final bounds = Offset.zero & constraints.biggest;
              final insets = EdgeInsets.fromLTRB(
                math.max(media.padding.left, media.viewInsets.left),
                math.max(media.viewPadding.top, media.viewInsets.top),
                math.max(media.padding.right, media.viewInsets.right),
                math.max(media.viewPadding.bottom, media.viewInsets.bottom),
              );
              final safeBounds = insets.deflateRect(bounds);
              final safe = (safeBounds.isEmpty ? bounds : safeBounds).deflate(
                NexSpacing.sm,
              );
              final layout = _DirectionalMenuLayout.fit(
                preferredAbove: above,
                anchor: currentAnchor.shift(-region.topLeft),
                safe: safe,
                alignment: alignment,
                menuConstraints: holdEffect && media.textScaler.scale(14) <= 16
                    ? const BoxConstraints(minWidth: 144, maxWidth: 200)
                    : nexMenuConstraints,
              );
              final menu = CustomSingleChildLayout(
                delegate: layout,
                child: AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) {
                    final progress = NexMotion.curve.transform(animation.value);
                    return FadeTransition(
                      opacity: AlwaysStoppedAnimation(progress),
                      child: ClipRect(
                        clipBehavior: progress == 1 ? Clip.none : Clip.hardEdge,
                        clipper: NexMenuRevealClipper(layout.above, progress),
                        child: child,
                      ),
                    );
                  },
                  child: Semantics(
                    container: true,
                    explicitChildNodes: true,
                    namesRoute: true,
                    label: localizations.popupMenuLabel,
                    role: SemanticsRole.menu,
                    child: NexMenuPanel(children: items),
                  ),
                ),
              );
              if (liftedAnchor == null) return menu;
              // Paint the sharp trigger after the shared hold-menu backdrop.
              // The transparent route barrier still handles outside taps.
              return Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: animation,
                      builder: (_, _) => NexHoldMenuBackdrop(
                        strength: NexMotion.curve.transform(animation.value),
                      ),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: currentAnchor.shift(-region.topLeft),
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: Center(child: liftedAnchor),
                      ),
                    ),
                  ),
                  menu,
                ],
              );
            },
          ),
        );
      },
    ),
  );
}

class _NexDirectionalMenuRoute<T> extends RawDialogRoute<T> {
  _NexDirectionalMenuRoute({
    required super.anchorPoint,
    required super.barrierColor,
    required super.barrierLabel,
    required super.transitionDuration,
    required this.reverseTransitionDuration,
    required super.transitionBuilder,
    required super.pageBuilder,
    super.requestFocus,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  final Duration reverseTransitionDuration;
}

class _DirectionalMenuLayout extends SingleChildLayoutDelegate {
  const _DirectionalMenuLayout({
    required this.above,
    required this.anchor,
    required this.available,
    required this.alignment,
    required this.menuConstraints,
  });

  factory _DirectionalMenuLayout.fit({
    required bool preferredAbove,
    required Rect anchor,
    required Rect safe,
    required Alignment alignment,
    BoxConstraints menuConstraints = nexMenuConstraints,
  }) {
    final top = (anchor.top - NexSpacing.xs).clamp(safe.top, safe.bottom);
    final bottom = (anchor.bottom + NexSpacing.xs).clamp(safe.top, safe.bottom);
    final above = Rect.fromLTRB(safe.left, safe.top, safe.right, top);
    final below = Rect.fromLTRB(safe.left, bottom, safe.right, safe.bottom);
    final preferred = preferredAbove ? above : below;
    final opposite = preferredAbove ? below : above;
    const minRoom = nexMinTapTarget + 2 * NexSpacing.sm;
    final flip =
        preferred.height < minRoom && opposite.height > preferred.height;
    final available = flip ? opposite : preferred;
    return _DirectionalMenuLayout(
      above: flip ? !preferredAbove : preferredAbove,
      anchor: anchor,
      available: available.height < minRoom ? safe : available,
      alignment: alignment,
      menuConstraints: menuConstraints,
    );
  }

  final bool above;
  final Rect anchor;
  final Rect available;
  final Alignment alignment;
  final BoxConstraints menuConstraints;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      menuConstraints.enforce(BoxConstraints.loose(available.size));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final maxX = math.max(available.left, available.right - childSize.width);
    final idealX =
        anchor.left + (anchor.width - childSize.width) * (alignment.x + 1) / 2;
    return Offset(
      idealX.clamp(available.left, maxX),
      above ? available.bottom - childSize.height : available.top,
    );
  }

  @override
  bool shouldRelayout(_DirectionalMenuLayout oldDelegate) =>
      above != oldDelegate.above ||
      anchor != oldDelegate.anchor ||
      available != oldDelegate.available ||
      alignment != oldDelegate.alignment ||
      menuConstraints != oldDelegate.menuConstraints;
}

/// Interactive controls that stay in an anchored menu while their state changes.
class NexMenuControls<T> extends PopupMenuEntry<T> {
  const NexMenuControls({super.key, required this.height, required this.child});

  @override
  final double height;
  final Widget child;

  @override
  bool represents(T? value) => false;

  @override
  State<NexMenuControls<T>> createState() => _NexMenuControlsState<T>();
}

class _NexMenuControlsState<T> extends State<NexMenuControls<T>> {
  @override
  Widget build(BuildContext context) => widget.child;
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
    this.revealBelow = false,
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

  /// Use the note menu reveal for a custom trigger anchored at the top.
  final bool revealBelow;

  @override
  State<NexPopupMenuButton<T>> createState() => _NexPopupMenuButtonState<T>();
}

class _NexPopupMenuButtonState<T> extends State<NexPopupMenuButton<T>> {
  DialogRoute<void>? _scrim;
  bool _directionalOpen = false;

  Future<void> _openBelow() async {
    if (_directionalOpen) return;
    final items = widget.itemBuilder(context);
    if (items.isEmpty) return;
    _directionalOpen = true;
    final result = _showDirectionalMenu(
      context,
      items,
      above: false,
      requestFocus: widget.requestFocus,
    );
    widget.onOpened?.call();
    final selected = await result;
    _directionalOpen = false;
    if (!mounted) return;
    if (selected == null) {
      widget.onCanceled?.call();
    } else {
      widget.onSelected?.call(selected);
    }
  }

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
    if (widget.revealBelow && widget.child != null) {
      return Tooltip(
        message:
            widget.tooltip ?? MaterialLocalizations.of(context).showMenuTooltip,
        child: Semantics(
          button: true,
          enabled: widget.enabled,
          child: InkWell(
            onTap: widget.enabled ? _openBelow : null,
            borderRadius: widget.borderRadius,
            child: widget.child,
          ),
        ),
      );
    }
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
