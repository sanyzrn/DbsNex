import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/display_date.dart';
import '../../platform/feed_reader.dart';
import '../../platform/following_store.dart';
import '../../platform/nex_preferences.dart';
import '../../platform/nex_services.dart';
import '../../widgets/collection_page.dart';
import '../../widgets/nex_banner.dart';
import '../../widgets/nex_shelf.dart';
import 'following_story.dart';
import 'related_archive.dart';

enum _SourceAction { refresh, remove }

class FollowingScreen extends StatefulWidget {
  const FollowingScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<FollowingScreen> createState() => _FollowingScreenState();
}

class _FollowingScreenState extends State<FollowingScreen> {
  NexFollowingStore get _following => widget.services.following;
  final _refreshing = <String>{};
  final _failed = <String>{};
  final _saving = <String>{};
  Map<String, String> _saved = {};
  StreamSubscription<List<Note>>? _library;
  bool _loaded = false;
  bool _loadFailed = false;
  bool _adding = false;
  int _reads = 0;
  String _lastAddress = '';

  @override
  void initState() {
    super.initState();
    _library = widget.services.libraryRefreshes.listen(
      (_) => unawaited(_loadSaved()),
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_library?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _following.open();
      await _loadSaved();
      if (mounted) setState(() => _loaded = true);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _loadSaved() async {
    final epoch = ++_reads;
    final urls = {
      for (final source in _following.sources)
        for (final entry in source.items) entry.url,
    };
    if (urls.isEmpty) {
      if (mounted && _saved.isNotEmpty) setState(() => _saved = {});
      return;
    }
    try {
      final saved = await widget.services.worker.savedLinkIds(urls.toList());
      if (mounted && epoch == _reads) setState(() => _saved = saved);
    } catch (_) {
      // The database capture still checks for a duplicate before writing.
    }
  }

  Future<void> _add() async {
    if (_adding) return;
    final l10n = AppLocalizations.of(context);
    if (_following.sources.length >= NexFollowingStore.maxSources) {
      nexShowBanner(context, message: l10n.followingLimit);
      return;
    }
    final url = await nexAskFeedUrl(context, initial: _lastAddress);
    if (url == null || !mounted) return;
    _lastAddress = url;
    final existingIds = {for (final source in _following.sources) source.id};
    setState(() => _adding = true);
    try {
      final added = await _following.add(url);
      if (added == null) {
        if (mounted) _showAddFailed();
        return;
      }
      _lastAddress = '';
      await _loadSaved();
      if (mounted && existingIds.contains(added.id)) {
        nexShowBanner(
          context,
          message: l10n.followingAlreadyFollowing(added.title),
        );
      }
    } catch (_) {
      if (mounted) _showAddFailed();
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  void _showAddFailed() {
    final l10n = AppLocalizations.of(context);
    nexShowBanner(
      context,
      message: l10n.followingAddFailed,
      kind: NexBannerKind.failed,
    );
  }

  Future<void> _refreshAll() async {
    final sources = _following.sources;
    if (sources.isEmpty) return;
    await Future.wait([for (final source in sources) _refresh(source)]);
  }

  Future<void> _refresh(NexFeedSource source) async {
    if (_refreshing.contains(source.id)) return;
    setState(() {
      _refreshing.add(source.id);
      _failed.remove(source.id);
    });
    var ok = false;
    try {
      ok = await _following.refresh(source.id);
      if (ok) await _loadSaved();
    } catch (_) {
      // Leave the previously published snapshot in place.
    } finally {
      if (mounted) {
        setState(() {
          _refreshing.remove(source.id);
          if (!ok && _following.sources.any((item) => item.id == source.id)) {
            _failed.add(source.id);
          }
        });
      }
    }
  }

  Future<void> _remove(NexFeedSource source) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await nexConfirmDestructive(
      context,
      title: l10n.followingRemove,
      body: l10n.followingRemoveBody(source.title),
      confirm: l10n.followingRemove,
    );
    if (!confirmed || !mounted) return;
    try {
      await _following.remove(source.id);
      await _loadSaved();
      if (mounted) setState(() => _failed.remove(source.id));
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: l10n.operationFailed,
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  Future<void> _openItem(NexFeedItem item, NexFeedSource source) async {
    final id = _saved[item.url];
    if (id != null) {
      final opened = await _openSaved(item, id);
      if (opened || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      NexPageRoute<void>(
        builder: (_) => FollowingStory(
          item: item,
          sourceTitle: source.title,
          services: widget.services,
          preferences: widget.preferences,
        ),
      ),
    );
    if (mounted) await _loadSaved();
  }

  Future<bool> _openSaved(NexFeedItem item, String id) async {
    final opened = await nexOpenArchiveNote(
      context,
      services: widget.services,
      preferences: widget.preferences,
      id: id,
      expectedUrl: item.url,
    );
    if (mounted) await _loadSaved();
    return opened;
  }

  Future<void> _save(NexFeedItem item) async {
    if (_saving.contains(item.url)) return;
    setState(() => _saving.add(item.url));
    try {
      final result = await widget.services.saveFeedItem(item);
      if (!mounted) return;
      setState(() => _saved = {..._saved, item.url: result.id});
      if (!result.created) {
        await _openSaved(item, result.id);
      } else {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).followingSaved,
        );
      }
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: AppLocalizations.of(context).captureFailed,
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(item.url));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sources = _following.sources;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(l10n.followingTitle),
        actions: [
          if (sources.isNotEmpty) ...[
            IconButton(
              tooltip: l10n.followingRefreshAll,
              onPressed: _refreshing.isNotEmpty
                  ? null
                  : () => unawaited(_refreshAll()),
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: l10n.followingAdd,
              onPressed: _adding ? null : () => unawaited(_add()),
              icon: const Icon(Icons.add),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          if (_adding)
            LinearProgressIndicator(semanticsLabel: l10n.followingAdding),
          Expanded(
            child: !_loaded && !_loadFailed
                ? const NexLoadingList()
                : _loadFailed
                ? NexEmptyState(
                    icon: Icons.rss_feed,
                    message: l10n.operationFailed,
                    action: FilledButton(
                      onPressed: () {
                        setState(() => _loadFailed = false);
                        unawaited(_load());
                      },
                      child: Text(l10n.retry),
                    ),
                  )
                : sources.isEmpty
                ? NexEmptyState(
                    icon: Icons.rss_feed,
                    message: l10n.followingEmpty,
                    action: FilledButton.icon(
                      onPressed: _adding ? null : () => unawaited(_add()),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.followingAdd),
                    ),
                  )
                : NexScrollFrame(
                    child: RefreshIndicator(
                      onRefresh: _refreshAll,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsetsDirectional.fromSTEB(
                          0,
                          NexSpacing.sm,
                          0,
                          NexSpacing.lg + nexBottomInset(context),
                        ),
                        children: [
                          for (final source in sources) ...[
                            _header(source, l10n),
                            if (_failed.contains(source.id))
                              Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  NexSpacing.md,
                                  0,
                                  NexSpacing.md,
                                  NexSpacing.sm,
                                ),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline,
                                        size: 16,
                                        color: theme.colorScheme.error,
                                      ),
                                      const SizedBox(width: NexSpacing.xs),
                                      Expanded(
                                        child: Text(
                                          l10n.followingRefreshFailed,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: theme.colorScheme.error,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (source.items.isEmpty)
                              Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  NexSpacing.md,
                                  0,
                                  NexSpacing.md,
                                  NexSpacing.sm,
                                ),
                                child: Text(
                                  l10n.followingNoArticles,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            for (final item in source.items)
                              _tile(source, item, l10n),
                            const SizedBox(height: NexSpacing.md),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _header(NexFeedSource source, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final persian = l10n.localeName == 'fa';
    final refreshing = _refreshing.contains(source.id);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.xs,
        NexSpacing.sm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  headingLevel: 2,
                  child: Text(
                    source.title,
                    textDirection: nexDominantDirectionOf(source.title),
                    style: textTheme.titleMedium,
                  ),
                ),
                Text(
                  l10n.followingUpdated(
                    nexReadableDate(
                      source.refreshedAt,
                      solar: widget.preferences.solarCalendar,
                      persian: persian,
                      time: true,
                    ),
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (refreshing) ...[
            SizedBox.square(
              dimension: NexSpacing.md,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: l10n.followingRefreshing,
              ),
            ),
            const SizedBox(width: NexSpacing.xs),
          ],
          NexPopupMenuButton<_SourceAction>(
            key: ValueKey('following-menu-${source.id}'),
            tooltip: l10n.followingSourceActions(source.title),
            onSelected: (action) => unawaited(switch (action) {
              _SourceAction.refresh => _refresh(source),
              _SourceAction.remove => _remove(source),
            }),
            itemBuilder: (_) => [
              nexMenuItem(
                value: _SourceAction.refresh,
                icon: Icons.refresh,
                label: l10n.followingRefresh,
                enabled: !refreshing,
              ),
              nexMenuItem(
                value: _SourceAction.remove,
                icon: Icons.remove_circle_outline,
                label: l10n.followingRemove,
                destructive: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(NexFeedSource source, NexFeedItem item, AppLocalizations l10n) {
    final saved = _saved[item.url];
    final published = item.publishedAt;
    final theme = Theme.of(context);
    return NexCollectionTile(
      key: ValueKey((source.id, item.url)),
      leading: const NexNoteKindSquare(type: NoteType.link),
      accent: NexHue.slate.on(context),
      title: Text(
        item.title,
        textDirection: nexDominantDirectionOf(item.title),
      ),
      meta: [
        if (published != null)
          Text(
            nexReadableDate(
              published,
              solar: widget.preferences.solarCalendar,
              persian: l10n.localeName == 'fa',
            ),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
      onTap: () => unawaited(_openItem(item, source)),
      trailing: IconButton(
        tooltip: saved == null ? l10n.followingSave : l10n.followingOpenSaved,
        onPressed: _saving.contains(item.url)
            ? null
            : () {
                unawaited(
                  saved == null ? _save(item) : _openItem(item, source),
                );
              },
        icon: Icon(
          saved == null ? Icons.bookmark_add_outlined : Icons.bookmark,
        ),
      ),
    );
  }
}
