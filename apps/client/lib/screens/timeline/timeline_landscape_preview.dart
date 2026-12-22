part of '../timeline_screen.dart';

/// Lay out the real header at Home's logical size, including the status bar.
/// Only the finished composition is scaled down to fit the settings panel.
class HomeLandscapePreview extends StatefulWidget {
  const HomeLandscapePreview({
    super.key,
    required this.options,
    required this.preferences,
    required this.clock,
  });

  final LandscapeOptions? options;
  final NexPreferences preferences;
  final DateTime Function() clock;

  @override
  State<HomeLandscapePreview> createState() => _HomeLandscapePreviewState();
}

class _HomeLandscapePreviewState extends State<HomeLandscapePreview> {
  final scroll = ScrollController();
  final query = TextEditingController();
  final focus = FocusNode(canRequestFocus: false);

  @override
  void dispose() {
    scroll.dispose();
    query.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final slot = _homeHeight(context);
    final radius = math.min(
      nexCardInsetsFor(context).left,
      _phoneCardRadius(context, widget.preferences),
    );
    final bar = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final width = MediaQuery.sizeOf(context).width;
    final height = bar + slot + radius;
    return Semantics(
      image: true,
      label: l.landscapePreview,
      excludeSemantics: true,
      child: IgnorePointer(
        child: ExcludeFocus(
          child: AspectRatio(
            aspectRatio: width / height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(NexRadius.xl),
              child: FittedBox(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: _HomeLandscape(
                    preview: true,
                    enabled: true,
                    searching: false,
                    locked: false,
                    height: slot,
                    radius: radius,
                    clock: widget.clock,
                    options: widget.options,
                    scroll: scroll,
                    child: Builder(
                      builder: (context) {
                        final ink = _LandscapeInk.of(context);
                        final scheme = Theme.of(context).colorScheme;
                        return Column(
                          children: [
                            SizedBox(
                              height: bar,
                              child: SafeArea(
                                bottom: false,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: NexSpacing.md,
                                    end: NexSpacing.sm,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _homeTitle(
                                          context,
                                          ink,
                                          onTap: () {},
                                          search: NexSearchPill(
                                            controller: query,
                                            focusNode: focus,
                                            searching: false,
                                            onTap: () {},
                                            onChanged: (_) {},
                                            onClear: () {},
                                            landscapeInk: ink.colors?.toolbar,
                                            landscapeAmount: ink.amount,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: NexSpacing.md),
                                      SizedBox.square(
                                        dimension: nexMinTapTarget,
                                        child: Center(
                                          child: ProfileAvatar(
                                            photo: null,
                                            name: '',
                                            size: 40,
                                            ring: BorderSide(
                                              color: ink.toolbar(
                                                scheme.surface,
                                              ),
                                              width: 1.5,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              height: slot - nexMinTapTarget - NexSpacing.xs,
                              child: _scenicGreeting(
                                context,
                                l,
                                hello: l.homeHi,
                                now: widget.clock().toLocal(),
                                solar: widget.preferences.solarCalendar,
                                loading: false,
                                refresh: () {},
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
