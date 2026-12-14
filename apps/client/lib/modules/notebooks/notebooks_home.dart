import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';
import 'notebook_create_sheet.dart';
import 'notebooks_today_desk.dart';

typedef _BookSummary = ({NotebookBook book, int pageCount});
typedef _HomeData = ({
  List<_BookSummary> books,
  List<NotebookTodayItem> todayItems,
  DateTime today,
});

/// Home screen of the unified Notebooks module: create, browse, rename,
/// delete, and enter independent notebooks built from the 36 shared templates.
class NotebooksHome extends StatefulWidget {
  const NotebooksHome({
    super.key,
    required this.store,
    required this.catalog,
    required this.strings,
    required this.icon,
    required this.hue,
    this.now,
  });

  final NexModuleStore store;
  final NotebookCatalog catalog;
  final NexModuleStrings strings;
  final IconData icon;
  final NexHue hue;
  final DateTime Function()? now;

  @override
  State<NotebooksHome> createState() => _NotebooksHomeState();
}

class _NotebooksHomeState extends State<NotebooksHome> {
  final _search = TextEditingController();
  late StreamSubscription<void> _changes;
  late Future<_HomeData> _data;
  late AppLifecycleListener _lifecycle;
  late DateTime _requestedDay;
  Timer? _dayBoundary;
  DateTime get _now => widget.now?.call() ?? DateTime.now();
  String _query = '';
  String? _familyFilter;

  @override
  void initState() {
    super.initState();
    _data = _load();
    _changes = widget.store.changes.listen((_) => _reload());
    _lifecycle = AppLifecycleListener(onResume: _refreshToday);
    _scheduleDayBoundary(_requestedDay);
  }

  @override
  void dispose() {
    _dayBoundary?.cancel();
    _lifecycle.dispose();
    unawaited(_changes.cancel());
    _search.dispose();
    super.dispose();
  }

  void _scheduleDayBoundary(DateTime now) {
    _dayBoundary?.cancel();
    // Use the next local calendar day, not a fixed 24-hour interval.
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _dayBoundary = Timer(nextDay.difference(now), _refreshToday);
  }

  void _refreshToday() {
    final now = _now;
    if (!DateUtils.isSameDay(_requestedDay, now)) _reload();
    _scheduleDayBoundary(now);
  }

  Future<_HomeData> _load() async {
    final today = _now;
    _requestedDay = today;
    final books = await listNotebookBooks(widget.store);
    final summaries = <_BookSummary>[];
    for (final book in books) {
      final count = await notebookBookPageCount(widget.store, book);
      summaries.add((book: book, pageCount: count));
    }
    final todayItems = await loadNotebookTodayItems(
      widget.store,
      books,
      widget.catalog,
      now: today,
    );
    return (books: summaries, todayItems: todayItems, today: today);
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _data = _load();
    });
  }

  bool get _persian => Localizations.localeOf(context).languageCode == 'fa';

  static const _featuredQuickStarts = [
    ('orders_projects', 'tailoring'),
    ('personal_journals', 'five_minutes'),
    ('beauty_services', 'keratin'),
    ('sessions_learning', 'appointments'),
    ('home_care', 'appliance_care'),
    ('my_library', 'books'),
  ];

  List<NotebookCatalogEntry> _quickStartTemplates() {
    final curated = <NotebookCatalogEntry>[];
    for (final (familyId, templateKey) in _featuredQuickStarts) {
      final entry = widget.catalog.entryFor(familyId, templateKey);
      if (entry != null && entry.canCreateBook) curated.add(entry);
    }
    if (curated.isNotEmpty) return curated;
    return widget.catalog.templates
        .where((entry) => entry.canCreateBook)
        .take(6)
        .toList();
  }

  String _word(String key, [Map<String, Object?> params = const {}]) =>
      widget.strings(context, key, params);

  Future<void> _createBook({NotebookCatalogEntry? initialTemplate}) async {
    final spec = await showCreateNotebookSheet(
      context,
      catalog: widget.catalog,
      initialTemplate: initialTemplate,
    );
    if (spec == null || !mounted) return;
    final book = await createNotebookBook(
      widget.store,
      catalog: widget.catalog,
      name: spec.name,
      familyId: spec.familyId,
      templateKey: spec.templateKey,
    );
    if (!mounted) return;
    await _openBook(book);
  }

  Future<void> _openBook(NotebookBook book) async {
    await NotebookShelfModule.pushNotebookPage<void>(
      context,
      notebookBookScreen(widget.store, book, widget.catalog),
    );
    _reload();
  }

  Future<void> _openTodayItem(NotebookTodayItem item) async {
    await NotebookShelfModule.pushNotebookPage<void>(
      context,
      notebookBookRecordScreen(
        widget.store,
        item.book,
        widget.catalog,
        recordId: item.due.recordId,
      ),
    );
    _reload();
  }

  Future<void> _renameBook(NotebookBook book) async {
    final controller = TextEditingController(text: book.name);
    final fa = _persian;
    final nextName = await nexShowDialog<String>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(fa ? 'تغییر نام دفتر' : 'Rename notebook'),
        content: NexDialogBody(
          child: NexAutoDirection(
            controller: controller,
            builder: (context, direction) => TextField(
              key: const ValueKey('notebook-rename-field'),
              controller: controller,
              textDirection: direction,
              autofocus: true,
              decoration: InputDecoration(labelText: fa ? 'نام دفتر' : 'Name'),
              onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('notebook-rename-save'),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(fa ? 'ذخیره' : 'Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextName == null || nextName.isEmpty || nextName == book.name) return;
    await renameNotebookBook(widget.store, book, nextName);
  }

  Future<void> _deleteBook(NotebookBook book) async {
    final fa = _persian;
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(fa ? 'حذف دفتر؟' : 'Delete notebook?'),
        content: NexDialogBody(
          child: Text(
            fa
                ? 'دفتر «${book.name}» و همهٔ برگه‌ها و یادآورهای آن حذف می‌شوند. سایر دفترها دست‌نخورده می‌مانند.'
                : '“${book.name}” and all of its pages and reminders will be deleted. Other notebooks stay untouched.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            key: const ValueKey('notebook-delete-confirm'),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(fa ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await deleteNotebookBook(widget.store, book);
    } catch (_) {
      if (!mounted) return;
      nexShowBanner(
        context,
        kind: NexBannerKind.failed,
        message: fa
            ? 'حذف دفتر کامل نشد. دوباره امتحان کنید.'
            : 'Could not finish deleting the notebook. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fa = _persian;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(_word('title')),
        actions: [
          IconButton(
            key: const ValueKey('notebooks-create-icon'),
            tooltip: _word('createAction'),
            onPressed: () => unawaited(_createBook()),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('notebooks-create-fab'),
        heroTag: null,
        onPressed: () => unawaited(_createBook()),
        icon: const Icon(Icons.add),
        label: Text(_word('createAction')),
      ),
      body: FutureBuilder<_HomeData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return NexEmptyState(
              icon: Icons.error_outline,
              message: _word('loadError'),
              action: FilledButton.tonal(
                onPressed: _reload,
                child: Text(_word('retry')),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return _buildBody(context, data, fa);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, _HomeData data, bool fa) {
    final all = data.books;
    final todayItems = data.todayItems;
    final theme = Theme.of(context);
    final totalPages = all.fold<int>(0, (sum, item) => sum + item.pageCount);
    final q = _query.trim().toLowerCase();
    final usedFamilies = {for (final item in all) item.book.familyId};
    final visible = [
      for (final item in all)
        if ((_familyFilter == null || item.book.familyId == _familyFilter) &&
            (q.isEmpty || _matchesQuery(context, item.book, q)))
          item,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        96,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NexModuleHero(
            moduleId: widget.store.module,
            icon: widget.icon,
            eyebrow: _word('title'),
            headline: all.isEmpty
                ? _word('heroEmptyHeadline')
                : _word('bookCount', {
                    'count': nexDigits('${all.length}', persian: fa),
                  }),
            caption: all.isEmpty
                ? _word('heroEmptyCaption')
                : _word('totalPagesCaption', {
                    'count': nexDigits('$totalPages', persian: fa),
                  }),
            chips: [
              if (todayItems.isNotEmpty)
                _word('todayDueChip', {
                  'count': nexDigits('${todayItems.length}', persian: fa),
                }),
              _word('templatesChip', {
                'count': nexDigits(
                  '${widget.catalog.templates.length}',
                  persian: fa,
                ),
              }),
            ],
          ),
          const SizedBox(height: NexSpacing.md),
          if (all.isEmpty) ...[
            NexEmptyState(
              icon: Icons.collections_bookmark_outlined,
              message: _word('emptyMessage'),
              action: FilledButton.icon(
                key: const ValueKey('notebooks-empty-create'),
                onPressed: () => unawaited(_createBook()),
                icon: const Icon(Icons.add),
                label: Text(_word('createAction')),
              ),
            ),
            const SizedBox(height: NexSpacing.lg),
            Text(
              fa ? 'شروع سریع از قالب‌های پرکاربرد' : 'Quick start templates',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: NexSpacing.xs),
            Wrap(
              spacing: NexSpacing.xs,
              runSpacing: NexSpacing.xs,
              children: [
                for (final entry in _quickStartTemplates())
                  ActionChip(
                    key: ValueKey(
                      'quick-template-${entry.familyId}-${entry.templateKey}',
                    ),
                    avatar: Icon(
                      entry.template.icon,
                      size: 16,
                      color: nexModuleAccent(context, entry.familyId),
                    ),
                    label: Text(entry.label(context)),
                    onPressed: () =>
                        unawaited(_createBook(initialTemplate: entry)),
                  ),
              ],
            ),
          ] else ...[
            NotebooksTodayDesk(
              items: todayItems,
              today: data.today,
              onOpenItem: (item) => unawaited(_openTodayItem(item)),
            ),
            const SizedBox(height: NexSpacing.md),
            Padding(
              padding: const EdgeInsets.only(bottom: NexSpacing.xs),
              child: Text(
                fa ? 'قفسهٔ دفترها' : 'Your notebooks',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            NexSearchField(
              controller: _search,
              fieldKey: const ValueKey('notebooks-home-search'),
              hintText: _word('searchHint'),
              onChanged: (value) => setState(() => _query = value),
            ),
            if (usedFamilies.length > 1) ...[
              const SizedBox(height: NexSpacing.sm),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: NexSpacing.xs,
                      ),
                      child: ChoiceChip(
                        label: Text(fa ? 'همه' : 'All'),
                        selected: _familyFilter == null,
                        onSelected: (_) => setState(() => _familyFilter = null),
                      ),
                    ),
                    for (final family in widget.catalog.families)
                      if (usedFamilies.contains(family.id))
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: NexSpacing.xs,
                          ),
                          child: ChoiceChip(
                            avatar: Icon(family.icon, size: 15),
                            label: Text(family.label(context)),
                            selected: _familyFilter == family.id,
                            onSelected: (_) => setState(
                              () => _familyFilter = _familyFilter == family.id
                                  ? null
                                  : family.id,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: NexSpacing.md),
            if (visible.isEmpty)
              NexEmptyState(
                icon: Icons.search_off_outlined,
                message: _word('noMatch'),
              )
            else
              for (final item in visible)
                _NotebookBookCard(
                  book: item.book,
                  entry: widget.catalog.entryFor(
                    item.book.familyId,
                    item.book.templateKey,
                  ),
                  pageCount: item.pageCount,
                  persian: fa,
                  onOpen: () => unawaited(_openBook(item.book)),
                  onRename: () => unawaited(_renameBook(item.book)),
                  onDelete: () => unawaited(_deleteBook(item.book)),
                ),
          ],
        ],
      ),
    );
  }

  bool _matchesQuery(BuildContext context, NotebookBook book, String q) {
    if (book.name.toLowerCase().contains(q)) return true;
    final entry = widget.catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) return false;
    return entry.template.en.toLowerCase().contains(q) ||
        entry.template.fa.toLowerCase().contains(q) ||
        entry.family.en.toLowerCase().contains(q) ||
        entry.family.fa.toLowerCase().contains(q);
  }
}

class _NotebookBookCard extends StatelessWidget {
  const _NotebookBookCard({
    required this.book,
    required this.entry,
    required this.pageCount,
    required this.persian,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final NotebookBook book;
  final NotebookCatalogEntry? entry;
  final int pageCount;
  final bool persian;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = nexModuleAccent(context, book.familyId);
    final templateTitle = entry?.label(context) ?? book.templateKey;
    final familyTitle = entry?.family.label(context) ?? book.familyId;
    final pagesLabel = persian
        ? '${nexDigits('$pageCount', persian: true)} برگه'
        : (pageCount == 1 ? '1 page' : '$pageCount pages');

    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('notebook-book-${book.id}'),
          onTap: onOpen,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              borderRadius: BorderRadius.circular(NexRadius.lg),
            ),
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(NexRadius.md),
                  ),
                  child: Icon(
                    entry?.template.icon ?? Icons.book_outlined,
                    color: accent,
                  ),
                ),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$templateTitle · $familyTitle',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                  child: Text(
                    pagesLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                NexPopupMenuButton<String>(
                  key: ValueKey('notebook-book-menu-${book.id}'),
                  onSelected: (action) {
                    if (action == 'rename') onRename();
                    if (action == 'delete') onDelete();
                  },
                  itemBuilder: (context) => [
                    nexMenuItem(
                      value: 'rename',
                      icon: Icons.edit_outlined,
                      label: persian ? 'تغییر نام' : 'Rename',
                    ),
                    nexMenuItem(
                      value: 'delete',
                      icon: Icons.delete_outline,
                      label: persian ? 'حذف دفتر' : 'Delete notebook',
                      destructive: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
