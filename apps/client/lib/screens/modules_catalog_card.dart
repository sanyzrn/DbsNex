part of 'modules_screen.dart';

/// The catalog keeps a single row geometry for all modules and transitions.
class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    super.key,
    required this.module,
    required this.installed,
    required this.phase,
    required this.progress,
    required this.pending,
    required this.onPreview,
    required this.onToggle,
  });

  final NexModule module;
  final bool installed;
  final ModuleInstallPhase phase;
  final Animation<double> progress;
  final bool pending;
  final VoidCallback? onPreview;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final hue = module.hue.of(theme.brightness);
    final title = theme.textTheme.titleMedium!.copyWith(height: 1.3);
    final subtitle = theme.textTheme.bodyMedium!.copyWith(
      height: 1.3,
      color: scheme.onSurfaceVariant,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final textHeight =
        (scaler.scale(title.fontSize!) * title.height! +
                2 * scaler.scale(subtitle.fontSize!) * subtitle.height!)
            .ceilToDouble();
    final animating = phase != ModuleInstallPhase.idle;
    final removing = phase == ModuleInstallPhase.removing;
    return NexViewportCard(
      radius: NexRadius.lg,
      child: NexSurface(
        color: scheme.surfaceContainerLow,
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            if (animating)
              Positioned.fill(
                child: Semantics(
                  liveRegion: true,
                  label: removing
                      ? l10n.moduleStepRemoveFromTools
                      : l10n.moduleStepAddToTools,
                  child: _CatalogFill(
                    key: ValueKey('module-${module.id}-fill'),
                    hue: hue,
                    progress: progress,
                    removing: removing,
                  ),
                ),
              ),
            // A transparent material over the effect keeps ink and focus visible.
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPreview,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.md,
                    vertical: NexSpacing.md,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: textHeight.clamp(
                        nexMinTapTarget,
                        double.infinity,
                      ),
                    ),
                    child: Row(
                      children: [
                        ModuleInstallGlyph(
                          icon: module.icon,
                          color: hue,
                          phase: phase,
                          progress: animating
                              ? progress
                              : kAlwaysDismissedAnimation,
                          effectOutset: NexSpacing.md,
                        ),
                        const SizedBox(width: NexSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                module.title(l10n),
                                style: title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                module.tagline(l10n),
                                style: subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        SizedBox.square(
                          dimension: nexMinTapTarget,
                          child: pending
                              ? null
                              : IconButton(
                                  key: ValueKey(
                                    'module-${module.id}-quick-${installed ? 'remove' : 'add'}',
                                  ),
                                  tooltip: installed
                                      ? l10n.moduleRemove
                                      : l10n.moduleAdd,
                                  color: installed
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                  icon: Icon(
                                    installed
                                        ? Icons.remove_rounded
                                        : Icons.add_rounded,
                                    size: 24,
                                  ),
                                  onPressed: onToggle,
                                ),
                        ),
                      ],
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
}

/// One bounded sweep washes the whole card, then drains in reverse on removal.
class _CatalogFill extends StatelessWidget {
  const _CatalogFill({
    super.key,
    required this.hue,
    required this.progress,
    required this.removing,
  });

  final Color hue;
  final Animation<double> progress;
  final bool removing;

  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final strength = contrast ? 0.1 : (dark ? 0.29 : 0.23);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: progress,
        builder: (context, _) {
          final t = NexMotion.moveCurve.transform(progress.value);
          return FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: removing ? 1 - t : t,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.bottomStart,
                  end: AlignmentDirectional.topEnd,
                  colors: [
                    hue.withValues(alpha: strength * 0.6),
                    hue.withValues(alpha: strength),
                    hue.withValues(alpha: strength * 0.45),
                    hue.withValues(alpha: 0),
                  ],
                  stops: const [0, 0.54, 0.87, 1],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
