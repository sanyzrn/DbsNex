part of 'my_library_home.dart';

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
