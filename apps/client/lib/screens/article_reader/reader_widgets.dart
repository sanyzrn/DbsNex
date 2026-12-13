import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/article_document.dart';
import '../../platform/display_date.dart' show nexReadableDate;
import '../../widgets/card_link.dart';
import 'reader_typography.dart';

/// Editorial header at the top of an article: site identity, reading time,
/// offline status pill, serif headline, optional byline/date, and a quiet rule.
class ArticleMasthead extends StatelessWidget {
  const ArticleMasthead({
    super.key,
    required this.article,
    required this.face,
    required this.siteIcon,
    required this.articleDirection,
    required this.typography,
    required this.solarCalendar,
  });

  final NexArticleDocument article;
  final NexLinkFace face;
  final File? siteIcon;
  final TextDirection articleDirection;
  final NexReaderTypography typography;
  final bool solarCalendar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final uiPersian = Localizations.localeOf(context).languageCode == 'fa';
    final siteLabel = (article.siteName ?? '').trim().isNotEmpty
        ? article.siteName!.trim()
        : (face.name.isNotEmpty ? face.name : face.host);
    final published = _formatPublished(
      article.publishedAt,
      solar: solarCalendar,
      persian: uiPersian,
    );
    final metaParts = <String>[
      if (article.byline != null && article.byline!.trim().isNotEmpty)
        article.byline!.trim(),
      ?published,
    ];
    final eyebrowStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );

    return Directionality(
      textDirection: articleDirection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: NexSpacing.sm,
            runSpacing: NexSpacing.xs,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NexSiteMark(
                    face: face,
                    icon: siteIcon,
                    size: 18,
                    tint: nexSiteColor(face, scheme),
                  ),
                  const SizedBox(width: NexSpacing.xs + 2),
                  Flexible(
                    child: Text(
                      siteLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: eyebrowStyle?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '·  ${l10n.readerReadingTime(article.readingMinutes)}',
                style: eyebrowStyle,
              ),
              if (article.isSavedOffline)
                DecoratedBox(
                  key: const ValueKey('reader-offline-badge'),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: NexSpacing.sm,
                      vertical: NexSpacing.xs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.offline_pin,
                          size: 14,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: NexSpacing.xs),
                        Text(
                          l10n.readerSavedOffline,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          Semantics(
            headingLevel: 1,
            child: Text(
              article.title,
              textDirection:
                  nexDominantDirectionOf(article.title) ?? articleDirection,
              style: typography.mastheadTitle,
            ),
          ),
          if (metaParts.isNotEmpty) ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              metaParts.join('  ·  '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: NexSpacing.lg),
          // Signature quiet editorial rule: short accent anchor into a faint
          // hairline, oriented with the article's reading direction.
          Row(
            children: [
              Container(
                width: 36,
                height: 2.5,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(NexRadius.pill),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Container(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.lg),
        ],
      ),
    );
  }

  static String? _formatPublished(
    String? raw, {
    required bool solar,
    required bool persian,
  }) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw.trim();
    return nexReadableDate(
      parsed.toLocal(),
      solar: solar,
      persian: persian,
      time: false,
    );
  }
}

/// Renders one semantic block of the article with per-block text direction
/// and comfortable vertical rhythm.
class ArticleBlockView extends StatelessWidget {
  const ArticleBlockView({
    super.key,
    required this.block,
    required this.articleDirection,
    required this.typography,
    required this.isFirst,
  });

  final NexArticleBlock block;
  final TextDirection articleDirection;
  final NexReaderTypography typography;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blockDir = block.kind == NexArticleBlockKind.codeBlock
        ? TextDirection.ltr
        : (nexDominantDirectionOf(block.text) ?? articleDirection);
    final blockRtl = blockDir == TextDirection.rtl;

    switch (block.kind) {
      case NexArticleBlockKind.heading1 ||
          NexArticleBlockKind.heading2 ||
          NexArticleBlockKind.heading3 ||
          NexArticleBlockKind.heading4:
        final level = switch (block.kind) {
          NexArticleBlockKind.heading1 => 1,
          NexArticleBlockKind.heading2 => 2,
          NexArticleBlockKind.heading3 => 3,
          _ => 4,
        };
        final topGap = isFirst
            ? 0.0
            : (level <= 2 ? NexSpacing.xl : NexSpacing.lg);
        return Padding(
          padding: EdgeInsets.only(top: topGap, bottom: NexSpacing.sm),
          child: Semantics(
            headingLevel: level,
            child: Text(
              block.text,
              textDirection: blockDir,
              textAlign: TextAlign.start,
              style: typography.headingStyle(level, blockRtl: blockRtl),
            ),
          ),
        );

      case NexArticleBlockKind.paragraph:
        return Padding(
          padding: EdgeInsets.only(bottom: typography.paragraphGap),
          child: Text(
            block.text,
            textDirection: blockDir,
            textAlign: TextAlign.start,
            style: typography.bodyStyle(blockRtl: blockRtl),
          ),
        );

      case NexArticleBlockKind.blockquote:
        return Padding(
          padding: EdgeInsets.only(
            top: NexSpacing.xs,
            bottom: typography.paragraphGap,
          ),
          child: Directionality(
            textDirection: blockDir,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(NexRadius.md),
                border: BorderDirectional(
                  start: BorderSide(
                    color: scheme.primary.withValues(alpha: 0.65),
                    width: 3,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.md,
                ),
                child: Text(
                  block.text,
                  textDirection: blockDir,
                  style: typography.quoteStyle(blockRtl: blockRtl),
                ),
              ),
            ),
          ),
        );

      case NexArticleBlockKind.listItem:
        final markerText = block.ordered && block.index != null
            ? '${nexDigits('${block.index}', persian: blockRtl)}.'
            : '•';
        final style = typography.bodyStyle(blockRtl: blockRtl);
        return Padding(
          padding: const EdgeInsets.only(bottom: NexSpacing.sm + 2),
          child: Directionality(
            textDirection: blockDir,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 22),
                  child: Text(
                    markerText,
                    style: style.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: NexSpacing.xs),
                Expanded(
                  child: Text(
                    block.text,
                    textDirection: blockDir,
                    style: style,
                  ),
                ),
              ],
            ),
          ),
        );

      case NexArticleBlockKind.codeBlock:
        return Padding(
          padding: EdgeInsets.only(
            top: NexSpacing.xs,
            bottom: typography.paragraphGap,
          ),
          child: NexSurface(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(NexRadius.md),
            padding: const EdgeInsets.all(NexSpacing.md),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                block.text,
                textDirection: TextDirection.ltr,
                style: typography.codeStyle,
              ),
            ),
          ),
        );

      case NexArticleBlockKind.divider:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.lg),
          child: Center(
            child: Text(
              '·   ·   ·',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                letterSpacing: 2,
              ),
            ),
          ),
        );
    }
  }
}

/// Quiet colophon at the end of the article offering offline management and
/// opening the original source in the browser.
class ArticleColophon extends StatelessWidget {
  const ArticleColophon({
    super.key,
    required this.article,
    required this.saving,
    required this.onSaveOffline,
    required this.onRemoveOffline,
    required this.onOpenInBrowser,
  });

  final NexArticleDocument article;
  final bool saving;
  final VoidCallback onSaveOffline;
  final VoidCallback onRemoveOffline;
  final VoidCallback onOpenInBrowser;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: NexSpacing.md),
        Center(
          child: Container(
            width: 28,
            height: 2,
            decoration: BoxDecoration(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(NexRadius.pill),
            ),
          ),
        ),
        const SizedBox(height: NexSpacing.lg),
        NexSurface(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          padding: const EdgeInsets.all(NexSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    article.isSavedOffline
                        ? Icons.offline_pin
                        : Icons.menu_book_outlined,
                    size: 18,
                    color: article.isSavedOffline
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Text(
                      article.isSavedOffline
                          ? l10n.readerSavedOffline
                          : l10n.readerTextOnlyNote,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
              if (article.isSavedOffline) ...[
                const SizedBox(height: NexSpacing.xs),
                Text(
                  l10n.readerTextOnlyNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: NexSpacing.md),
              Wrap(
                spacing: NexSpacing.sm,
                runSpacing: NexSpacing.sm,
                children: [
                  if (!article.isSavedOffline)
                    FilledButton.tonalIcon(
                      key: const ValueKey('reader-colophon-save'),
                      onPressed: saving ? null : onSaveOffline,
                      icon: const Icon(Icons.offline_pin_outlined, size: 18),
                      label: Text(l10n.readerSaveOffline),
                    )
                  else
                    TextButton.icon(
                      key: const ValueKey('reader-colophon-remove'),
                      onPressed: onRemoveOffline,
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.error,
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(l10n.readerRemoveOffline),
                    ),
                  TextButton.icon(
                    key: const ValueKey('reader-colophon-browser'),
                    onPressed: onOpenInBrowser,
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(l10n.readerOpenInBrowser),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: NexSpacing.xl),
      ],
    );
  }
}
