import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'my_library_page_sheet.dart';
import 'my_library_quotes.dart';
import 'progress.dart';

/// The library's own front page: the books being read with their place in
/// them, the shelf's counts, the excerpts worth coming back to, and the
/// year's quiet numbers — every figure read from the records the shared
/// notebook keeps, through the same readings the shared screens use, so the
/// home can never disagree with the list under it. Adding, editing and
/// archiving stay the shared engine's: every door here opens the books
/// notebook itself, at a book when there is one to open.
class MyLibraryHome extends StatefulWidget {
  const MyLibraryHome({super.key, required this.module, required this.store});

  final NotebookShelfModule module;
  final NexModuleStore store;

  @override
  State<MyLibraryHome> createState() => _MyLibraryHomeState();
}

class _MyLibraryHomeState extends State<MyLibraryHome> {
  late Future<List<ModuleRecord>> _pages;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list('page');
    // A page written while this home is showing is what it rebuilds on —
    // a book finished from its own card, a page saved from the sheet — so
    // the numbers above are the numbers the records now hold.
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

  NexModuleStrings get _strings => widget.module.strings;

  String _word(
    BuildContext context,
    String key, [
    Map<String, Object?> args = const {},
  ]) => _strings(context, key, args);

  Future<void> _openBooks([ModuleRecord? book, String? initialStatus]) =>
      NotebookShelfModule.pushNotebookPage<void>(
        context,
        widget.module.pagesScreen(
          widget.store,
          template: 'books',
          record: book?.id,
          initialStatus: initialStatus,
        ),
      );

  /// The new-book button: the books notebook opened at its own new-record
  /// editor, the same form the list's own button reaches in one more tap.
  Future<void> _newBook() => NotebookShelfModule.pushNotebookPage<void>(
    context,
    widget.module.pagesScreen(widget.store, template: 'books', record: ''),
  );

  Future<void> _openQuotes() => NotebookShelfModule.pushNotebookPage(
    context,
    MyLibraryQuotesPage(module: widget.module, store: widget.store),
  );

  /// A quick page written straight to the latest stored record — merging only
  /// the progress/finish fields so newer edits are never overwritten and an
  /// archived or deleted book is never resurrected or unarchived.
  Future<void> _writePage(
    ModuleRecord book,
    int? page, {
    bool finish = false,
    bool useTotal = false,
  }) async {
    final latest = await widget.store.get('page', book.id);
    if (latest == null || latest['archived'] == true) {
      if (mounted) {
        nexShowBanner(
          context,
          message: _word(
            context,
            latest == null ? 'bookMissing' : 'bookArchived',
          ),
        );
      }
      return;
    }
    final body = {...latest};
    final targetPage = useTotal
        ? (myLibraryProgress(latest)?.total ?? page)
        : page;
    if (targetPage != null) body['currentPage'] = targetPage;
    if (finish) {
      body['state'] = 'finished';
      body['ended'] = notebookDateText(DateTime.now());
    }
    await widget.store.put('page', book.id, body);
    if (!mounted) return;
    nexShowBanner(
      context,
      message: finish
          ? _word(context, 'finishedBook', {
              'title': notebookText(latest['title']),
            })
          : _word(context, 'pageSaved'),
    );
  }

  Future<void> _updatePage(ModuleRecord book) async {
    final progress = myLibraryProgress(book.body);
    await nexShowSheet<void>(
      context: context,
      builder: (context) => MyLibraryPageSheet(
        strings: _strings,
        book: book,
        progress: progress,
        onSave: (page, finish) async {
          Navigator.of(context).pop();
          await _writePage(book, page, finish: finish);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final persian = NexModuleStrings.persian(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(
        title: Text(_word(context, 'title')),
        actions: [
          IconButton(
            key: const ValueKey('library-appbar-quotes'),
            tooltip: _word(context, 'allQuotes'),
            onPressed: _openQuotes,
            icon: const Icon(Icons.format_quote_outlined),
          ),
          IconButton(
            key: const ValueKey('library-appbar-books'),
            tooltip: _word(context, 'openBooks'),
            onPressed: () => _openBooks(),
            icon: const Icon(Icons.menu_book_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('notebook-new'),
        heroTag: null,
        onPressed: _newBook,
        icon: const Icon(Icons.add),
        label: Text(
          widget.module.templates.first.noun.fresh.inContext(context),
        ),
      ),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: _word(context, 'loadError'),
              action: FilledButton.tonal(
                key: const ValueKey('library-retry'),
                onPressed: () => setState(() {
                  _pages = widget.store.list('page');
                }),
                child: Text(_word(context, 'retry')),
              ),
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
          final now = DateTime.now();
          final year = myLibraryYear(pages, now);
          final reading = myLibraryShelf(pages, 'reading');
          final quotes = myLibraryQuotes(pages);
          final active = pages
              .where(
                (page) =>
                    page.body['archived'] != true &&
                    page.body['template'] == 'books',
              )
              .length;
          final read = pages
              .where(
                (page) =>
                    page.body['archived'] != true &&
                    page.body['template'] == 'books' &&
                    notebookText(page.body['state']) == 'finished',
              )
              .length;
          final toRead = pages
              .where(
                (page) =>
                    page.body['archived'] != true &&
                    page.body['template'] == 'books' &&
                    notebookText(page.body['state']) == 'queued',
              )
              .length;
          return ListView(
            key: const ValueKey('library-home'),
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xl * 3 + nexBottomInset(context),
            ),
            children: [
              NexModuleHero(
                icon: widget.module.icon,
                moduleId: widget.module.id,
                eyebrow: _word(context, 'title'),
                headline: _word(context, 'shelfHeadline', {'count': active}),
                caption: _word(context, 'tagline'),
                chips: [
                  if (year.finished > 0)
                    _word(context, 'glanceFinishedYear', {
                      'count': year.finished,
                    }),
                  if (year.wishlist > 0)
                    _word(context, 'wishlistNudge', {'count': year.wishlist}),
                ],
              ),
              const SizedBox(height: NexSpacing.md),
              // The year's quiet numbers, one row: each says what the
              // records themselves hold, and nothing else does.
              _MyLibraryStats(
                strings: _strings,
                finished: year.finished,
                pages: year.pages,
                quotes: year.quotes,
              ),
              const SizedBox(height: NexSpacing.md),
              _MyLibraryReading(
                strings: _strings,
                books: reading,
                emptyLibrary: active == 0,
                onOpen: _openBooks,
                onUpdate: _updatePage,
                onFinished: (book) =>
                    _writePage(book, null, finish: true, useTotal: true),
              ),
              const SizedBox(height: NexSpacing.md),
              _MyLibraryShelfRow(
                strings: _strings,
                reading: reading.length,
                toRead: toRead,
                wishlist: year.wishlist,
                read: read,
                onOpen: () => _openBooks(),
                onSelectShelf: (status) => _openBooks(null, status),
              ),
              const SizedBox(height: NexSpacing.md),
              if (quotes.isNotEmpty) ...[
                Text(
                  _word(context, 'quotesTitle'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: NexSpacing.xs),
                for (final (:book, :row, :page) in quotes.take(3))
                  _MyLibraryQuoteRow(
                    strings: _strings,
                    persian: persian,
                    book: book,
                    row: row,
                    page: page,
                    onTap: () => _openBooks(book),
                  ),
                TextButton.icon(
                  key: const ValueKey('library-all-quotes'),
                  onPressed: _openQuotes,
                  icon: const Icon(Icons.format_quote_outlined),
                  label: Text(_word(context, 'allQuotes')),
                ),
              ],
              if (quotes.isEmpty && active > 0)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: NexSpacing.sm,
                  ),
                  child: Text(
                    _word(context, 'quotesQuiet'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The year on one row: books read, pages the records say have been read,
/// excerpts kept — small figures, each with its own mark, that say the
/// library is alive without ever inventing a number.
class _MyLibraryStats extends StatelessWidget {
  const _MyLibraryStats({
    required this.strings,
    required this.finished,
    required this.pages,
    required this.quotes,
  });

  final NexModuleStrings strings;
  final int finished;
  final int pages;
  final int quotes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MyLibraryStatTile(
            strings: strings,
            icon: Icons.task_alt_outlined,
            value: finished,
            labelKey: 'statFinished',
          ),
        ),
        const SizedBox(width: NexSpacing.sm),
        Expanded(
          child: _MyLibraryStatTile(
            strings: strings,
            icon: Icons.auto_stories_outlined,
            value: pages,
            labelKey: 'statPages',
          ),
        ),
        const SizedBox(width: NexSpacing.sm),
        Expanded(
          child: _MyLibraryStatTile(
            strings: strings,
            icon: Icons.format_quote_outlined,
            value: quotes,
            labelKey: 'statQuotes',
          ),
        ),
      ],
    );
  }
}

class _MyLibraryStatTile extends StatelessWidget {
  const _MyLibraryStatTile({
    required this.strings,
    required this.icon,
    required this.value,
    required this.labelKey,
  });

  final NexModuleStrings strings;
  final IconData icon;
  final int value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      key: ValueKey('library-stat-$labelKey'),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: NexSpacing.sm,
        vertical: NexSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(height: 2),
          Text(
            strings(context, 'count', {'count': value}),
            style: theme.textTheme.titleMedium,
          ),
          Text(
            strings(context, labelKey),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// The books being read, each with its place in itself and the one tap that
/// moves it — a page number, or the shelf the book has earned. A book with
/// no pages of its own keeps its card; its progress is the honest nothing.
class _MyLibraryReading extends StatelessWidget {
  const _MyLibraryReading({
    required this.strings,
    required this.books,
    required this.emptyLibrary,
    required this.onOpen,
    required this.onUpdate,
    required this.onFinished,
  });

  final NexModuleStrings strings;
  final List<ModuleRecord> books;
  final bool emptyLibrary;
  final ValueChanged<ModuleRecord?> onOpen;
  final ValueChanged<ModuleRecord> onUpdate;
  final ValueChanged<ModuleRecord> onFinished;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final persian = NexModuleStrings.persian(context);
    if (books.isEmpty) {
      return Padding(
        key: const ValueKey('library-reading-quiet'),
        padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
        child: Text(
          strings(context, emptyLibrary ? 'libraryEmptyHint' : 'readingQuiet'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return Column(
      key: ValueKey('library-reading-${books.length}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings(context, 'readingSection'),
          style: theme.textTheme.titleSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: NexSpacing.xs),
        for (final (index, book) in books.indexed) ...[
          if (index > 0) const SizedBox(height: NexSpacing.sm),
          _MyLibraryBookCard(
            strings: strings,
            persian: persian,
            book: book,
            onOpen: () => onOpen(book),
            onUpdate: () => onUpdate(book),
            onFinished: () => onFinished(book),
          ),
        ],
      ],
    );
  }
}

class _MyLibraryBookCard extends StatelessWidget {
  const _MyLibraryBookCard({
    required this.strings,
    required this.persian,
    required this.book,
    required this.onOpen,
    required this.onUpdate,
    required this.onFinished,
  });

  final NexModuleStrings strings;
  final bool persian;
  final ModuleRecord book;
  final VoidCallback onOpen;
  final VoidCallback onUpdate;
  final VoidCallback onFinished;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = myLibraryProgress(book.body);
    final title = notebookText(book.body['title']);
    final author = notebookText(book.body['author']);
    final started = notebookDay(book.body['started']);
    return NexPanel(
      child: InkWell(
        key: ValueKey('library-book-${book.id}'),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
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
                      if (author.isNotEmpty || started != null)
                        Text(
                          [
                            if (author.isNotEmpty) author,
                            if (started != null)
                              strings(context, 'startedOn', {
                                'date': nexModuleDateLabel(context, started),
                              }),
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
            if (progress != null) ...[
              const SizedBox(height: NexSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(NexRadius.xs),
                child: LinearProgressIndicator(
                  key: ValueKey('library-progress-${book.id}'),
                  minHeight: 6,
                  value: progress.percent,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                strings(context, 'progressLine', {
                  'current': progress.current,
                  'total': progress.total,
                  'percent': (progress.percent * 100).round(),
                }),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: NexSpacing.xs),
            Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.xs,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: ValueKey('library-update-${book.id}'),
                  onPressed: onUpdate,
                  icon: const Icon(Icons.bookmark_added_outlined),
                  label: Text(strings(context, 'updatePage')),
                ),
                FilledButton.tonal(
                  key: ValueKey('library-finish-${book.id}'),
                  onPressed: onFinished,
                  child: Text(strings(context, 'finishBook')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The four shelves, one row of marks: how many books are being read,
/// waiting on the shelf, still to buy, and already read — the state of the
/// whole library at a glance, and one door into the books themselves.
class _MyLibraryShelfRow extends StatelessWidget {
  const _MyLibraryShelfRow({
    required this.strings,
    required this.reading,
    required this.toRead,
    required this.wishlist,
    required this.read,
    required this.onOpen,
    this.onSelectShelf,
  });

  final NexModuleStrings strings;
  final int reading;
  final int toRead;
  final int wishlist;
  final int read;
  final VoidCallback onOpen;
  final ValueChanged<String>? onSelectShelf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return NexPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: const ValueKey('library-shelf'),
            borderRadius: BorderRadius.circular(NexRadius.md),
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings(context, 'shelfHeading'),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    strings(context, 'openBooks'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _MyLibraryShelfMark(
                  strings: strings,
                  icon: Icons.auto_stories_outlined,
                  count: reading,
                  labelKey: 'shelfReading',
                  onTap: onSelectShelf == null
                      ? onOpen
                      : () => onSelectShelf!('reading'),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: _MyLibraryShelfMark(
                  strings: strings,
                  icon: Icons.bookmark_border,
                  count: toRead,
                  labelKey: 'shelfToRead',
                  onTap: onSelectShelf == null
                      ? onOpen
                      : () => onSelectShelf!('queued'),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: _MyLibraryShelfMark(
                  strings: strings,
                  icon: Icons.shopping_bag_outlined,
                  count: wishlist,
                  labelKey: 'shelfWishlist',
                  onTap: onSelectShelf == null
                      ? onOpen
                      : () => onSelectShelf!('wishlist'),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: _MyLibraryShelfMark(
                  strings: strings,
                  icon: Icons.task_alt_outlined,
                  count: read,
                  labelKey: 'shelfRead',
                  onTap: onSelectShelf == null
                      ? onOpen
                      : () => onSelectShelf!('finished'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MyLibraryShelfMark extends StatelessWidget {
  const _MyLibraryShelfMark({
    required this.strings,
    required this.icon,
    required this.count,
    required this.labelKey,
    this.onTap,
  });

  final NexModuleStrings strings;
  final IconData icon;
  final int count;
  final String labelKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label: '${strings(context, labelKey)}: $count',
      child: InkWell(
        key: ValueKey('library-shelf-$labelKey'),
        borderRadius: BorderRadius.circular(NexRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
          child: Column(
            children: [
              Icon(icon, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(height: 2),
              Text(
                strings(context, 'count', {'count': count}),
                style: theme.textTheme.titleSmall,
              ),
              Text(
                strings(context, labelKey),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One excerpt on the home: the line itself, the page it was kept from, and
/// the book it belongs to — quiet, because the quote is the content here.
class _MyLibraryQuoteRow extends StatelessWidget {
  const _MyLibraryQuoteRow({
    required this.strings,
    required this.persian,
    required this.book,
    required this.row,
    required this.page,
    this.onTap,
  });

  final NexModuleStrings strings;
  final bool persian;
  final ModuleRecord book;
  final Map<String, Object?> row;
  final int page;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quote = notebookText(row['quote']);
    return Padding(
      key: ValueKey('library-quote-${book.id}-$page-${quote.hashCode}'),
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
      child: InkWell(
        borderRadius: BorderRadius.circular(NexRadius.sm),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                quote,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
              ),
              Text(
                [
                  notebookText(book.body['title']),
                  if (page > 0) strings(context, 'fromPage', {'page': page}),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
