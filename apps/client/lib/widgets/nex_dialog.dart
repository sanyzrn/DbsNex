import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';

import 'package:nex_ui/nex_ui.dart';
import 'package:nex_ui/widgets/nex_note_depth.dart';
import 'package:nex_ui/widgets/nex_transition_content.dart';

import '../l10n/app_localizations.dart';
import '../platform/smoothness_lab.dart';
import 'dismiss_on_overscroll.dart';
import 'route_probe.dart';
import 'nex_sheet_outline.dart';

export 'package:nex_ui/widgets/nex_note_depth.dart';

export 'package:nex_ui/nex_ui.dart' show NexAlertDialog;

part 'name_prompt.dart';

/// Wraps dialog content at a stable width.
///
/// `AlertDialog` sizes itself to its content's intrinsic width, so a dialog
/// holding a text field started as a narrow box and widened with every word
/// typed into it. Every dialog in the app is the same width now, capped so it
/// does not stretch across a desktop window.
class NexDialogBody extends StatelessWidget {
  const NexDialogBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return SizedBox(
      // maxFinite lets the dialog take the width its own constraints allow,
      // which is the platform's dialog width rather than the content's.
      width: width < 420 ? double.maxFinite : 380,
      child: child,
    );
  }
}

/// Opens a dialog the way every dialog in Nex opens: it rises a little and
/// settles in as it fades up, on [NexMotion.enter], and drops away on
/// [NexMotion.exit] — the same rhythm as a sheet, so a question asked over a
/// sheet does not move like it came from a different app.
///
/// Flutter's own `showDialog` is a 150ms fade, a different speed and shape
/// from everything around it; it is not used anywhere (`test/motion_test.dart`).
/// The arguments are the ones `showDialog` was called with in this app.
Future<T?> nexShowDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool compactMotion = false,
  bool awaitDismissal = false,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = _NexDialogRoute<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    barrierColor: context.nexVisualStyle.liquidGlass
        ? Colors.black.withValues(alpha: 0.24)
        // Explicit null disables DialogRoute's scrim instead of using its
        // default, leaving dialogs visually merged with the sheet below.
        : Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    compactMotion: compactMotion,
    reduceMotion: MediaQuery.disableAnimationsOf(context),
  );
  final result = await navigator.push<T>(route);
  // A result is normally delivered while the dialog is still fading out.
  // A caller which will leave its own sheet must wait for the overlay to go.
  if (awaitDismissal) await route.completed;
  return result;
}

class _NexDialogRoute<T> extends DialogRoute<T> {
  _NexDialogRoute({
    required super.context,
    required super.builder,
    super.barrierDismissible,
    super.barrierColor,
    super.barrierLabel,
    super.themes,
    required this.compactMotion,
    required this.reduceMotion,
  });

  final bool compactMotion;
  final bool reduceMotion;
  CurvedAnimation? _eased;
  Widget? _transition;

  @override
  Duration get transitionDuration => compactMotion
      ? (reduceMotion ? Duration.zero : NexMotion.standard)
      : NexMotion.enter;

  @override
  Duration get reverseTransitionDuration => compactMotion
      ? (reduceMotion ? Duration.zero : NexMotion.fast)
      : NexMotion.exit;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    // Keep the direction-aware curve for the route's lifetime. Each new
    // CurvedAnimation subscribes to its parent, including on rebuilds.
    if (_eased?.parent != animation) {
      _eased?.dispose();
      _eased = CurvedAnimation(
        parent: animation,
        curve: NexMotion.curve,
        reverseCurve: NexMotion.exitCurve,
      );
      _transition = _wrapTransition(_eased!, NexTransitionContent.slot);
    }
    return NexTransitionContent(content: child, child: _transition!);
  }

  Widget _wrapTransition(Animation<double> eased, Widget child) {
    if (compactMotion) {
      // A quick question over a capture sheet should not travel again while
      // the keyboard is changing the available height beneath it.
      return FadeTransition(
        opacity: eased,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.98, end: 1).animate(eased),
          child: child,
        ),
      );
    }
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(eased),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(eased),
          child: child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _transition = null;
    _eased?.dispose();
    super.dispose();
  }
}

/// How every sheet rises into view and falls away — [NexMotion.sheet]: the
/// ordinary sheet on a soft ease-out, so it reads as one smooth movement
/// rather than a snap, and leaves quicker than it came.
///
/// Until 1.99.60 only a note and the assistant rose this way and every other
/// sheet used Flutter's default slide, so two sheets opened from the same
/// screen could move differently. Now they all move alike, and like dialogs
/// and pages (see the Motion section of `docs/16-design-language.md`).
const nexSheetRise = NexMotion.sheet;

/// What a sheet is in a wide window: a centred panel, rounded all round, as
/// wide as a page of text and no taller than the window (`docs/27-desktop.md`).
/// A sheet's content is made for either; [nexShowSheet] chooses.
Future<T?> nexShowPanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
  bool swipeToClose = false,
  bool pickedOutline = false,
}) => nexShowDialog<T>(
  context: context,
  barrierDismissible: dismissible || swipeToClose,
  builder: (context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    // DialogRoute does not lift by viewInsets on its own, so lift the panel
    // once here and zero viewInsets for children (matching nexShowSheet).
    final keyboard = media.viewInsets.bottom;
    final width = math.min(nexPanelWidth, size.width - 2 * NexSpacing.lg);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery(
        data: media.copyWith(viewInsets: EdgeInsets.zero),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(160, (size.height - keyboard) * 0.88),
                minWidth: width,
                maxWidth: width,
              ),
              child: NexSheetOutline(
                enabled: pickedOutline,
                panel: true,
                child: NexGlassSurface(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(NexRadius.lg),
                  ),
                  fallbackColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLowest,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [Flexible(child: Builder(builder: builder))],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  },
);

/// How wide a panel is.
const nexPanelWidth = 560.0;

/// Opens a bottom sheet the way every bottom sheet in Nex opens.
///
/// The nine call sites had drifted into nine different presentations: some
/// declared `useSafeArea`, some wrapped a `SafeArea` by hand inside the
/// builder, and the tag merge sheet did neither — so on a device with gesture
/// navigation its last row sat under the system bar. `showDragHandle` was set
/// on most but not all, which meant the affordance telling you a sheet can be
/// dragged away appeared on some sheets and not others, with no rule behind
/// which.
///
/// `isScrollControlled` is on for all of them. It does not force a tall sheet —
/// content that sizes itself still does — it only lifts the half-screen cap
/// that would otherwise clip a long list instead of scrolling it.
///
/// [dismissible] is the one real axis of difference: the recording sheet must
/// not be swiped away mid-recording, and a sheet that cannot be dragged away
/// must not advertise a drag handle.
///
/// **The bottom `SafeArea` is not redundant with `useSafeArea`.** Flutter
/// applies `SafeArea(bottom: false)` for that flag — it guards the status bar
/// and nothing else, and its own documentation says so: "the bottom sheet
/// extends all the way to the bottom of the screen, including any system
/// intrusions." Every sheet has to inset its own bottom edge, and the ones
/// that remembered to did it three different ways. On a phone using gesture
/// navigation the intrusion is small enough to look like padding; switch the
/// same phone to three-button navigation and the sheet's last control — Delete
/// on a note, Save on a picker — sits under the navigation bar.
Future<T?> nexShowSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? barrierColor,
  bool dismissible = true,
  bool swipeToClose = false,
  bool swipeFromContent = true,
  bool contentHandlesDrag = false,
  bool pickedOutline = false,
}) => _nexShowSheet<T>(
  context: context,
  builder: builder,
  barrierColor: barrierColor,
  dismissible: dismissible,
  swipeToClose: swipeToClose,
  swipeFromContent: swipeFromContent,
  contentHandlesDrag: contentHandlesDrag,
  pickedOutline: pickedOutline,
);

Future<T?> _nexShowSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? barrierColor,
  bool dismissible = true,
  bool swipeToClose = false,
  bool swipeFromContent = true,
  bool contentHandlesDrag = false,
  bool pickedOutline = false,
  AnimationStyle? animationStyle,
}) => NexDesktopScope.isDesktop(context)
    ? nexShowPanel<T>(
        context: context,
        builder: builder,
        dismissible: dismissible,
        swipeToClose: swipeToClose,
        pickedOutline: pickedOutline,
      )
    : showModalBottomSheet<T>(
        context: context,
        // A sheet is the most-executed animation in the app, and the one
        // container that ignored "remove animations": docs/16 §6 promises
        // "appear in place" (F-01). Content is interactive from frame one
        // either way — nothing waits on the rise.
        sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : (animationStyle ?? nexSheetRise),
        // This shared wrapper supplies the glass material itself. An opaque modal
        // sheet behind it would leave the backdrop filter nothing to sample.
        // The route keeps this colour for its lifetime. If it starts transparent
        // in glass mode and the preference changes while it is open, the content
        // must supply the newly opaque surface itself.
        backgroundColor: Colors.transparent,
        barrierColor:
            barrierColor ??
            (context.nexVisualStyle.liquidGlass
                ? Colors.black.withValues(alpha: 0.24)
                : null),
        isScrollControlled: true,
        useSafeArea: true,
        // A sheet that guards unsaved work still closes from a tap on the dimmed
        // area, the same way it closes from a swipe: the barrier ends in
        // Navigator.maybePop, so the editor's PopScope decides (a clean editor
        // closes, a dirty one asks). Flutter's own drag stays off for it.
        isDismissible: dismissible || swipeToClose,
        enableDrag: dismissible && !contentHandlesDrag,
        showDragHandle: false,
        builder: (context) {
          final guarded = !dismissible && swipeToClose;
          final sheet = NexGlassSurface(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(NexRadius.xl),
            ),
            fallbackColor: Theme.of(context).colorScheme.surfaceContainerLowest,
            // A Material above the glass's painted colour: a list row's ripple is
            // drawn on the nearest Material, and the one the route provides sits
            // underneath that colour, so every tap in a sheet rippled out of sight.
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dismissible && !contentHandlesDrag)
                    const NexSheetHandle(),
                  if (guarded) const _SwipeHandle(),
                  Flexible(
                    child: SafeArea(
                      top: false,
                      // Every dismissible sheet closes when its content is pulled
                      // down past the top, not only from the handle: a scrolling
                      // body wins the drag before the sheet sees it, and a sheet
                      // that cannot be swiped away reads as stuck. Here, once, so a
                      // new sheet cannot forget it (the Cycle settings did).
                      // A Builder, so the sheet's content reads the context *under*
                      // the keyboard adjustment below, not the one above it.
                      child: dismissible && !contentHandlesDrag
                          ? NexDismissOnOverscroll(
                              child: Builder(builder: builder),
                            )
                          : Builder(builder: builder),
                    ),
                  ),
                ],
              ),
            ),
          );
          final outlined = pickedOutline
              ? NexSheetOutline(child: sheet)
              : sheet;
          final framed = guarded
              ? _SwipeToClose(fromContent: swipeFromContent, child: outlined)
              : outlined;
          // A modal sheet does not make room for the keyboard by itself: its fields
          // sat under it and could not be reached. Lift the sheet by the keyboard's
          // height, once, here — and tell what is inside the keyboard is already
          // accounted for, so a sheet that also pads for it (several did) does not
          // lift twice.
          final media = MediaQuery.of(context);
          return Padding(
            padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
            child: MediaQuery(
              data: media.copyWith(viewInsets: EdgeInsets.zero),
              child: NexNoteDepthSurface(child: framed),
            ),
          );
        },
      );

// Isolate lifetime, including ordinary opens, folders using the same path,
// effects-off requests and cancelled runs. Never infer coldness from a
// new TimelineScreen or a new diagnostic. No note or route is retained.
int _depthSheetRequests = 0;
int get nexDepthSheetRequests => _depthSheetRequests;

/// A note detail only moves the surface it was opened from. All other
/// sheets keep their current transitions, including desktop panels.
Future<T?> nexShowNoteDepthSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  NexNoteDepthSurfaceState? source,
  bool customAccent = false,
  bool localScrim = false,
  ValueChanged<ModalRoute<dynamic>>? onRoute,
  NexSmoothnessLabConfig? config,
}) {
  _depthSheetRequests++;
  final lab = config ?? NexSmoothnessLabScope.of(context);
  final behind =
      (!lab.depthEnabled && !lab.depthBlurEnabled && !localScrim) ||
          NexDesktopScope.isDesktop(context)
      ? null
      : source ?? NexNoteDepthSurfaceState.maybeOf(context);
  final percent = lab.scrimPercent.clamp(
    0,
    NexSmoothnessLabConfig.maxScrimPercent,
  );
  final navy = const Color(0xFF051730).withAlpha((percent * 255 / 100).round());
  final tone = HSLColor.fromColor(navy);
  final accent = HSLColor.fromColor(Theme.of(context).colorScheme.primary);
  final scrim = customAccent
      ? tone
            .withHue(accent.hue)
            .withSaturation(math.min(accent.saturation, tone.saturation))
            .toColor()
      : navy;
  ModalRoute<dynamic>? tracked;
  final content = GlobalKey();
  Size? readCover() {
    final box = content.currentContext?.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box.size : null;
  }

  // Cache size after layout and on changes. For an opaque sheet the
  // reverse clip can also use its actual offset after layout, without
  // scheduling another build or guessing the curve after a cancelled drag.
  void measure(ModalRoute<dynamic> route) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final size = readCover();
      if (size != null) behind?.updateCover(route, size);
    });
  }

  return _nexShowSheet<T>(
    context: context,
    barrierColor: localScrim && behind != null ? Colors.transparent : scrim,
    animationStyle: lab.sheetAnimationStyle,
    builder: (sheetContext) {
      final child = builder(sheetContext);
      if (behind == null && onRoute == null) return child;
      final opaque =
          !sheetContext.nexVisualStyle.liquidGlass &&
          Theme.of(sheetContext).colorScheme.surfaceContainerLowest.a == 1;
      return NexRouteProbe(
        onRoute: (route) {
          if (route == null || identical(route, tracked)) return;
          tracked = route;
          onRoute?.call(route);
          behind?.follow(
            route,
            measureCover: readCover,
            opaqueContent: opaque ? content : null,
            localScrim: localScrim ? scrim : null,
            blur: lab.effectiveDepthBlur,
            liveBlur: lab.liveDepthBlur,
            gradualBlur: lab.gradualDepthBlur,
            blurSigma: lab.depthBlurSigma,
            depth: lab.depthEnabled,
            curve: lab.openCurve,
            reverseCurve: lab.reverseCurve,
          );
        },
        child: behind == null
            ? child
            : NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (notification) {
                  final route = tracked;
                  if (route != null) measure(route);
                  return false;
                },
                child: SizeChangedLayoutNotifier(key: content, child: child),
              ),
      );
    },
  );
}

/// Runs the editor's existing PopScope handler. A swipe waits for this
/// decision before either completing the exit or restoring the drag position.
void nexResolveSheetDismiss(
  BuildContext context,
  Future<void> Function() onBlocked,
) {
  final scope = context.getInheritedWidgetOfExactType<_SwipeScope>();
  final decision = onBlocked();
  if (scope?.trackDecision(decision) != true) unawaited(decision);
}

/// Swipe-down for a sheet whose editor guards unsaved work — from its handle,
/// from anywhere that does not scroll, or by pulling its content past the
/// top.
///
/// Those sheets turn Flutter's own drag dismissal off, because it pops the
/// route directly and walks straight past the editor's "discard changes?"
/// question. That left them closable only by Cancel — a sheet you cannot
/// swipe away reads as stuck. This drag ends in [Navigator.maybePop]
/// instead, which is exactly the path the system back gesture takes, so the
/// editor's PopScope still decides: a clean editor closes, a dirty one asks.
class _SwipeToClose extends StatefulWidget {
  const _SwipeToClose({required this.fromContent, required this.child});

  final bool fromContent;
  final Widget child;

  @override
  State<_SwipeToClose> createState() => _SwipeToCloseState();
}

class _SwipeToCloseState extends State<_SwipeToClose>
    with SingleTickerProviderStateMixin {
  late final _offset = AnimationController.unbounded(vsync: this);
  Animation<double>? _routeAnimation;
  Future<void>? _decision;
  bool _releasing = false;

  bool get _exiting => switch (_routeAnimation?.status) {
    AnimationStatus.reverse || AnimationStatus.dismissed => true,
    _ => false,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animation = ModalRoute.of(context)?.animation;
    if (identical(animation, _routeAnimation)) return;
    _routeAnimation?.removeStatusListener(_routeStatusChanged);
    _routeAnimation = animation;
    _routeAnimation?.addStatusListener(_routeStatusChanged);
  }

  void _routeStatusChanged(AnimationStatus status) {
    // The modal route now owns the exit. Freeze the drag translation so
    // it cannot move up while the route is moving down.
    if (_exiting) _offset.stop();
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_routeStatusChanged);
    _offset.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails details) {
    if (_releasing || _exiting) return;
    _offset.value = (_offset.value + details.delta.dy).clamp(0, 10000);
  }

  void _restore() {
    if (_offset.value == 0 || _exiting) return;
    unawaited(
      _offset.animateTo(
        0,
        duration: NexMotion.of(context, NexMotion.exit),
        curve: NexMotion.curve,
      ),
    );
  }

  void _end(DragEndDetails details) {
    if (_releasing || _exiting) return;
    final height = context.size?.height ?? 400;
    final fling = (details.primaryVelocity ?? 0) > 700;
    final far = _offset.value > height * 0.25;
    if (fling || far) {
      unawaited(_attemptDismiss());
    } else {
      _restore();
    }
  }

  bool _trackDecision(Future<void> decision) {
    if (!_releasing || _decision != null) return false;
    _decision = decision;
    return true;
  }

  Future<void> _attemptDismiss() async {
    _offset.stop();
    _releasing = true;
    try {
      // maybePop honors PopScope. Its bool reports whether the request was
      // handled, not whether the sheet actually popped.
      await Navigator.of(context).maybePop();
      await _decision;
    } finally {
      _decision = null;
      _releasing = false;
      if (mounted) _restore();
    }
  }

  /// Whether the current drag is pulling the sheet down past the top of its
  /// own scrolling content.
  bool _pulling = false;

  /// From anywhere on the sheet, not only its handle: a list already at its
  /// top that is pulled further down takes the sheet with it, the way a
  /// bottom sheet does everywhere else on the phone.
  bool _onScroll(ScrollNotification n) {
    if (_releasing || _exiting || n.metrics.axis != Axis.vertical) return false;
    if (n is OverscrollNotification &&
        n.dragDetails != null &&
        (n.overscroll < 0 || _pulling)) {
      _pulling = true;
      _offset.value = (_offset.value - n.overscroll).clamp(0, 10000);
    } else if (n is ScrollUpdateNotification &&
        _pulling &&
        n.dragDetails != null) {
      // Pushed back up while pulling: the sheet rises before the content
      // scrolls.
      _offset.value = (_offset.value - n.scrollDelta!).clamp(0, 10000);
      if (_offset.value == 0) _pulling = false;
    } else if (n is ScrollEndNotification && _pulling) {
      _pulling = false;
      _end(
        DragEndDetails(primaryVelocity: n.dragDetails?.primaryVelocity ?? 0),
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final translated = AnimatedBuilder(
      animation: _offset,
      builder: (context, child) =>
          Transform.translate(offset: Offset(0, _offset.value), child: child),
      child: widget.child,
    );
    return _SwipeScope(
      onUpdate: _drag,
      onEnd: _end,
      onCancel: _restore,
      trackDecision: _trackDecision,
      child: widget.fromContent
          ? NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: GestureDetector(
                onVerticalDragUpdate: _drag,
                onVerticalDragEnd: _end,
                onVerticalDragCancel: _restore,
                child: translated,
              ),
            )
          : translated,
    );
  }
}

class _SwipeScope extends InheritedWidget {
  const _SwipeScope({
    required this.onUpdate,
    required this.onEnd,
    required this.onCancel,
    required this.trackDecision,
    required super.child,
  });

  final GestureDragUpdateCallback onUpdate;
  final GestureDragEndCallback onEnd;
  final VoidCallback onCancel;
  final bool Function(Future<void>) trackDecision;

  @override
  bool updateShouldNotify(_SwipeScope old) => false;
}

/// The one visible exit affordance on a swipe-dismissible bottom panel.
/// Also actionable by touch, keyboard and screen reader. A tap uses
/// maybePop, so guarded editors still ask before discarding work.
class NexSheetHandle extends StatelessWidget {
  const NexSheetHandle({
    super.key,
    this.height = 22,
    this.color,
    this.label,
    this.onClose,
  });

  final double height;
  final Color? color;
  final String? label;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final close =
        onClose ??
        () {
          unawaited(Navigator.of(context).maybePop());
        };
    final name = label ?? MaterialLocalizations.of(context).closeButtonLabel;
    final handle = InkWell(
      key: const ValueKey('nex-sheet-handle'),
      onTap: close,
      excludeFromSemantics: true,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: scheme.primary.withValues(alpha: 0.12),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: NexSpacing.sm),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: color ?? scheme.onSurfaceVariant.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: name,
      onTap: close,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: Material.maybeOf(context) != null
            ? handle
            : Material(type: MaterialType.transparency, child: handle),
      ),
    );
  }
}

class _SwipeHandle extends StatelessWidget {
  const _SwipeHandle();

  @override
  Widget build(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<_SwipeScope>()!;
    return GestureDetector(
      key: const ValueKey('nex-sheet-swipe-handle'),
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: scope.onUpdate,
      onVerticalDragEnd: scope.onEnd,
      onVerticalDragCancel: scope.onCancel,
      child: const NexSheetHandle(height: 28),
    );
  }
}

/// A bottom sheet body that always fills the sheet's width.
///
/// `showModalBottomSheet` does not push its content above the keyboard on
/// its own — every sheet with a text field has to add the keyboard's own
/// inset to its bottom padding by hand, or the field's last controls end up
/// hidden behind it the moment the field autofocuses. Doing that here once
/// means every [NexSheetBody] gets it for free.
class NexSheetBody extends StatelessWidget {
  const NexSheetBody({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final base = (padding ?? const EdgeInsets.all(NexSpacing.lg)).resolve(
      Directionality.of(context),
    );
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding:
            base +
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: child,
      ),
    );
  }
}
