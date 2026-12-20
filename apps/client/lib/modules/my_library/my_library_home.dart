import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'my_library_page_sheet.dart';
import 'my_library_quotes.dart';
import 'progress.dart';

part 'my_library_home_sections.dart';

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
          return NexScrollFrame(
            child: ListView(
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
            ),
          );
        },
      ),
    );
  }
}
