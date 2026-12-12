import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/article_document.dart';
import 'reader_typography.dart';

/// Editorial skeleton while an article is fetched on demand.
class ReaderLoadingView extends StatelessWidget {
  const ReaderLoadingView({
    super.key,
    required this.siteLabel,
    this.initialTitle,
  });

  final String siteLabel;
  final String? initialTitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final horizontal = NexReaderTypography.horizontalPaddingFor(context);

    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        horizontal,
        NexSpacing.lg,
        horizontal,
        NexSpacing.xl,
      ),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: NexReaderTypography.maxReadingWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  siteLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                if (initialTitle != null &&
                    initialTitle!.trim().isNotEmpty) ...[
                  Text(
                    initialTitle!.trim(),
                    textDirection:
                        nexDominantDirectionOf(initialTitle) ??
                        Directionality.of(context),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                ] else ...[
                  const NexSkeleton(height: 26),
                  const SizedBox(height: NexSpacing.sm),
                  const FractionallySizedBox(
                    widthFactor: 0.72,
                    alignment: AlignmentDirectional.centerStart,
                    child: NexSkeleton(height: 26),
                  ),
                  const SizedBox(height: NexSpacing.lg),
                ],
                Text(
                  l10n.readerLoading,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.lg),
                for (final widthFactor in const [
                  1.0,
                  0.94,
                  0.88,
                  0.62,
                  1.0,
                  0.91,
                  0.78,
                ]) ...[
                  FractionallySizedBox(
                    widthFactor: widthFactor,
                    alignment: AlignmentDirectional.centerStart,
                    child: const NexSkeleton(height: 14),
                  ),
                  const SizedBox(height: NexSpacing.sm + 4),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Calm failure state when a page cannot be fetched or simplified. Always
/// reassures the user that their saved note is untouched and offers opening
/// the original URL in their browser.
class ReaderErrorView extends StatelessWidget {
  const ReaderErrorView({
    super.key,
    required this.reason,
    required this.hostLabel,
    required this.onOpenInBrowser,
    required this.onRetry,
  });

  final NexArticleFailure reason;
  final String hostLabel;
  final VoidCallback onOpenInBrowser;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final (
      IconData icon,
      String title,
      String body,
      bool showRetry,
    ) = switch (reason) {
      NexArticleFailure.network => (
        Icons.wifi_off_rounded,
        l10n.readerErrorNetworkTitle,
        l10n.readerErrorNetworkBody,
        true,
      ),
      NexArticleFailure.accessRestricted => (
        Icons.lock_outline_rounded,
        l10n.readerErrorRestrictedTitle,
        l10n.readerErrorRestrictedBody,
        false,
      ),
      NexArticleFailure.unreadable => (
        Icons.article_outlined,
        l10n.readerErrorUnreadableTitle,
        l10n.readerErrorUnreadableBody,
        true,
      ),
    };

    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.all(NexSpacing.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - NexSpacing.xl * 2).clamp(
              0.0,
              double.infinity,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 28, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  if (hostLabel.isNotEmpty) ...[
                    Text(
                      hostLabel,
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NexSpacing.xs),
                  ],
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.lg),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: NexSpacing.sm,
                    runSpacing: NexSpacing.sm,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('reader-error-browser'),
                        onPressed: onOpenInBrowser,
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: Text(l10n.readerOpenInBrowser),
                      ),
                      if (showRetry)
                        FilledButton.tonalIcon(
                          key: const ValueKey('reader-error-retry'),
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(l10n.readerRetry),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for adjusting reader text size, typeface, and line spacing.
class ReaderStyleSheet extends StatefulWidget {
  const ReaderStyleSheet({
    super.key,
    required this.textScale,
    required this.serif,
    required this.lineSpacing,
    required this.onChanged,
  });

  final double textScale;
  final bool serif;
  final int lineSpacing;
  final void Function({
    required double textScale,
    required bool serif,
    required int lineSpacing,
  })
  onChanged;

  static const scaleSteps = [0.88, 1.0, 1.12, 1.25, 1.4];

  @override
  State<ReaderStyleSheet> createState() => _ReaderStyleSheetState();
}

class _ReaderStyleSheetState extends State<ReaderStyleSheet> {
  late double _scale = widget.textScale;
  late bool _serif = widget.serif;
  late int _spacing = widget.lineSpacing;

  int get _stepIndex {
    var best = 1;
    var bestDiff = double.infinity;
    for (var i = 0; i < ReaderStyleSheet.scaleSteps.length; i++) {
      final diff = (ReaderStyleSheet.scaleSteps[i] - _scale).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = i;
      }
    }
    return best;
  }

  void _emit() =>
      widget.onChanged(textScale: _scale, serif: _serif, lineSpacing: _spacing);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final step = _stepIndex;
    final percent = nexDigits(
      '${(_scale * 100).round()}${persian ? '٪' : '%'}',
      persian: persian,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.xs,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.readerStyleTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.md),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.readerTextSize,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                key: const ValueKey('reader-scale-down'),
                tooltip: l10n.readerDecreaseTextSize,
                onPressed: step > 0
                    ? () {
                        setState(
                          () => _scale = ReaderStyleSheet.scaleSteps[step - 1],
                        );
                        _emit();
                      }
                    : null,
                icon: const Icon(Icons.remove),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Text(
                  percent,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge,
                ),
              ),
              IconButton(
                key: const ValueKey('reader-scale-up'),
                tooltip: l10n.readerIncreaseTextSize,
                onPressed: step < ReaderStyleSheet.scaleSteps.length - 1
                    ? () {
                        setState(
                          () => _scale = ReaderStyleSheet.scaleSteps[step + 1],
                        );
                        _emit();
                      }
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          Text(l10n.readerTypeface, style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _StyleOptionTile(
                  key: const ValueKey('reader-typeface-sans'),
                  label: l10n.readerTypefaceSans,
                  selected: !_serif,
                  fontFamily: persian ? 'Vazirmatn' : 'Inter',
                  onTap: () {
                    setState(() => _serif = false);
                    _emit();
                  },
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: _StyleOptionTile(
                  key: const ValueKey('reader-typeface-serif'),
                  label: l10n.readerTypefaceSerif,
                  selected: _serif,
                  fontFamily: persian ? 'MarkaziText' : 'Fraunces',
                  onTap: () {
                    setState(() => _serif = true);
                    _emit();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          Text(l10n.readerLineSpacing, style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              for (final (int preset, String label, String keyName) in [
                (0, l10n.readerSpacingCompact, 'reader-spacing-0'),
                (1, l10n.readerSpacingBalanced, 'reader-spacing-1'),
                (2, l10n.readerSpacingAiry, 'reader-spacing-2'),
              ]) ...[
                if (preset > 0) const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: _StyleOptionTile(
                    key: ValueKey(keyName),
                    label: label,
                    selected: _spacing == preset,
                    onTap: () {
                      setState(() => _spacing = preset);
                      _emit();
                    },
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StyleOptionTile extends StatelessWidget {
  const _StyleOptionTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.fontFamily,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fill = selected
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final ink = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(NexRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NexRadius.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NexSpacing.sm,
              vertical: NexSpacing.sm,
            ),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: ink,
                  fontFamily: fontFamily,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
