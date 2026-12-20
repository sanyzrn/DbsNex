import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'progress.dart';

/// Every excerpt the library keeps, gathered under the book it was kept
/// from — the quotes of one book read together, the way they were met —
/// with the book's own stars beside them and the whole of it as one text a
/// person can copy or hand to someone. Nothing is edited here: a quote is
/// part of its book's record, and the door on each book is the shared page
/// the record lives in.
class MyLibraryQuotesPage extends StatefulWidget {
  const MyLibraryQuotesPage({
    super.key,
    required this.module,
    required this.store,
  });

  final NotebookShelfModule module;
  final NexModuleStore store;

  @override
  State<MyLibraryQuotesPage> createState() => _MyLibraryQuotesPageState();
}

class _MyLibraryQuotesPageState extends State<MyLibraryQuotesPage> {
  late Future<List<ModuleRecord>> _pages;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list('page');
    _changes = widget.store.changes.listen((_) {
      if (mounted) {
        setState(() {
          _pages = widget.store.list('page');
        });
      }
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<void> _handOver(
    BuildContext context,
    Map<String, Object?> body,
  ) async {
    final persian = NexModuleStrings.persian(context);
    final text = myLibraryQuoteSummaryText(body, persian: persian);
    await nexModuleCopyText(text);
    if (context.mounted) {
      nexShowBanner(context, message: widget.module.strings(context, 'copied'));
    }
  }

  Future<void> _share(BuildContext context, Map<String, Object?> body) async {
    final persian = NexModuleStrings.persian(context);
    final text = myLibraryQuoteSummaryText(body, persian: persian);
    try {
      await nexModuleShareText(text);
    } catch (_) {
      if (context.mounted) {
        nexShowBanner(
          context,
          message: widget.module.strings(context, 'shareFailed'),
          kind: NexBannerKind.failed,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.module.strings;
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'quotesTitle'))),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: words(context, 'loadError'),
            );
          }
          final pages = snapshot.data;
          if (pages == null) {
            return Center(
              child: Semantics(
                label: MaterialLocalizations.of(context)
                    .refreshIndicatorSemanticLabel,
                child: const CircularProgressIndicator(),
              ),
            );
          }
          // The books that keep excerpts, newest work first, each with its
          // own lines — the reading order of the shelf the quotes came from.
          final quotes = myLibraryQuotes(pages);
          final byBook = <String, List<MyLibraryQuote>>{};
          for (final quote in quotes) {
            (byBook[quote.book.id] ??= []).add(quote);
          }
          if (byBook.isEmpty) {
            return NexEmptyState(
              key: const ValueKey('library-quotes-empty'),
              icon: Icons.format_quote_outlined,
              message: words(context, 'quotesEmpty'),
            );
          }
          return NexScrollFrame(
            child: ListView(
              key: const ValueKey('library-quotes'),
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.xl + nexBottomInset(context),
              ),
              children: [
                for (final MapEntry(:key, value: lines) in byBook.entries)
                  Padding(
                    key: ValueKey('library-quotes-book-$key'),
                    padding: const EdgeInsetsDirectional.only(
                      bottom: NexSpacing.md,
                    ),
                    child: _MyLibraryBookQuotes(
                      words: words,
                      lines: lines,
                      onHand: () => _handOver(context, lines.first.book.body),
                      onShare: () => _share(context, lines.first.book.body),
                      onOpen: () => NotebookShelfModule.pushNotebookPage<void>(
                        context,
                        widget.module.pagesScreen(
                          widget.store,
                          template: 'books',
                          record: key,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MyLibraryBookQuotes extends StatelessWidget {
  const _MyLibraryBookQuotes({
    required this.words,
    required this.lines,
    required this.onHand,
    required this.onShare,
    required this.onOpen,
  });

  final NexModuleStrings words;
  final List<MyLibraryQuote> lines;
  final VoidCallback onHand;
  final VoidCallback onShare;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final book = lines.first.book;
    final title = notebookText(book.body['title']);
    final stars = myLibraryStars(book.body);
    return NexPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(NexRadius.lg),
            onTap: onOpen,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        [
                          words(context, 'quotesOf', {'count': lines.length}),
                          if (stars.isNotEmpty) stars,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          for (final line in lines) ...[
            Text(
              notebookText(line.row['quote']),
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
            Text(
              line.page > 0
                  ? words(context, 'fromPage', {'page': line.page})
                  : words(context, 'noPage'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
          ],
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: ValueKey('library-quotes-copy-${book.id}'),
                    onPressed: onHand,
                    icon: const Icon(Icons.copy_outlined),
                    label: Text(words(context, 'copyQuotes')),
                  ),
                ),
              ),
              TextButton.icon(
                key: ValueKey('library-quotes-share-${book.id}'),
                onPressed: onShare,
                icon: const Icon(Icons.north_east_outlined),
                label: Text(words(context, 'shareQuotes')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
