part of '../timeline_screen.dart';

enum _HomeSection { pins, dates, tip }

extension _TimelineHomePanel on TimelineScreenState {
  Widget _mountainActions(AppLocalizations l) {
    final prefs = widget.preferences;
    final pins = nexPinnedTools(
      context,
      services: widget.services,
      preferences: prefs,
    );
    return SizedBox(
      height: nexMinTapTarget,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: NexToolDates(
                        preferences: prefs,
                        services: widget.services,
                        hidden: widget.locked,
                        compactBuilder: (count) {
                          final number = nexDigits(
                            '$count',
                            persian: l.localeName.startsWith('fa'),
                          );
                          return _HomePill(
                            key: const ValueKey('home-dates'),
                            label: '${l.toolDatesTitle} · $number',
                            open: () => _openHomePanel(_HomeSection.dates),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                                const SizedBox(width: NexSpacing.xs),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      l.homeDueCount(number),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            shadows: nexSkyShadows(
                                              Colors.white,
                                            ),
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    NexHomeTip(
                      preferences: prefs,
                      notes: _model.all ?? const <Note>[],
                      hidden: widget.locked,
                      onOpen: _openTipTarget,
                      compactBuilder: () => _HomePill(
                        key: const ValueKey('home-tips'),
                        label: l.layoutTips,
                        open: () => _openHomePanel(_HomeSection.tip),
                        child: const Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: nexMinTapTarget),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: NexAnimatedSize(
                  child: pins.isEmpty || widget.locked
                      ? const SizedBox.shrink()
                      : _HomePill(
                          key: const ValueKey('home-tools'),
                          label: l.homeTools,
                          open: () => _openHomePanel(_HomeSection.pins),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final pin in pins.take(3))
                                  Align(
                                    widthFactor: .88,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: Color.lerp(
                                        Colors.white,
                                        pin.hue.light,
                                        .18,
                                      ),
                                      child: Icon(
                                        pin.locked
                                            ? Icons.lock_outline
                                            : pin.icon,
                                        size: 15,
                                        color: pin.hue.light,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: NexSpacing.sm),
                                const SizedBox(
                                  width: 1,
                                  height: 16,
                                  child: ColoredBox(color: Colors.white38),
                                ),
                                const SizedBox(width: NexSpacing.sm),
                                const Icon(Icons.grid_view_rounded, size: 17),
                              ],
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openHomePanel(_HomeSection first) async {
    if (widget.locked || _claimedByOverlay()) return;
    _tick();
    final prefs = widget.preferences;
    final target = await nexShowSheet<NexTipTarget>(
      context: context,
      builder: (sheet) {
        final l = AppLocalizations.of(sheet);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
                child: Text(
                  l.homeTools,
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: NexSpacing.sm),
              for (final section in [
                first,
                ..._HomeSection.values.where((s) => s != first),
              ])
                switch (section) {
                  _HomeSection.pins => PinnedTools(
                    services: widget.services,
                    preferences: prefs,
                  ),
                  _HomeSection.dates => NexToolDates(
                    services: widget.services,
                    preferences: prefs,
                  ),
                  _HomeSection.tip => NexHomeTip(
                    preferences: prefs,
                    notes: _model.all ?? const <Note>[],
                    onOpen: (action) => Navigator.of(sheet).pop(action),
                  ),
                },
            ],
          ),
        );
      },
    );
    if (mounted && target != null && !widget.locked) _openTipTarget(target);
  }
}

class _HomePill extends StatelessWidget {
  const _HomePill({
    super.key,
    required this.label,
    required this.open,
    required this.child,
  });
  final String label;
  final VoidCallback open;
  final Widget child;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: NexTappable(
      onTap: open,
      shape: const StadiumBorder(),
      child: Center(
        widthFactor: 1,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(side: BorderSide(color: Colors.white38)),
            color: MediaQuery.highContrastOf(context)
                ? Colors.black
                : Color.alphaBlend(
                    Colors.white.withValues(alpha: .14),
                    Colors.black.withValues(alpha: .38),
                  ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
            child: SizedBox(
              height: 36,
              child: IconTheme.merge(
                data: IconThemeData(
                  color: Colors.white,
                  shadows: nexSkyShadows(Colors.white),
                ),
                child: Center(widthFactor: 1, child: child),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
