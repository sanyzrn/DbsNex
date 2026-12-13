import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../platform/article_document.dart';
import '../platform/article_extractor.dart';
import '../platform/article_store.dart';
import '../platform/link_art.dart';
import '../platform/link_reader.dart';
import '../platform/nex_preferences.dart';
import '../widgets/copy_feedback.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import 'article_reader/reader_controls.dart';
import 'article_reader/reader_typography.dart';
import 'article_reader/reader_widgets.dart';

typedef NexArticleFetcher = Future<NexArticleFetchResult> Function(String url);
typedef NexBrowserOpener = Future<bool> Function(Uri uri);

enum _ReaderMenuAction { openInBrowser, refresh, copyText, removeOffline }

/// Distraction-free in-app reading view for saved article links.
///
/// Opens saved offline copies directly from [NexArticleStore] without network
/// access, or fetches and simplifies the article on demand when tapped. Never
/// runs page scripts, never bypasses logins/paywalls, and never modifies the
/// underlying note.
class ArticleReaderScreen extends StatefulWidget {
  const ArticleReaderScreen({
    super.key,
    required this.noteId,
    required this.url,
    this.initialTitle,
    this.preferences,
    required this.store,
    this.fetchArticle,
    this.openInBrowser,
    this.related,
  });

  final String noteId;
  final String url;
  final String? initialTitle;
  final NexPreferences? preferences;
  final NexArticleStore store;
  final NexArticleFetcher? fetchArticle;
  final NexBrowserOpener? openInBrowser;
  final Widget Function(NexArticleDocument article)? related;

  @override
  State<ArticleReaderScreen> createState() => _ArticleReaderScreenState();
}

class _ArticleReaderScreenState extends State<ArticleReaderScreen> {
  final _scrollController = ScrollController();
  final _progress = ValueNotifier<double>(0);
  final _showTitleInBar = ValueNotifier<bool>(false);

  NexArticleDocument? _article;
  NexArticleFailure? _failure;
  bool _loading = true;
  bool _saving = false;
  bool _refreshing = false;

  late double _textScale = widget.preferences?.readerTextScale ?? 1.0;
  late bool _serif = widget.preferences?.readerSerif ?? false;
  late int _lineSpacing = widget.preferences?.readerLineSpacing ?? 1;

  NexArticleStore get _store => widget.store;
  LinkReader? _reader;

  Future<NexArticleFetchResult> _fetchArticle() async {
    try {
      final fetch = widget.fetchArticle;
      if (fetch != null) return await fetch(widget.url);
      final reader = _reader = LinkReader();
      try {
        return await NexArticleExtractor.fetch(widget.url, reader: reader);
      } finally {
        reader.close();
        _reader = null;
      }
    } catch (_) {
      return const NexArticleFailed(NexArticleFailure.network);
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadInitial());
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _reader?.close();
    _progress.dispose();
    _showTitleInBar.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final max = position.maxScrollExtent;
    final nextProgress = max <= 0
        ? 0.0
        : (position.pixels / max).clamp(0.0, 1.0);
    if ((nextProgress - _progress.value).abs() > 0.005 ||
        nextProgress == 0 ||
        nextProgress == 1) {
      _progress.value = nextProgress;
    }
    final scrolledPastHeader = position.pixels > 120;
    if (_showTitleInBar.value != scrolledPastHeader) {
      _showTitleInBar.value = scrolledPastHeader;
    }
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    // Check explicit offline copy first so saved articles open immediately
    // with zero network access, even after an app restart.
    final offline = await _store.load(widget.noteId);
    if (!mounted) return;
    if (offline != null) {
      setState(() {
        _article = offline;
        _loading = false;
        _failure = null;
      });
      return;
    }
    await _fetchLive();
  }

  Future<void> _fetchLive() async {
    setState(() {
      _loading = true;
      _failure = null;
    });
    final result = await _fetchArticle();
    if (!mounted) return;
    switch (result) {
      case NexArticleLoaded(:final article):
        setState(() {
          _article = article;
          _loading = false;
          _failure = null;
        });
      case NexArticleFailed(:final reason):
        setState(() {
          _article = null;
          _loading = false;
          _failure = reason;
        });
    }
  }

  Future<void> _refreshFromWeb() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final result = await _fetchArticle();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    switch (result) {
      case NexArticleLoaded(:final article):
        final updated = _article?.isSavedOffline == true
            ? await _store.save(widget.noteId, article)
            : article;
        if (!mounted) return;
        setState(() {
          _refreshing = false;
          if (updated != null) _article = updated;
        });
        if (updated == null) {
          nexShowBanner(
            context,
            message: l10n.readerSaveFailed,
            kind: NexBannerKind.failed,
          );
          return;
        }
        nexShowBanner(context, message: l10n.readerRefreshedBanner);
      case NexArticleFailed():
        setState(() => _refreshing = false);
        nexShowBanner(
          context,
          message: l10n.readerRefreshFailed,
          kind: NexBannerKind.failed,
        );
    }
  }

  Future<void> _saveOffline() async {
    final article = _article;
    if (article == null || _saving) return;
    setState(() => _saving = true);
    final saved = await _store.save(widget.noteId, article);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = false;
      if (saved != null) _article = saved;
    });
    if (saved != null) {
      if (widget.preferences?.haptics ?? true) nexTick();
      nexShowBanner(context, message: l10n.readerSavedOfflineBanner);
    } else {
      nexShowBanner(
        context,
        message: l10n.readerSaveFailed,
        kind: NexBannerKind.failed,
      );
    }
  }

  Future<void> _confirmRemoveOffline() async {
    final article = _article;
    if (article == null || !article.isSavedOffline) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(l10n.readerRemoveOfflineTitle),
        content: NexDialogBody(child: Text(l10n.readerRemoveOfflineBody)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(l10n.readerRemoveOffline),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _store.remove(widget.noteId);
    if (!mounted) return;
    setState(() {
      _article = _article?.copyWith(clearSavedAt: true);
    });
    nexShowBanner(context, message: l10n.readerRemovedOfflineBanner);
  }

  Future<void> _openInBrowser() async {
    final l10n = AppLocalizations.of(context);
    final uri = Uri.tryParse(widget.url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      nexShowBanner(
        context,
        message: l10n.cannotOpen,
        kind: NexBannerKind.failed,
      );
      return;
    }
    final opener =
        widget.openInBrowser ??
        (target) => launchUrl(target, mode: LaunchMode.externalApplication);
    final opened = await opener(uri).catchError((Object _) => false);
    if (!mounted) return;
    if (!opened) {
      nexShowBanner(
        context,
        message: l10n.cannotOpen,
        kind: NexBannerKind.failed,
      );
    }
  }

  Future<void> _copyArticleText() async {
    final article = _article;
    if (article == null) return;
    await nexCopy(context, article.plainText);
  }

  void _openStyleSheet() {
    unawaited(
      nexShowSheet<void>(
        context: context,
        builder: (_) => ReaderStyleSheet(
          textScale: _textScale,
          serif: _serif,
          lineSpacing: _lineSpacing,
          onChanged:
              ({
                required double textScale,
                required bool serif,
                required int lineSpacing,
              }) {
                if (!mounted) return;
                setState(() {
                  _textScale = textScale;
                  _serif = serif;
                  _lineSpacing = lineSpacing;
                });
                final prefs = widget.preferences;
                if (prefs != null) {
                  unawaited(prefs.setReaderTextScale(textScale));
                  unawaited(prefs.setReaderSerif(serif));
                  unawaited(prefs.setReaderLineSpacing(lineSpacing));
                }
              },
        ),
      ),
    );
  }

  TextDirection _resolveArticleDirection(
    BuildContext context,
    NexArticleDocument article,
  ) {
    final sample = StringBuffer(article.title);
    for (final block in article.blocks.take(8)) {
      if (block.kind == NexArticleBlockKind.codeBlock ||
          block.kind == NexArticleBlockKind.divider) {
        continue;
      }
      sample
        ..write(' ')
        ..write(block.text);
    }
    final detected = nexDominantDirectionOf(sample.toString());
    if (detected != null) return detected;
    if (article.declaredRtl == true) return TextDirection.rtl;
    if (article.declaredRtl == false) return TextDirection.ltr;
    return Directionality.of(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final face = NexLinkFace.of(widget.url);
    final article = _article;
    final articleDir = article == null
        ? Directionality.of(context)
        : _resolveArticleDirection(context, article);
    final siteLabel = (article?.siteName ?? '').trim().isNotEmpty
        ? article!.siteName!.trim()
        : (face.name.isNotEmpty ? face.name : face.host);

    return Scaffold(
      appBar: NexAppBar(
        title: ValueListenableBuilder<bool>(
          valueListenable: _showTitleInBar,
          builder: (context, showTitle, _) {
            final titleText = showTitle && article != null
                ? article.title
                : (siteLabel.isNotEmpty ? siteLabel : l10n.readerTitle);
            return AnimatedSwitcher(
              duration: NexMotion.of(context, NexMotion.standard),
              switchInCurve: NexMotion.curve,
              switchOutCurve: NexMotion.exitCurve,
              child: Text(
                titleText,
                key: ValueKey(showTitle && article != null),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: showTitle && article != null
                    ? (nexDominantDirectionOf(article.title) ?? articleDir)
                    : null,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: showTitle ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            );
          },
        ),
        actions: [
          if (article != null) ...[
            IconButton(
              key: const ValueKey('reader-offline-action'),
              tooltip: article.isSavedOffline
                  ? l10n.readerRemoveOffline
                  : l10n.readerSaveOffline,
              onPressed: _saving
                  ? null
                  : (article.isSavedOffline
                        ? _confirmRemoveOffline
                        : _saveOffline),
              icon: Icon(
                article.isSavedOffline
                    ? Icons.offline_pin
                    : Icons.offline_pin_outlined,
                color: article.isSavedOffline ? scheme.primary : null,
              ),
            ),
            IconButton(
              key: const ValueKey('reader-style-action'),
              tooltip: l10n.readerStyleTooltip,
              onPressed: _openStyleSheet,
              icon: const Icon(Icons.text_fields_rounded),
            ),
          ],
          NexPopupMenuButton<_ReaderMenuAction>(
            key: const ValueKey('reader-menu'),
            tooltip: l10n.moreActions,
            onSelected: (action) {
              switch (action) {
                case _ReaderMenuAction.openInBrowser:
                  unawaited(_openInBrowser());
                case _ReaderMenuAction.refresh:
                  unawaited(_refreshFromWeb());
                case _ReaderMenuAction.copyText:
                  unawaited(_copyArticleText());
                case _ReaderMenuAction.removeOffline:
                  unawaited(_confirmRemoveOffline());
              }
            },
            itemBuilder: (_) => [
              nexMenuItem(
                value: _ReaderMenuAction.openInBrowser,
                icon: Icons.open_in_new,
                label: l10n.readerOpenInBrowser,
              ),
              if (article != null)
                nexMenuItem(
                  value: _ReaderMenuAction.refresh,
                  icon: Icons.refresh,
                  label: l10n.readerRefreshFromWeb,
                  enabled: !_refreshing,
                ),
              if (article != null)
                nexMenuItem(
                  value: _ReaderMenuAction.copyText,
                  icon: Icons.copy_outlined,
                  label: l10n.readerCopyText,
                ),
              if (article != null && article.isSavedOffline)
                nexMenuItem(
                  value: _ReaderMenuAction.removeOffline,
                  icon: Icons.delete_outline,
                  label: l10n.readerRemoveOffline,
                  destructive: true,
                ),
            ],
          ),
        ],
        bottom: article == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(2.5),
                child: _refreshing
                    ? SizedBox(
                        height: 2.5,
                        child: LinearProgressIndicator(
                          minHeight: 2.5,
                          semanticsLabel: l10n.readerRefreshFromWeb,
                          backgroundColor: scheme.outlineVariant.withValues(
                            alpha: 0.2,
                          ),
                          valueColor: AlwaysStoppedAnimation(scheme.primary),
                        ),
                      )
                    : ValueListenableBuilder<double>(
                        valueListenable: _progress,
                        builder: (context, value, _) => Semantics(
                          label: l10n.readerProgressLabel,
                          value: '${(value * 100).round()}%',
                          child: Directionality(
                            textDirection: articleDir,
                            child: SizedBox(
                              height: 2.5,
                              child: LinearProgressIndicator(
                                value: value,
                                minHeight: 2.5,
                                backgroundColor: scheme.outlineVariant
                                    .withValues(alpha: 0.2),
                                valueColor: AlwaysStoppedAnimation(
                                  scheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(context, face: face, articleDir: articleDir),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required NexLinkFace face,
    required TextDirection articleDir,
  }) {
    if (_loading) {
      return ReaderLoadingView(
        siteLabel: face.name.isNotEmpty ? face.name : face.host,
        initialTitle: widget.initialTitle ?? face.title,
      );
    }
    if (_failure case final reason?) {
      return ReaderErrorView(
        reason: reason,
        hostLabel: face.host,
        onOpenInBrowser: _openInBrowser,
        onRetry: _fetchLive,
      );
    }
    final article = _article;
    if (article == null) {
      return ReaderErrorView(
        reason: NexArticleFailure.unreadable,
        hostLabel: face.host,
        onOpenInBrowser: _openInBrowser,
        onRetry: _fetchLive,
      );
    }

    final horizontal = NexReaderTypography.horizontalPaddingFor(context);
    final typography = NexReaderTypography(
      isRtl: articleDir == TextDirection.rtl,
      textScale: _textScale,
      serif: _serif,
      lineSpacingPreset: _lineSpacing,
      baseTheme: Theme.of(context),
    );
    final solar =
        widget.preferences?.solarCalendar ??
        (Localizations.localeOf(context).languageCode == 'fa');
    final siteIcon = NexLinkArt.instance.of(widget.noteId)?.icon;

    return NexSelectionArea(
      child: ListView.builder(
        key: const ValueKey('reader-scroll'),
        controller: _scrollController,
        padding: EdgeInsetsDirectional.fromSTEB(
          horizontal,
          NexSpacing.lg,
          horizontal,
          NexSpacing.xl,
        ),
        itemCount: article.blocks.length + 2 + (widget.related == null ? 0 : 1),
        itemBuilder: (context, index) {
          final Widget child;
          if (index == 0) {
            child = ArticleMasthead(
              article: article,
              face: face,
              siteIcon: siteIcon,
              articleDirection: articleDir,
              typography: typography,
              solarCalendar: solar,
            );
          } else if (index == article.blocks.length + 1) {
            child = ArticleColophon(
              article: article,
              saving: _saving,
              onSaveOffline: _saveOffline,
              onRemoveOffline: _confirmRemoveOffline,
              onOpenInBrowser: _openInBrowser,
            );
          } else if (index == article.blocks.length + 2) {
            child = widget.related!(article);
          } else {
            final blockIndex = index - 1;
            child = ArticleBlockView(
              block: article.blocks[blockIndex],
              articleDirection: articleDir,
              typography: typography,
              isFirst: blockIndex == 0,
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: NexReaderTypography.maxReadingWidth,
              ),
              child: SizedBox(width: double.infinity, child: child),
            ),
          );
        },
      ),
    );
  }
}
