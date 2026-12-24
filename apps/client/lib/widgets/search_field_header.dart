import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'nex_brand.dart';

/// How tall the search field's sliver is: the field itself plus its padding.
const nexSearchHeaderExtent = nexMinTapTarget + NexSpacing.md * 2;

/// Shared [TapRegion.groupId] between the search field and its results — see
/// the field's own tap-outside handling below for why a result needs to be a
/// member of this group rather than just "not the field".
const nexSearchTapGroup = 'nex-search-tap-group';

/// The query field, living above the first card rather than on a screen of its
/// own.
///
/// It is a sliver at the very top of the timeline, and the list starts scrolled
/// past it. Pulling down brings it in — the iOS Mail arrangement — and because
/// it is genuinely part of the list rather than an overscroll effect, it
/// behaves the same under Android's clamping physics and iOS's bouncing ones.
///
/// The field is clipped by the viewport as it enters. Fading the entire
/// glass surface put it in an opacity layer, changing its blend colour until
/// the fade ended and making an emerging control harder to touch.
class SearchFieldHeader extends SliverPersistentHeaderDelegate {
  const SearchFieldHeader({
    required this.controller,
    required this.focusNode,
    required this.searching,
    required this.onTap,
    required this.onChanged,
    required this.onClear,
    this.onSubmitted,
    this.anchor,
    this.filterCount = 0,
    this.onShowFilters,
    this.trailing,
    this.extent = nexSearchHeaderExtent,
    this.gutter = NexSpacing.md,
    this.maxWidth,
  });

  /// Attached to the field's own box, so the first-run tour can measure where
  /// it actually is. Null everywhere the tour is not running.
  final GlobalKey? anchor;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool searching;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  /// The keyboard's own Search key: run the query now rather than waiting
  /// out the debounce. The button used to only lower the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// How many chip filters are active — drawn as a dot on the filter button,
  /// because a filter that is silently narrowing every search is a filter
  /// someone will eventually describe as "search is broken".
  final int filterCount;

  /// Opens the filter sheet. Null on surfaces that have no filter sheet.
  final VoidCallback? onShowFilters;

  /// Beside the field, outside it, while not searching: the timeline's own
  /// filter button, which used to need a row of its own under the field.
  final Widget? trailing;
  final double extent;

  /// The side padding, and the widest the row gets (left alone on a phone;
  /// the desktop lines it up with its grid and keeps the field a field).
  final double gutter;
  final double? maxWidth;

  // Fixed, both of them, and the header is never pinned.
  //
  // `SliverPersistentHeader` builds a different render-object subclass for
  // pinned than for scrolling, so toggling that flag swaps the object under
  // the viewport, which then paints a sliver it never laid out. Varying a
  // *pinned* delegate's extents instead fails the same way. One shape, always:
  // the field scrolls with the list, which is also what iOS Mail does — pull
  // back to the top and it is there again.
  @override
  double get minExtent => 0;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ClipRect(
      child: NexSearchTapRegion(
        searching: searching,
        controller: controller,
        focusNode: focusNode,
        filterCount: filterCount,
        onClear: onClear,
        // No backing behind the row. The tag row below this one needs one,
        // because it is pinned and the list genuinely runs beneath it; this
        // header is not pinned and never has anything behind it — it scrolls
        // away with the list like any other item. Painted anyway, it was a
        // band of flat colour drawn straight across whatever background the
        // reader had chosen, which is the same thing that was wrong with the
        // tag row's and is more obvious here because this strip is taller.
        child: Padding(
          // Leave room for the halo to fade before the scrolling clip.
          padding: EdgeInsets.symmetric(
            horizontal: gutter,
            vertical: NexSpacing.md,
          ),
          child: _capped(
            Row(
              children: [
                Expanded(
                  child: NexSearchPill(
                    controller: controller,
                    focusNode: focusNode,
                    searching: searching,
                    onTap: onTap,
                    onChanged: onChanged,
                    onClear: onClear,
                    onSubmitted: onSubmitted,
                    anchor: anchor,
                    filterCount: filterCount,
                    onShowFilters: onShowFilters,
                  ),
                ),
                // Gives its room to the field as search opens, rather than
                // vanishing on the frame the field is tapped.
                if (trailing case final trailing?)
                  NexInlineReveal(
                    shown: !searching,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: NexSpacing.sm,
                      ),
                      child: trailing,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _capped(Widget row) => maxWidth == null
      ? row
      : Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth!),
            child: row,
          ),
        );

  /// Always.
  ///
  /// This used to compare the delegate's own three fields, which is what the
  /// API invites — and it is wrong for any header that reads its colours from
  /// the theme. `shouldRebuild` gates whether the cached subtree is thrown
  /// away, and a theme change does not touch `searching`, `controller` or
  /// `focusNode`, so switching between light and dark left this header painted
  /// in the colours of the theme the app happened to launch in: a black strip
  /// across a light timeline, or a white one across a dark timeline, depending
  /// on which way you switched.
  ///
  /// A field and a row of icons is cheap to rebuild, and the state that must
  /// survive — the query and the focus — lives in the controller and the focus
  /// node, both owned outside this delegate.
  @override
  bool shouldRebuild(SearchFieldHeader old) => true;
}

/// The search field as a pill: the icon, the words being typed, and — once
/// searching — the search's own filters and the way out.
///
/// On a phone it lives in the app bar (2.8.0), beside the wordmark, where it
/// stays put however far the list has moved: search is the second thing this
/// app is for, and a field that scrolled away with the notes had to be
/// scrolled back to before it could be used. In a wide window it is still
/// the list's first row ([SearchFieldHeader]). One widget draws both.
class NexSearchPill extends StatelessWidget {
  const NexSearchPill({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.searching,
    required this.onTap,
    required this.onChanged,
    required this.onClear,
    this.onSubmitted,
    this.anchor,
    this.filterCount = 0,
    this.onShowFilters,
    this.resting,
    this.landscapeInk,
    this.landscapeAmount = 0,
  });

  /// Attached to the field's own box, so the first-run tour can measure where
  /// it actually is. Null everywhere the tour is not running.
  final GlobalKey? anchor;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool searching;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ValueChanged<String>? onSubmitted;
  final int filterCount;
  final VoidCallback? onShowFilters;

  /// Inside the pill's end while not searching — the timeline's own filter
  /// button, when there is no tag row for it to head. It gives its place to
  /// the search's filters and the ✕ as search opens.
  final Widget? resting;
  final Color? landscapeInk;
  final double landscapeAmount;

  Color get _landscapeFill =>
      (landscapeInk == Colors.white ? Colors.black : Colors.white).withValues(
        alpha: .68,
      );

  Color _ink(Color normal) =>
      Color.lerp(normal, landscapeInk ?? normal, landscapeAmount)!;

  /// The field, its edge and its icon easing to the accent as search opens
  /// and back as it closes, on the same beat as everything around it.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return _pill(context, l10n, scheme, (
      full: _hintWidth(context, l10n.searchHint),
      short: _hintWidth(context, l10n.search),
    ));
  }

  static final _hintWidthCache = <Object, double>{};

  /// "Search notes…" when the field has room for all of it, "Search" when
  /// it does not. Measured rather than guessed: the same field is wide in
  /// English and tight in Persian, whose invitation is half as long again.
  double _hintWidth(BuildContext context, String hint) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final key = (hint, style, direction, locale, scaler);
    final cached = _hintWidthCache[key];
    if (cached != null) return cached;
    final painter = TextPainter(
      text: TextSpan(text: hint, style: style),
      textDirection: direction,
      locale: locale,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    if (_hintWidthCache.length > 32) _hintWidthCache.clear();
    _hintWidthCache[key] = width;
    return width;
  }

  Widget _pill(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    ({double full, double short}) hintWidths,
  ) => TweenAnimationBuilder<double>(
    tween: Tween(end: searching ? 1 : 0),
    duration: NexMotion.of(context, NexMotion.enter),
    curve: NexMotion.curve,
    // Lit as it opens: a soft halo in the accent, rather than only a hairline
    // changing colour, which was too slight to read as anything happening.
    builder: (context, focus, _) => DecoratedBox(
      key: const ValueKey('search-focus-halo'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NexRadius.pill),
        boxShadow: [
          if (focus > 0 && !context.nexVisualStyle.minimal)
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.22 * focus),
              blurRadius: 8 * focus,
            ),
        ],
      ),
      child: _pillAt(context, l10n, scheme, focus, hintWidths),
    ),
  );

  Widget _pillAt(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme scheme,
    double focus,
    ({double full, double short}) hintWidths,
  ) => NexGlassSurface(
    blur: false,
    borderRadius: BorderRadius.circular(NexRadius.pill),
    showShadow: false,
    fallbackColor: Color.lerp(
      scheme.surfaceContainerLowest,
      _landscapeFill,
      landscapeAmount,
    ),
    // One node for the whole pill: the field's name and actions on
    // the pill's 48px, rather than a nameless target around a field
    // only 20px tall.
    child: MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Material(
          key: anchor,
          animationDuration: landscapeInk == null
              ? kThemeChangeDuration
              : Duration.zero,
          color: context.nexVisualStyle.liquidGlass && landscapeInk != null
              ? _landscapeFill.withValues(alpha: .8 * landscapeAmount)
              : Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(
              color: Color.lerp(
                scheme.primary.withValues(alpha: focus),
                landscapeInk?.withValues(alpha: .32),
                landscapeAmount,
              )!,
              width: 1.4 * focus + landscapeAmount * (1 - focus),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final width = bounds.maxWidth;
              // In a bar that shares its room with the wordmark or a lock
              // button, the pill gives ground in a fixed order: first its
              // padding, then the decorative search icon, then the resting
              // filter, then the searching filter button — the way out of
              // search stays longest. Each control keeps its full 48dp
              // target while it is shown, and the text field takes what is
              // left, so a narrow bar never overflows.
              const iconRoom = 20.0 + NexSpacing.sm;
              const minText = 24.0;
              final compact = width < 140;
              final padding =
                  (compact ? NexSpacing.sm : NexSpacing.md) +
                  (compact ? NexSpacing.xs : NexSpacing.sm);
              final closeFits = width >= padding + nexMinTapTarget;
              final showTune =
                  searching &&
                  closeFits &&
                  width >= padding + nexMinTapTarget * 2 + minText;
              final endControls = searching
                  ? (closeFits ? (showTune ? 96.0 : 48.0) : 0.0)
                  : (resting == null ? 0.0 : 48.0);
              final showIcon =
                  width >=
                  padding + endControls + iconRoom + NexSpacing.sm + minText;
              final iconWidth = showIcon ? iconRoom : 0.0;
              final showResting =
                  resting != null &&
                  width >= padding + iconWidth + nexMinTapTarget + minText;
              final showClose = searching && closeFits;
              return Padding(
                padding: EdgeInsetsDirectional.only(
                  start: compact ? NexSpacing.sm : NexSpacing.md,
                  end: compact ? NexSpacing.xs : NexSpacing.sm,
                ),
                child: ConstrainedBox(
                  // One height, focused or not. The clear button only exists
                  // while searching, and it is the tallest thing in the row —
                  // so the field grew by several pixels the moment it was
                  // tapped, which read as the control jumping under the finger.
                  // This is also the tap-target floor, which the resting state
                  // was under.
                  constraints: const BoxConstraints(minHeight: nexMinTapTarget),
                  child: Row(
                    children: [
                      if (showIcon) ...[
                        Icon(
                          Icons.search,
                          shadows: nexSkyShadows(landscapeInk, landscapeAmount),
                          size: 20,
                          color: Color.lerp(
                            _ink(scheme.onSurfaceVariant),
                            scheme.primary,
                            focus,
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                      ],
                      Expanded(
                        // A Persian query laid out left to right, in the one
                        // field in the app most likely to be typed in either
                        // language. The same treatment every other field has.
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final hint = hintWidths.full <= box.maxWidth
                                ? l10n.searchHint
                                : hintWidths.short <= box.maxWidth
                                ? l10n.search
                                : null;
                            return Semantics(
                              // The icon is the visible prompt in a pill too
                              // narrow to show the short hint in full; when the
                              // icon has also given way, the label keeps a
                              // named search target.
                              label: hint == null ? l10n.search : null,
                              child: NexAutoDirection(
                                controller: controller,
                                builder: (context, direction) =>
                                    NexVisualCaretKeys(
                                      child: TextField(
                                        controller: controller,
                                        selectionWidthStyle:
                                            BoxWidthStyle.tight,
                                        contextMenuBuilder: nexReadingMenu,
                                        textDirection: direction,
                                        textAlign: TextAlign.start,
                                        focusNode: focusNode,
                                        onTap: onTap,
                                        onChanged: onChanged,
                                        onSubmitted: onSubmitted,
                                        textInputAction: TextInputAction.search,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                        // The caret is one of the few places the accent is
                                        // spent: it means the app is listening.
                                        cursorColor: scheme.primary,
                                        decoration: InputDecoration(
                                          isDense: true,
                                          // The app's InputDecorationTheme frames, fills
                                          // and pads every field, which is right for a
                                          // form and wrong here: the pill around this row
                                          // is already the surface, so the theme drew a
                                          // second rounded box inside it with the search
                                          // icon stranded outside it.
                                          //
                                          // Every one of these has to be named. `border`
                                          // is only the fallback: `InputDecorator` paints
                                          // `enabledBorder ?? border` at rest and
                                          // `focusedBorder ?? border` while focused, and
                                          // `applyDefaults` fills a null one from the
                                          // theme — which sets both. So `border: none`
                                          // alone removed nothing, and the inner box went
                                          // on showing in exactly the two states the
                                          // field is ever in: a soft outline at rest and
                                          // an accent one under the caret, each drawn
                                          // inside the pill's own matching edge.
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          disabledBorder: InputBorder.none,
                                          errorBorder: InputBorder.none,
                                          focusedErrorBorder: InputBorder.none,
                                          filled: false,
                                          contentPadding: EdgeInsets.zero,
                                          hintText: hint,
                                          hintStyle: landscapeInk == null
                                              ? null
                                              : Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      shadows: nexSkyShadows(
                                                        landscapeInk,
                                                        landscapeAmount,
                                                      ),
                                                      color: _ink(
                                                        scheme.onSurfaceVariant,
                                                      ),
                                                    ),
                                        ),
                                      ),
                                    ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (resting case final resting?)
                        if (showResting)
                          NexInlineReveal(shown: !searching, child: resting),
                      NexInlineReveal(
                        shown: searching && (showClose || showTune),
                        // Part of the field, for the keyboard's sake: filters
                        // and the way out answer the first touch, typing or
                        // not.
                        child: TextFieldTapRegion(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (showTune)
                                IconButton(
                                  tooltip: l10n.showFilters,
                                  iconSize: 20,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: onShowFilters,
                                  icon: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      const Icon(Icons.tune),
                                      if (filterCount > 0)
                                        PositionedDirectional(
                                          end: -2,
                                          top: -2,
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: scheme.primary,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              if (showClose)
                                _SearchCloseButton(
                                  controller: controller,
                                  closeTooltip: l10n.closeLabel,
                                  clearTooltip: l10n.clear,
                                  onPressed: onClear,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// The search field's "a touch outside" rule, shared by the app bar's pill
/// and the wide window's header.
///
/// A tap anywhere outside the field closes search the same way the ✕ does —
/// the ✕ was the only way out, so leaving search meant aiming for one small
/// target instead of just tapping whatever you meant to look at. A result
/// card shares [nexSearchTapGroup] with this region precisely so tapping *it*
/// does not count as "outside": that tap fires on pointer-down, before the
/// card's own onTap would resolve, so without the group the card never got a
/// chance to open — search silently closed back to the timeline instead.
class NexSearchTapRegion extends StatelessWidget {
  const NexSearchTapRegion({
    super.key,
    required this.searching,
    required this.controller,
    required this.focusNode,
    required this.onClear,
    this.filterCount = 0,
    required this.child,
  });

  final bool searching;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClear;
  final int filterCount;
  final Widget child;

  @override
  Widget build(BuildContext context) => TapRegion(
    groupId: nexSearchTapGroup,
    onTapOutside: (_) {
      if (!searching) return;
      // Words typed or filters active: a touch outside only ever puts the
      // keyboard away — never also leaves. A touch on the empty space under
      // short results is how scrolls begin. With a blank search, a touch
      // outside leaves at once.
      final active = controller.text.isNotEmpty || filterCount > 0;
      if (active) {
        // Put away here rather than left to the app's dismisser: on the
        // timeline the touch can be claimed before it gets there.
        focusNode.unfocus();
        return;
      }
      onClear();
    },
    child: child,
  );
}

/// Something that makes room for itself as it arrives and gives the room
/// back as it leaves, fading as it goes — the field's buttons, and the
/// filter beside it.
class NexInlineReveal extends StatelessWidget {
  const NexInlineReveal({super.key, required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: NexMotion.of(context, NexMotion.standard),
    reverseDuration: NexMotion.of(context, NexMotion.fast),
    switchInCurve: NexMotion.curve,
    switchOutCurve: NexMotion.exitCurve,
    // Grown sideways from its start edge, and centred on the row's height.
    // A horizontal SizeTransition aligns its child to the top as well, which
    // set the filter and clear buttons above the middle of the field.
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ClipRect(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, child) => Align(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: animation.value.clamp(0.0, 1.0),
            heightFactor: 1,
            child: child,
          ),
          child: child,
        ),
      ),
    ),
    child: shown
        ? KeyedSubtree(key: const ValueKey(true), child: child)
        : const SizedBox.shrink(key: ValueKey(false)),
  );
}

/// Rebuilds only when the field crosses between empty and non-empty, instead
/// of on every character typed or caret movement.
class _SearchCloseButton extends StatefulWidget {
  const _SearchCloseButton({
    required this.controller,
    required this.closeTooltip,
    required this.clearTooltip,
    required this.onPressed,
  });

  final TextEditingController controller;
  final String closeTooltip;
  final String clearTooltip;
  final VoidCallback onPressed;

  @override
  State<_SearchCloseButton> createState() => _SearchCloseButtonState();
}

class _SearchCloseButtonState extends State<_SearchCloseButton> {
  late bool _empty = widget.controller.text.isEmpty;

  void _watch() {
    final empty = widget.controller.text.isEmpty;
    if (empty != _empty) setState(() => _empty = empty);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_watch);
  }

  @override
  void didUpdateWidget(_SearchCloseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_watch);
      widget.controller.addListener(_watch);
      _empty = widget.controller.text.isEmpty;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_watch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _empty ? widget.closeTooltip : widget.clearTooltip,
    iconSize: 20,
    visualDensity: VisualDensity.compact,
    onPressed: widget.onPressed,
    icon: const Icon(Icons.close),
  );
}
